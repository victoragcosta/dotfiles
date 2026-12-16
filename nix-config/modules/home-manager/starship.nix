{ ... }:
{
  programs.starship = {
    enable = true;
    enableFishIntegration = true;
    # Configuration is kept in a plain TOML file for syntax highlighting.
  };

  xdg.configFile."starship.toml".source = ./files/starship.toml;
}
