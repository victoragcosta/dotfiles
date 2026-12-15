#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED_DIR="$SCRIPT_DIR/.shared"

if [ ! -d "$SHARED_DIR" ]; then
  echo "No .shared directory at $SHARED_DIR"
  exit 0
fi

shopt -s nullglob dotglob
shared_items=("$SHARED_DIR"/*)
shopt -u nullglob dotglob

if [ "${#shared_items[@]}" -eq 0 ]; then
  echo "Nothing to link from $SHARED_DIR"
  exit 0
fi

# Collect worktree paths from porcelain output, skipping the bare entry.
worktrees=()
current=""
is_bare=0
while IFS= read -r line; do
  case "$line" in
    "worktree "*) current="${line#worktree }"; is_bare=0 ;;
    "bare") is_bare=1 ;;
    "")
      if [ -n "$current" ] && [ "$is_bare" -eq 0 ]; then worktrees+=("$current"); fi
      current=""; is_bare=0
      ;;
  esac
done < <(git -C "$SCRIPT_DIR" worktree list --porcelain)
if [ -n "$current" ] && [ "$is_bare" -eq 0 ]; then worktrees+=("$current"); fi

for wt in "${worktrees[@]}"; do
  [ -d "$wt" ] || continue
  echo "$wt"
  for item in "${shared_items[@]}"; do
    name="$(basename "$item")"
    target="$wt/$name"
    if [ -L "$target" ]; then
      echo "  already linked: $name"
    elif [ -e "$target" ]; then
      echo "  skipped (exists, not a symlink): $name"
    else
      ln -s "$item" "$target"
      echo "  linked: $name"
    fi
  done
done
