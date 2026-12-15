# git-wt-clone

One-command clone into a bare-repo + worktrees wrapper (the "twiced.de" layout).

Installed for every host via Home Manager/NixOS (`users.users.cubo.packages`) as
`git-wt-clone`, so git exposes it as `git wt-clone`.

## Usage

```sh
git wt-clone [options] <repository> [<directory>]
```

`<repository>` accepts anything `git clone` accepts (ssh, https, local path,
`file://`). If `<directory>` is omitted, the name is derived like `git clone`
(last path segment, stripping a trailing `/` and `.git`).

Options:

- `-b, --branch <branch>` — initial worktree for `<branch>` instead of the
  remote's default branch.
- `-w, --worktree <branch>` — additional worktree (repeatable). The default
  branch worktree is still created unless `-b` replaces it.
- `--all-worktrees` — worktree for every branch on the remote.
- `--no-worktree` — only create the wrapper (`.bare`, `.git`, `.shared`,
  helpers).
- `-o, --origin <name>` — remote name (default `origin`).
- `-h, --help` — show help.

The result looks like:

```
my-project/
├── .bare/                 # shared bare git database
├── .git                   # gitdir: ./.bare
├── .shared/               # files symlinked into every worktree
├── new-worktree.sh        # <branch> [--new]
├── sync-shared.sh         # idempotently link .shared/* into worktrees
└── main/                  # one worktree per branch; feat/foo nests
```

Example:

```sh
git wt-clone git@github.com:me/project.git
git wt-clone -b develop -w feat/a -w feat/b git@github.com:me/project.git
git wt-clone --all-worktrees /path/to/local/repo ./my-wrapper
```

Inside the wrapper:

```sh
./new-worktree.sh feat/new --new   # branch from the default branch, then sync
./new-worktree.sh existing-branch  # checkout an existing branch
./sync-shared.sh                   # link everything in .shared/ into worktrees
```

## Packaging

`package.nix` builds the command with `writeShellApplication`, installs the
helper scripts as package data under `$out/share/git-wt-clone/`, and exposes it
as the flake package `.#git-wt-clone`. Helpers are copied into each wrapper by
`git-wt-clone`; the command resolves them relative to its own installed path.

## Tests

Non-network tests use a temporary local fixture repository:

```sh
./run-tests.sh
```

To test the Nix-built package instead of the source tree:

```sh
nix build /path/to/nix-config#git-wt-clone
GIT_WT_CLONE_BIN=/path/to/nix-config/result/bin/git-wt-clone ./run-tests.sh
```
