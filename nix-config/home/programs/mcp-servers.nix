{
  pkgs,
  ...
}:
let
  # MCP servers are fetched on demand by pnpm and cached in the pnpm store.
  # Avoid installing them in home.activation: that runs on every switch,
  # requires network access, and cannot be rolled back by Nix.
  mkMcpWrapper =
    name: packageSpec:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [
        pkgs.nodejs_22
        pkgs.pnpm
      ];
      text = ''
        exec pnpm dlx ${packageSpec} "$@"
      '';
    };
in
{
  users.users.cubo.packages = [
    pkgs.pnpm

    # Pin versions here if you want reproducibility (e.g. pkg@1.2.3).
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
