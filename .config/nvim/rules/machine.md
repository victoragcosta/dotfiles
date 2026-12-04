# Machine facts

This machine is NixOS with Home Manager. Do not assume a generic Linux
environment: check what is actually installed before writing commands.

## Interpreters and tools

- No Python: `python`, `python3`, `pip`, `pip3` and `uv` are all absent. Do not
  write Python scripts or suggest `pip install`.
- Node.js 22 is available via `node`, `npm`, `npx` and `pnpm`. Use Node for
  scripts and `pnpm dlx <package>` for one-off CLIs (cached in the pnpm store).
- Also available: `rg`, `fd`, `curl`, `git`, `cargo`, `gcc`.
- Missing: `jq`, `make`, `go`.
- Anything else can run without a global install via
  `nix shell nixpkgs#<package> -c <command>` (or `nix run nixpkgs#<package> -- ...` or `nix-shell -p <package> --run <command>`).

## Conventions

- The shell is zsh and commands may run non-interactively, so do not rely on
  aliases.
- Prefer `rg` over `grep -R` and `fd` over `find`.
