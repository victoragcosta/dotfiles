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
in
{
  users.users.cubo.packages = [
    pkgs.pnpm

    # Pin versions here if you want reproducibility (e.g. pkg@1.2.3).
    # Brave is the only Chrome-family browser installed system-wide (see
    # configs/base.nix), so point Puppeteer at it instead of a Chrome install
    # NixOS does not have. The profile is persistent (logins survive restarts)
    # and the browser shuts down after 30 idle minutes. `--no-usageStatistics`
    # opts out of the usage data chrome-devtools-mcp sends to Google.
    (mkMcpWrapperWithArgs {
      name = "mcp-chrome-devtools";
      packageSpec = "chrome-devtools-mcp@latest";
      extraArgs = "--executablePath ${pkgs.brave}/bin/brave --idleTimeout 30m --no-usageStatistics";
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
