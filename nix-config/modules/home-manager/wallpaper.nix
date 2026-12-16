{ lib, osConfig, ... }:
lib.mkIf osConfig.my.desktop.enable {
  # Shared wallpaper for the Plasma desktop and Ghostty's background image.
  # Keeping it under ~/.local/share/wallpapers gives both consumers a stable
  # path (store paths from the flake source can be garbage collected).
  xdg.dataFile."wallpapers/japan.jpg".source = ./files/wallpapers/japan.jpg;
}
