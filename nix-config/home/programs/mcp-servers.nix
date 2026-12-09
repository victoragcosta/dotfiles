{
  pkgs,
  ...
}:
let
  # MCP servers are fetched on demand by pnpm and cached in the pnpm store.
  # Avoid installing them in home.activation: that runs on every switch,
  # requires network access, and cannot be rolled back by Nix.
  # `extraArgs` carries flags that cannot live in the JSON config because they
  # need Nix store paths (e.g. the browser executable).
  mkMcpWrapperWithArgs =
    {
      name,
      packageSpec,
      extraArgs ? "",
    }:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [
        pkgs.nodejs_22
        pkgs.pnpm
      ];
      text = ''
        exec pnpm dlx ${packageSpec} ${extraArgs} "$@"
      '';
    };

  mkMcpWrapper = name: packageSpec: mkMcpWrapperWithArgs { inherit name packageSpec; };

  # Brave is the only Chrome-family browser installed system-wide (see
  # configs/base.nix). This launcher opens an ordinary visible window on a
  # dedicated profile with the DevTools endpoint enabled, so the user and the
  # agent drive the same browser and ~/.cache/brave-debug keeps logins across
  # restarts. The everyday profile cannot be used for this: Chromium >= 136
  # ignores --remote-debugging-port when the user-data-dir is the default one.
  braveDebug = pkgs.writeShellApplication {
    name = "brave-debug";
    runtimeInputs = [ pkgs.brave ];
    text = ''
      exec brave \
        --remote-debugging-port=9222 \
        --user-data-dir="$HOME/.cache/brave-debug" \
        --no-first-run \
        --no-default-browser-check \
        "$@"
    '';
  };
in
{
  users.users.cubo.packages = [
    pkgs.pnpm
    braveDebug

    # Pin versions here if you want reproducibility (e.g. pkg@1.2.3).
    #
    # chrome-devtools-mcp attaches to the brave-debug window over CDP and
    # starts it on first use. Attaching (--browserUrl) and launching
    # (--executablePath) are mutually exclusive modes, hence the explicit
    # branches. mcp-hub spawns servers with a scrubbed environment (only HOME
    # survives), so DISPLAY/XAUTHORITY only reach this script because
    # ~/.config/mcphub/servers.json forwards them; without a display (a hub
    # started over SSH, say) Chromium cannot open a window, so fall back to a
    # private headless browser. `--no-usageStatistics` opts out of the usage
    # data chrome-devtools-mcp sends to Google.
    (pkgs.writeShellApplication {
      name = "mcp-chrome-devtools";
      runtimeInputs = [
        pkgs.nodejs_22
        pkgs.pnpm
        pkgs.curl
        pkgs.coreutils
        pkgs.util-linux
        braveDebug
      ];
      text = ''
        cdpUrl="http://127.0.0.1:9222"

        # Nothing listening yet: start the shared browser, detached, with its
        # stdio redirected - this process's stdout carries the MCP JSON-RPC
        # stream. Only worthwhile when there is a display to open on.
        if [ -n "''${DISPLAY:-}" ] && ! curl -sf -m 1 "$cdpUrl/json/version" >/dev/null 2>&1; then
          setsid brave-debug </dev/null >/dev/null 2>&1 &
          for _ in $(seq 1 40); do
            sleep 0.5
            curl -sf -m 1 "$cdpUrl/json/version" >/dev/null 2>&1 && break
          done
        fi

        # No --idleTimeout here: the attached browser belongs to the user, so
        # the server must not close it when the agent goes quiet.
        if curl -sf -m 1 "$cdpUrl/json/version" >/dev/null 2>&1; then
          exec pnpm dlx chrome-devtools-mcp@latest \
            --no-usageStatistics \
            --browserUrl="$cdpUrl" \
            "$@"
        fi

        # Fallback: launch a private browser, headless when no display exists.
        # It exits after 30 idle minutes, unlike brave-debug.
        launchArgs=(
          --executablePath ${pkgs.brave}/bin/brave
          --idleTimeout 30m
          --no-usageStatistics
        )
        if [ -z "''${DISPLAY:-}" ]; then
          launchArgs+=(--headless)
        fi
        exec pnpm dlx chrome-devtools-mcp@latest "''${launchArgs[@]}" "$@"
      '';
    })

    # Playwright is the deterministic driver for repeatable user flows and E2E
    # work; chrome-devtools above is for debugging and performance. Same Brave
    # binary, a persistent profile so logins survive restarts, and an output
    # directory under the cache so projects stay clean. The idle timeout is in
    # milliseconds (30 minutes); a headful browser otherwise never closes.
    (mkMcpWrapperWithArgs {
      name = "mcp-playwright";
      packageSpec = "@playwright/mcp@latest";
      extraArgs = "--executable-path ${pkgs.brave}/bin/brave --user-data-dir \"$HOME/.cache/playwright-mcp/chrome-profile\" --output-dir \"$HOME/.cache/playwright-mcp/output\" --idle-timeout 1800000";
    })

    (mkMcpWrapper "mcp-context7" "@upstash/context7-mcp@latest")

    # Endpoint, local schema and auth notes live in the project's
    # `.mcphub/servers.json` (Vendiz Server), not in this machine-wide file.
    (mkMcpWrapper "mcp-graphql" "mcp-graphql@latest")

    (mkMcpWrapper "mcp-next" "next-devtools-mcp@latest")
    (mkMcpWrapper "mcp-shadcn" "@jpisnice/shadcn-ui-mcp-server")
    # No `--readOnly`: the dev database must accept writes (creates, updates,
    # deletes). `MDB_MCP_READ_ONLY` is left unset, which defaults to false.
    (mkMcpWrapper "mcp-mongo" "mongodb-mcp-server@latest")

    # The hub that mcphub.nvim (the CodeCompanion extension) spawns. Pinned on
    # purpose: mcphub 6.2.0 rejects any other major version (see
    # REQUIRED_NODE_VERSION in mcphub/utils/version.lua), so `@latest` would
    # break the plugin as soon as mcp-hub ships 5.x.
    (mkMcpWrapper "mcp-hub" "mcp-hub@4.2.1")
  ];
}
