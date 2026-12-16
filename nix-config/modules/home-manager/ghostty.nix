{ lib, osConfig, ... }:
lib.mkIf osConfig.my.desktop.enable {
  programs.ghostty = {
    enable = true;
    enableFishIntegration = false;
    # Configuration is kept in a plain Ghostty config file.
  };

  xdg.configFile."ghostty/config".source = ./files/ghostty/config;
  xdg.dataFile."wallpapers/japan.jpg".source = ./files/wallpapers/japan.jpg;
}
