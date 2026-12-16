if status is-interactive
    set -gx PNPM_HOME /home/cubo/.local/share/pnpm
    fish_add_path --path $HOME/.local/bin $PNPM_HOME

    abbr -a -- cd.. 'cd ..'
    abbr -a -- cd. 'cd ..'
    abbr -a -- wake-deskcubo 'wakeonlan a8:a1:59:3f:01:86'
    abbr -a -- deploy-cubopi 'nixos-rebuild switch --flake /home/cubo/dotfiles/nix-config#cubopi --target-host cubo@cubopi.tailae4b0c.ts.net -S'
end
