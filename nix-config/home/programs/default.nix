{ ... }: {
  imports = [
    ./appimage.nix
    ./controllers.nix
    ./games.nix
    ./general.nix
    ./git-wt-clone.nix
    ./mcp-servers.nix
    ./mongodb.nix
    ./neovim.nix
    ./steam.nix
    ./sunshine.nix
    ./tailscale.nix
  ];
}
