#!/usr/bin/env bash
set -euo pipefail

if [ $# -eq 0 ] || [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
  echo "Usage: ./new-worktree.sh <branch-name> [--new]"
  echo ""
  echo "  <branch-name>        Checkout existing branch"
  echo "  <branch-name> --new  Create new branch and worktree"
  echo ""
  echo "All files in .shared/ are symlinked into the worktree."
  exit 0
fi

BRANCH_NAME="$1"
CREATE_NEW="${2:-}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKTREE_DIR="$SCRIPT_DIR/$BRANCH_NAME"

if [ "$CREATE_NEW" = "--new" ]; then
  git -C "$SCRIPT_DIR" worktree add -b "$BRANCH_NAME" "$WORKTREE_DIR"
else
  git -C "$SCRIPT_DIR" worktree add "$WORKTREE_DIR" "$BRANCH_NAME"
fi

if [ -x "$SCRIPT_DIR/sync-shared.sh" ]; then
  "$SCRIPT_DIR/sync-shared.sh"
fi

echo "Worktree ready: $WORKTREE_DIR"
