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
    (mkMcpWrapper "mcp-mongo" "mongodb-mcp-server@latest --readOnly")
  ];
}
