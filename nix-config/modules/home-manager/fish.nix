{ ... }:
{
  programs.fish = {
    enable = true;
    generateCompletions = true;
  };

  # User fish configuration lives in plain fish files for syntax highlighting.
  xdg.configFile."fish/conf.d/cubo.fish".source = ./files/fish/conf.d/cubo.fish;
  xdg.configFile."fish/functions/neovide.fish".source = ./files/fish/functions/neovide.fish;
}
