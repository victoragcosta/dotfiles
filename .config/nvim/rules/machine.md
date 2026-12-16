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

- The shell is fish and commands may run non-interactively, so do not rely on
  abbreviations or aliases.
- Prefer `rg` over `grep -R` and `fd` over `find`.

## Temporary files

- `/tmp` is the scratch space for ad-hoc scripts and throwaway files. Creating,
  reading, editing and deleting there does not need approval, and a command
  that names a `/tmp` path explicitly is only vetted by the judge.
- Do not list or search the directory — `ls /tmp`, `tree /tmp`, `rg ... /tmp`,
  `find /tmp`, globs like `/tmp/*` — unless the task genuinely needs something
  you know is there. Other agents keep scratch files there, so enumeration is
  refused by the judge and asks the user first. Searching the working directory
  is fine even when that directory is `/tmp`. Clean up after yourself when you
  are done with a script.

## Agent memory

The `memory` tool keeps a per-project store in `<cwd>/memories`. Its index is
already in your prompt; read one file when its name matches the task, not the
whole directory.

- Save what the next agent cannot rediscover cheaply: commands that work (and
  those that fail, with why), environment quirks, project conventions,
  decisions and their reasoning. One topic per file, descriptive file name
  (`pnpm-test-quirks.md`, not `notes.md`).
- Update an existing memory before creating another; delete or rename entries
  that went stale. No secrets, tokens or transient task state.
- Project memory is invisible from other directories. A finding that holds for
  every project here (tool availability, NixOS behaviour, global conventions)
  belongs in this file instead — it is mounted as `/rules`, and edits to it ask
  for confirmation, so keep them short and factual.

