{ ... }:
{
  programs.zellij = {
    enable = true;
    enableFishIntegration = false;
    layouts.vendiz = ./files/zellij/layouts/vendiz.kdl;
    # Main config lives in a plain KDL file for syntax highlighting.
  };

  xdg.configFile."zellij/config.kdl".source = ./files/zellij/config.kdl;
}
