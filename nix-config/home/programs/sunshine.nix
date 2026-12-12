{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.sunshine;

  # nixpkgs still ships Sunshine 2026.914, which lacks the abandoned
  # pairing-session eviction (upstream PR #5915) and probes xdg-desktop-portal
  # during startup even when KMS is available. Pin the December release and
  # vendor the dependencies that its CMake would otherwise fetch from the
  # network. The pins come from the release's package-lock.cmake.
  # LizardByte prunes date-based nightly tags, so pin the commit instead of
  # the tag. This commit is v2026.1208.44423.
  sunshineVersion = "2026.1208.44423";
  sunshineSrc = pkgs.fetchFromGitHub {
    owner = "LizardByte";
    repo = "Sunshine";
    rev = "dd2d240ce5d2ef1f01292c0175d55893803add71";
    hash = "sha256-Lf9hPEQIBkb254Pf1KajkHI8ErRNbL0PwW7OThaQVYI=";
    fetchSubmodules = true;
  };

  sunshineFfmpegArch =
    {
      x86_64-linux = {
        name = "Linux-x86_64";
        hash = "sha256-ZFtxcQvlC8k4Nv3HOV5CVhV1F8Yz0McJ98oQ6Gs2slU=";
      };
    }.${pkgs.stdenv.hostPlatform.system}
      or (throw "sunshine override: no prebuilt FFmpeg hash for ${pkgs.stdenv.hostPlatform.system}");
  sunshineFfmpeg = pkgs.fetchzip {
    url = "https://github.com/LizardByte/build-deps/releases/download/v2026.1017.131201/${sunshineFfmpegArch.name}-ffmpeg.tar.gz";
    inherit (sunshineFfmpegArch) hash;
  };

  sunshineUi = pkgs.buildNpmPackage {
    pname = "sunshine-ui";
    version = sunshineVersion;
    src = sunshineSrc;
    npmDepsHash = "sha256-HGNGhF48lehzizzRVpfqLvMptwXV7M21jZ3hGKZ9W8A=";
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a . "$out"/
      runHook postInstall
    '';
  };

  sunshineCpmPins = {
    build_deps = {
      repo = "LizardByte/build-deps";
      rev = "d0ac5ef4b7673a8d8d2b03981ab5226cbf25810c";
      hash = "sha256-9vrtJNw1rGItj3acc3N/r/NFTIqvEt5SShzhlVjgCqg=";
    };
    glad = {
      repo = "Dav1dde/glad";
      rev = "73db193f853e2ee079bf3ca8a64aa2eaf6459043";
      hash = "sha256-aWqqOtNbaWMIKN1KAnXfTbDOgcZ87XaXwVGVgePzLDE=";
    };
    libdisplaydevice = {
      repo = "LizardByte/libdisplaydevice";
      rev = "a2afc0430d44223c25a2ebc598000f78b338aa52";
      hash = "sha256-YBfNnHSkbI76A0t1XeL/4hOjXPtZhLgsjR4yc94JqAU=";
      submodules = true;
    };
    libvirtualhid = {
      repo = "LizardByte/libvirtualhid";
      rev = "018be465914582decc68f089157a536f981473a9";
      hash = "sha256-S9LgxRspLzX2q0SHuNQRrtw+3IKdJL4HCSMMeB5nXAQ=";
      submodules = true;
    };
    "moonlight-common-c" = {
      repo = "moonlight-stream/moonlight-common-c";
      rev = "b4ee1cea3d19e13c0b37c26585e6b1ee174effcb";
      hash = "sha256-l4UMlfY523DhcuMDOHnYVYLRs2PxPrj7J2fiMveGvXk=";
      submodules = true;
    };
    plasma_wayland_protocols = {
      repo = "KDE/plasma-wayland-protocols";
      rev = "de088ef1c6115d9a4c8eab3dd00516959586721f";
      hash = "sha256-2Eqt0+24NEZSk3lEtvpkN5RGZ86EKi7/o4qovXk1hTw=";
    };
    simple_web_server = {
      repo = "LizardByte-infrastructure/Simple-Web-Server";
      rev = "546895a93a29062bb178367b46c7afb72da9881e";
      hash = "sha256-sIuZUqpK8eiPs1wIlE8hJgtynEoYpLxMaWxQGviifME=";
    };
    tray = {
      repo = "LizardByte/tray";
      rev = "c7b35bb6e3d32b5ce03ce9ef14c25cc178927b2e";
      hash = "sha256-GSei9VakYWxkMXJJMd7qr2mk/9uVHR3ZqVxjuYHqnMs=";
      submodules = true;
    };
    wayland_protocols = {
      repo = "LizardByte-infrastructure/wayland-protocols";
      rev = "cd14622888ca6f71f5162a1459681eb0bd58e6d0";
      hash = "sha256-LukbpVpSbwLQ6L6thqSULBn/z4Z6wf8I45/y8/+LU9E=";
    };
    wlr_protocols = {
      repo = "LizardByte-infrastructure/wlr-protocols";
      rev = "1106a4a1c57562ddd438c547da4c0d6dc150d624";
      hash = "sha256-xM+VjQ0ngYm3NLhAGKY6qrm2FFngUvpVe5Q0FudgD4g=";
    };
  };
  sunshineCpmSources = lib.mapAttrs (
    _: pin:
    pkgs.fetchgit {
      url = "https://github.com/${pin.repo}.git";
      inherit (pin) rev hash;
      fetchSubmodules = pin.submodules or false;
    }
  ) sunshineCpmPins;

  sunshine = pkgs.sunshine.overrideAttrs (old: {
    version = sunshineVersion;
    src = sunshineSrc;
    ui = sunshineUi;
    cmakeFlags =
      builtins.filter
        (flag: !(lib.hasPrefix "-DFFMPEG_PREPARED_BINARIES" flag))
        old.cmakeFlags
      ++ [ (lib.cmakeFeature "FFMPEG_PREPARED_BINARIES" "${sunshineFfmpeg}") ]
      ++ lib.mapAttrsToList (name: path: "-DCPM_${name}_SOURCE=${path}") sunshineCpmSources;
  });
in
{
  options.services.sunshine.switch-screen = lib.mkEnableOption "Switch screen when running a sunshine app";
  config = lib.mkIf config.services.sunshine.enable (
    let
      # An easier way to call the service below
      steam-run-url = pkgs.writeShellApplication {
        name = "steam-run-url";
        text = ''
          echo "$1" > "/run/user/${builtins.toString config.users.users.cubo.uid}/steam-run-url.fifo"
        '';
        # runtimeInputs = [
        #   pkgs.coreutils # For `id` command
        # ];
      };
    in
    {
      programs.steam.enable = lib.mkForce true;

      # For game streaming to moolight
      services.sunshine = {
        package = sunshine;
        autoStart = true;
        capSysAdmin = true;
        openFirewall = true;
        settings = {
          # KWin's screencast stops producing frames while the session is
          # locked, so it cannot be used to unlock remotely. KMS captures the
          # lock screen too, which is what makes remote unlocking possible.
          capture = "kms";
          # Mesa 26.3.1's RADV discards the contents of the imported KMS
          # scanout buffer when the Vulkan encoder transitions it from
          # VK_IMAGE_LAYOUT_UNDEFINED. That blanks the host display (it looks
          # like flickering as windows redraw) and sends black frames to the
          # client (Sunshine issue #6153). VAAPI uses the same hardware
          # encoder without touching the scanout buffer. Revisit once the
          # #6156 fix is in a Sunshine release.
          encoder = "vaapi";
          back_button_timeout = 2000;
          # The admin UI is reached through the host's Tailscale name, so that
          # origin must be allowed for state-changing POSTs (e.g. sending a PIN).
          # Comma-separated list; rendered as a plain key=value line.
          csrf_allowed_origins = "https://${config.networking.hostName}.tailae4b0c.ts.net:47990";
          global_prep_cmd = lib.mkIf cfg.switch-screen (
            builtins.toJSON [
              {
                do = "kscreen-doctor output.HDMI-A-1.enable output.DP-3.disable";
                undo = "kscreen-doctor output.DP-3.enable output.HDMI-A-1.disable";
              }
            ]
          );
        };
        applications = {
          env = {
            PATH = "$(PATH):$(HOME)/.local/bin";
          };
          apps =
            lib.optionals cfg.switch-screen [
              {
                # Skip the global monitor switch so this stays on the 1440p
                # DP-3 display instead of switching to the 1080p TV. Only
                # offered on hosts that actually have a display to switch to.
                name = "1440p Desktop";
                exclude-global-prep-cmd = true;
                image-path = "desktop.png";
              }
            ]
            ++ [
              {
                name = "Desktop";
                image-path = "desktop.png";
              }
              {
                name = "Steam Big Picture";
                prep-cmd = [
                  {
                    do = "steam-run-url steam://open/bigpicture";
                    undo = "steam-run-url steam://close/bigpicture";
                  }
                ];
                image-path = "steam.png";
              }
            ];
        };
      };

      # VAAPI encodes through an EGL context and asks for high priority.
      # The NixOS module only grants CAP_SYS_ADMIN, so add CAP_SYS_NICE too;
      # otherwise Sunshine warns and drops frames when the GPU is busy.
      security.wrappers.sunshine.capabilities = lib.mkForce "cap_sys_admin,cap_sys_nice+p";

      # A service used to fix steam not starting when running from sunshine
      # See https://discourse.nixos.org/t/sunshine-self-hosted-game-stream/25608/24
      systemd.user.services.steam-run-url-service = {
        enable = true;
        description = "Listen and starts steam games by id";
        wantedBy = [ "default.target" ];
        partOf = [ "default.target" ];
        wants = [ "default.target" ];
        after = [ "default.target" ];
        serviceConfig.Restart = "on-failure";
        script = toString (
          pkgs.writers.writePython3 "steam-run-url-service" { } ''
            import os
            from pathlib import Path
            import subprocess

            pipe_path = Path(f'/run/user/{os.getuid()}/steam-run-url.fifo')
            try:
                pipe_path.parent.mkdir(parents=True, exist_ok=True)
                pipe_path.unlink(missing_ok=True)
                os.mkfifo(pipe_path, 0o600)
                steam_env = os.environ.copy()
                steam_env["QT_QPA_PLATFORM"] = "wayland"
                while True:
                    with pipe_path.open(encoding='utf-8') as pipe:
                        subprocess.Popen(['steam', pipe.read().strip()], env=steam_env)
            finally:
                pipe_path.unlink(missing_ok=True)
          ''
        );
        path = [
          pkgs.gamemode
          pkgs.steam
        ];
      };

      # Allow running `steam-run-url` from shell for testing purposes
      environment.systemPackages = [ steam-run-url ];

      # Allow running `steam-run-url` from Sunshine without knowing the script's
      # absolute file path
      systemd.user.services.sunshine.path = [ steam-run-url ];
    }
  );

}
