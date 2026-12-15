
# dotfiles

All dotfiles useful for setting up my development environment just as I like it

## `git wt-clone`

`nix-config` packages `git-wt-clone`, installed on all hosts, which clones a
repository into a bare-repo worktree wrapper (`.bare/`, `.git`, `.shared/`,
worktree helpers) in one step:

```sh
git wt-clone [options] <repository> [<directory>]
git wt-clone -b develop -w feat/a -w feat/b <repository>
git wt-clone --all-worktrees <repository>
git wt-clone --no-worktree <repository>
```

See `nix-config/packages/git-wt-clone/README.md` for usage and tests. Run the
non-network test suite directly with:

```sh
nix-config/packages/git-wt-clone/run-tests.sh
```
