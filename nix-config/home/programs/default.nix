{ ... }: {
  imports = [
    ./appimage.nix
    ./controllers.nix
    ./games.nix
    ./general.nix
    ./mcp-servers.nix
    ./mongodb.nix
    ./neovim.nix
    ./steam.nix
    ./sunshine.nix
    ./tailscale.nix
  ];
}
