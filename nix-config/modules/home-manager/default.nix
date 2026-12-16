{ lib, ... }:
{
  imports = [
    ./plasma.nix
    ./fish.nix
    ./starship.nix
    ./ghostty.nix
    ./wallpaper.nix
    ./zellij.nix
  ];

  # Set Home Manager state version to match NixOS system.stateVersion
  home.stateVersion = lib.mkDefault "25.05";

  # Home Manager needs a bit of information about you and the paths it should
  # manage.
  home.username = "cubo";
  home.homeDirectory = "/home/cubo";

  # Optional: Allow Home Manager to manage itself
  programs.home-manager.enable = true;
}
