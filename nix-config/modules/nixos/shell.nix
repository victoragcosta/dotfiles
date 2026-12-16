{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Install fonts
  fonts.packages = with pkgs; [
    nerd-fonts.fira-code
    fira-code
  ];

  # Wake-on-LAN helper for waking deskcubo from other hosts (mainly cubopi).
  environment.systemPackages = [ pkgs.wakeonlan ];

  # Prefer Neovim over the NixOS nano default.
  environment.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  # Fish shell: system login shell, NixOS environment translation and
  # man-page completions. User-level fish config lives in Home Manager.
  programs.fish = {
    enable = true;
    generateCompletions = true;
  };

  environment.shells = [ pkgs.fish ];

  users.defaultUserShell = pkgs.fish;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.cubo = {
    uid = 1000;
    isNormalUser = true;
    description = "Victor";
    extraGroups = [
      "networkmanager"
      "wheel"
    ]
    ++ lib.optionals config.my.desktop.enable [
      # uinput is needed for sunshine
      "uinput"
    ];
    shell = pkgs.fish;
  };
}
