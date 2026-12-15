#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CLI="${GIT_WT_CLONE_BIN:-$SCRIPT_DIR/bin/git-wt-clone}"

if [ ! -x "$CLI" ]; then
  printf 'error: command not executable: %s\n' "$CLI" >&2
  exit 1
fi

TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/git-wt-clone-test.XXXXXX")"
cleanup_test_root() {
  rm -rf -- "$TEST_ROOT"
}
trap cleanup_test_root EXIT

export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig-global"
: > "$GIT_CONFIG_GLOBAL"

FIXTURE="$TEST_ROOT/remote-repo"

git init --quiet --initial-branch=trunk "$FIXTURE"
git -C "$FIXTURE" config user.name "Test User"
git -C "$FIXTURE" config user.email "test@example.com"
printf 'trunk\n' > "$FIXTURE/base.txt"
git -C "$FIXTURE" add base.txt
git -C "$FIXTURE" commit --quiet -m "base"

git -C "$FIXTURE" branch feat/foo
git -C "$FIXTURE" branch other
git -C "$FIXTURE" checkout --quiet other
printf 'other\n' > "$FIXTURE/other.txt"
git -C "$FIXTURE" add other.txt
git -C "$FIXTURE" commit --quiet -m "other change"
git -C "$FIXTURE" checkout --quiet feat/foo
printf 'feat\n' > "$FIXTURE/feat.txt"
git -C "$FIXTURE" add feat.txt
git -C "$FIXTURE" commit --quiet -m "feat change"
git -C "$FIXTURE" checkout --quiet trunk

# URL rewrites used only by the directory-derivation tests so the URL forms
# clone the local fixture without touching the network.
git config --file "$GIT_CONFIG_GLOBAL" --add "url.$FIXTURE.insteadOf" "git@host:org/Repo.git"
git config --file "$GIT_CONFIG_GLOBAL" --add "url.$FIXTURE.insteadOf" "https://example.com/org/MyRepo.git"

assert_eq() {
  local expected="$1" actual="$2" label="${3:-value}"
  if [ "$expected" != "$actual" ]; then
    printf '  FAIL: %s\n    expected: %q\n    actual:   %q\n' "$label" "$expected" "$actual" >&2
    return 1
  fi
  return 0
}

assert_contains() {
  local haystack="$1" needle="$2" label="${3:-output}"
  case "$haystack" in
    *"$needle"*) ;;
    *)
      printf '  FAIL: %s does not contain %q\n' "$label" "$needle" >&2
      printf '  actual: %q\n' "$haystack" >&2
      return 1
      ;;
  esac
  return 0
}

assert_dir() {
  if [ ! -d "$1" ]; then
    printf '  FAIL: expected directory: %s\n' "$1" >&2
    return 1
  fi
  return 0
}

assert_file() {
  if [ ! -f "$1" ]; then
    printf '  FAIL: expected file: %s\n' "$1" >&2
    return 1
  fi
  return 0
}

assert_executable() {
  if [ ! -x "$1" ]; then
    printf '  FAIL: expected executable file: %s\n' "$1" >&2
    return 1
  fi
  return 0
}

assert_not_exists() {
  if [ -e "$1" ] || [ -L "$1" ]; then
    printf '  FAIL: path should not exist: %s\n' "$1" >&2
    return 1
  fi
  return 0
}

assert_symlink_to() {
  local link="$1" expected="$2" actual
  if [ ! -L "$link" ]; then
    printf '  FAIL: expected symlink: %s\n' "$link" >&2
    return 1
  fi
  actual="$(readlink -- "$link")"
  assert_eq "$expected" "$actual" "symlink target of $link"
}

count_worktrees() {
  local wrap="$1" count=0 line
  while IFS= read -r line; do
    case "$line" in
      "worktree "*) count=$((count + 1)) ;;
    esac
  done < <(git -C "$wrap" worktree list --porcelain)
  printf '%s\n' "$count"
}

test_default_run() {
  local t="$TEST_ROOT/default-run" wrap out wt_list
  mkdir -p "$t"
  wrap="$t/my-project"
  out="$("$CLI" "$FIXTURE" "$wrap" 2>"$t/stderr")"

  assert_dir "$wrap/.bare"
  assert_file "$wrap/.git"
  assert_eq "gitdir: ./.bare" "$(cat "$wrap/.git")" ".git pointer"
  assert_dir "$wrap/.shared"
  assert_executable "$wrap/new-worktree.sh"
  assert_executable "$wrap/sync-shared.sh"

  assert_dir "$wrap/trunk"
  assert_file "$wrap/trunk/base.txt"
  assert_not_exists "$wrap/trunk/other.txt"
  assert_not_exists "$wrap/trunk/feat.txt"
  assert_eq "trunk" "$(git -C "$wrap/trunk" rev-parse --abbrev-ref HEAD)" "default worktree branch"
  assert_eq "" "$(git -C "$wrap/trunk" status --porcelain)" "clean worktree status"
  assert_eq "origin/trunk" "$(git -C "$wrap/trunk" rev-parse --abbrev-ref '@{upstream}')" "upstream tracking"

  assert_eq "+refs/heads/*:refs/remotes/origin/*" "$(git -C "$wrap" config --get remote.origin.fetch)" "fetch refspec"
  assert_eq "refs/heads/trunk" "$(git -C "$wrap/.bare" symbolic-ref HEAD)" "bare HEAD"
  assert_eq "refs/remotes/origin/trunk" "$(git -C "$wrap" symbolic-ref refs/remotes/origin/HEAD)" "origin/HEAD"
  assert_eq "2" "$(count_worktrees "$wrap")" "worktree count"

  wt_list="$(git -C "$wrap" worktree list --porcelain)"
  assert_contains "$wt_list" "$wrap/.bare" "bare worktree entry"
  assert_contains "$wt_list" "$wrap/trunk" "trunk worktree entry"
  assert_contains "$wt_list" "branch refs/heads/trunk" "trunk branch entry"

  assert_contains "$out" "$wrap" "summary target"
  assert_contains "$out" "trunk" "summary worktree"
}

test_branch_option() {
  local t="$TEST_ROOT/branch-option" wrap wrap2
  mkdir -p "$t"
  wrap="$t/proj-long"
  "$CLI" --branch other "$FIXTURE" "$wrap" >/dev/null
  assert_dir "$wrap/other"
  assert_not_exists "$wrap/trunk"
  assert_eq "other" "$(git -C "$wrap/other" rev-parse --abbrev-ref HEAD)" "selected branch"
  assert_file "$wrap/other/other.txt"
  assert_not_exists "$wrap/other/feat.txt"
  assert_eq "2" "$(count_worktrees "$wrap")" "worktree count"
  assert_eq "origin/other" "$(git -C "$wrap/other" rev-parse --abbrev-ref '@{upstream}')" "upstream tracking"

  wrap2="$t/proj-short"
  "$CLI" -b other "$FIXTURE" "$wrap2" >/dev/null
  assert_dir "$wrap2/other"
  assert_not_exists "$wrap2/trunk"
  assert_eq "other" "$(git -C "$wrap2/other" rev-parse --abbrev-ref HEAD)" "short -b branch"
}

test_additional_worktrees() {
  local t="$TEST_ROOT/additional" wrap
  mkdir -p "$t"
  wrap="$t/proj"
  "$CLI" -w other -w feat/foo --worktree=trunk "$FIXTURE" "$wrap" >/dev/null
  assert_dir "$wrap/trunk"
  assert_dir "$wrap/other"
  assert_dir "$wrap/feat/foo"
  assert_eq "4" "$(count_worktrees "$wrap")" "worktree count (deduplicated)"
  assert_eq "other" "$(git -C "$wrap/other" rev-parse --abbrev-ref HEAD)" "other branch"
  assert_eq "feat/foo" "$(git -C "$wrap/feat/foo" rev-parse --abbrev-ref HEAD)" "slash branch"
  assert_eq "$wrap/feat/foo" "$(git -C "$wrap/feat/foo" rev-parse --show-toplevel)" "nested worktree path"
  assert_file "$wrap/feat/foo/feat.txt"
  assert_eq "" "$(git -C "$wrap/feat/foo" status --porcelain)" "slash worktree clean"
  assert_not_exists "$wrap/feat_foo"
}

test_all_worktrees() {
  local t="$TEST_ROOT/all-worktrees" wrap
  mkdir -p "$t"
  wrap="$t/proj"
  "$CLI" --all-worktrees "$FIXTURE" "$wrap" >/dev/null
  assert_dir "$wrap/trunk"
  assert_dir "$wrap/other"
  assert_dir "$wrap/feat/foo"
  assert_eq "4" "$(count_worktrees "$wrap")" "worktree count"
  assert_not_exists "$wrap/HEAD"
  assert_eq "trunk" "$(git -C "$wrap/trunk" rev-parse --abbrev-ref HEAD)" "trunk"
  assert_eq "other" "$(git -C "$wrap/other" rev-parse --abbrev-ref HEAD)" "other"
  assert_eq "feat/foo" "$(git -C "$wrap/feat/foo" rev-parse --abbrev-ref HEAD)" "feat/foo"
  assert_eq "origin" "$(git -C "$wrap" config --get branch.other.remote)" "other tracking remote"
  assert_eq "refs/heads/other" "$(git -C "$wrap" config --get branch.other.merge)" "other tracking merge"
  assert_eq "origin" "$(git -C "$wrap" config --get branch.feat/foo.remote)" "slash branch tracking remote"
  assert_eq "refs/heads/feat/foo" "$(git -C "$wrap" config --get branch.feat/foo.merge)" "slash branch tracking merge"
}

test_no_worktree() {
  local t="$TEST_ROOT/no-worktree" wrap
  mkdir -p "$t"
  wrap="$t/proj"
  "$CLI" --no-worktree "$FIXTURE" "$wrap" >/dev/null
  assert_dir "$wrap/.bare"
  assert_file "$wrap/.git"
  assert_dir "$wrap/.shared"
  assert_executable "$wrap/new-worktree.sh"
  assert_executable "$wrap/sync-shared.sh"
  assert_eq "1" "$(count_worktrees "$wrap")" "only bare entry"
  assert_not_exists "$wrap/trunk"
  assert_not_exists "$wrap/other"
  assert_not_exists "$wrap/feat"
  assert_eq "refs/heads/trunk" "$(git -C "$wrap/.bare" symbolic-ref HEAD)" "bare HEAD set"
  assert_eq "+refs/heads/*:refs/remotes/origin/*" "$(git -C "$wrap" config --get remote.origin.fetch)" "fetch refspec"
}

test_origin_option() {
  local t="$TEST_ROOT/origin-option" wrap
  mkdir -p "$t"
  wrap="$t/proj"
  "$CLI" -o upstream "$FIXTURE" "$wrap" >/dev/null
  assert_eq "+refs/heads/*:refs/remotes/upstream/*" "$(git -C "$wrap" config --get remote.upstream.fetch)" "custom origin fetch refspec"
  assert_eq "upstream/trunk" "$(git -C "$wrap/trunk" rev-parse --abbrev-ref '@{upstream}')" "custom origin upstream tracking"
  assert_eq "refs/remotes/upstream/trunk" "$(git -C "$wrap" symbolic-ref refs/remotes/upstream/HEAD)" "custom origin HEAD"
  if git -C "$wrap" config --get remote.origin.url >/dev/null 2>&1; then
    printf '  FAIL: remote.origin.url should not exist when using -o upstream\n' >&2
    return 1
  fi
}

test_slash_branch() {
  local t="$TEST_ROOT/slash-branch" wrap
  mkdir -p "$t"
  wrap="$t/proj"
  "$CLI" -b feat/foo "$FIXTURE" "$wrap" >/dev/null
  assert_dir "$wrap/feat/foo"
  assert_eq "$wrap/feat/foo" "$(git -C "$wrap/feat/foo" rev-parse --show-toplevel)" "nested worktree toplevel"
  assert_eq "feat/foo" "$(git -C "$wrap/feat/foo" rev-parse --abbrev-ref HEAD)" "branch name with slash preserved"
  assert_file "$wrap/feat/foo/feat.txt"
  assert_eq "" "$(git -C "$wrap/feat/foo" status --porcelain)" "clean status"
  assert_not_exists "$wrap/feat_foo"
  assert_not_exists "$wrap/feat%2Ffoo"
}

test_target_handling() {
  local t="$TEST_ROOT/target" nonempty empty status file_target
  mkdir -p "$t"

  nonempty="$t/non-empty"
  mkdir -p "$nonempty"
  printf 'keep me\n' > "$nonempty/keep.txt"
  status=0
  "$CLI" "$FIXTURE" "$nonempty" >/dev/null 2>"$t/nonempty.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected non-zero exit for non-empty target\n' >&2
    return 1
  fi
  assert_eq "keep me" "$(cat "$nonempty/keep.txt")" "existing file untouched"
  assert_not_exists "$nonempty/.bare"
  assert_not_exists "$nonempty/.git"
  assert_eq "keep.txt" "$(ls -A -- "$nonempty")" "existing directory contents unchanged"
  assert_contains "$(cat "$t/nonempty.err")" "not an empty directory" "non-empty error message"

  empty="$t/empty"
  mkdir -p "$empty"
  "$CLI" "$FIXTURE" "$empty" >/dev/null
  assert_dir "$empty/.bare"
  assert_file "$empty/.git"
  assert_dir "$empty/trunk"
  assert_file "$empty/trunk/base.txt"

  file_target="$t/existing-file"
  printf 'file content\n' > "$file_target"
  status=0
  "$CLI" "$FIXTURE" "$file_target" >/dev/null 2>"$t/file-target.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected non-zero exit for existing file target\n' >&2
    return 1
  fi
  assert_eq "file content" "$(cat "$file_target")" "existing file untouched"
}

test_directory_derivation() {
  local t="$TEST_ROOT/dir-derivation" work
  mkdir -p "$t"

  work="$t/local"
  mkdir -p "$work"
  (cd "$work" && "$CLI" "$FIXTURE/" >/dev/null)
  assert_dir "$work/remote-repo/.bare"
  assert_dir "$work/remote-repo/trunk"

  ln -s "$FIXTURE" "$t/local-remote.git"
  work="$t/local-git-suffix"
  mkdir -p "$work"
  (cd "$work" && "$CLI" "$t/local-remote.git" >/dev/null)
  assert_dir "$work/local-remote/.bare"
  assert_dir "$work/local-remote/trunk"

  work="$t/scp"
  mkdir -p "$work"
  (cd "$work" && "$CLI" git@host:org/Repo.git >/dev/null)
  assert_dir "$work/Repo/.bare"
  assert_dir "$work/Repo/trunk"
  assert_not_exists "$work/Repo.git"

  work="$t/https"
  mkdir -p "$work"
  (cd "$work" && "$CLI" https://example.com/org/MyRepo.git >/dev/null)
  assert_dir "$work/MyRepo/.bare"
  assert_dir "$work/MyRepo/trunk"
  assert_not_exists "$work/MyRepo.git"
}

test_helpers() {
  local t="$TEST_ROOT/helpers" wrap out out2 new_out existing_out
  mkdir -p "$t"
  wrap="$t/proj"
  "$CLI" -w other "$FIXTURE" "$wrap" >/dev/null

  printf 'shared secret\n' > "$wrap/.shared/secret.txt"
  printf 'DOTENV=1\n' > "$wrap/.shared/.env"
  printf 'real content\n' > "$wrap/other/secret.txt"

  out="$("$wrap/sync-shared.sh")"
  assert_symlink_to "$wrap/trunk/secret.txt" "$wrap/.shared/secret.txt"
  assert_symlink_to "$wrap/trunk/.env" "$wrap/.shared/.env"
  assert_symlink_to "$wrap/other/.env" "$wrap/.shared/.env"
  assert_eq "shared secret" "$(cat "$wrap/trunk/secret.txt")" "linked content"
  if [ -L "$wrap/other/secret.txt" ]; then
    printf '  FAIL: real file was replaced by a symlink\n' >&2
    return 1
  fi
  assert_eq "real content" "$(cat "$wrap/other/secret.txt")" "real file preserved"
  assert_contains "$out" "linked: secret.txt" "sync output linked"
  assert_contains "$out" "skipped (exists, not a symlink): secret.txt" "sync output skipped"

  out2="$("$wrap/sync-shared.sh")"
  assert_contains "$out2" "already linked: secret.txt" "sync idempotent output"
  assert_symlink_to "$wrap/trunk/secret.txt" "$wrap/.shared/secret.txt"
  assert_eq "real content" "$(cat "$wrap/other/secret.txt")" "real file still preserved"

  new_out="$("$wrap/new-worktree.sh" feat/new --new)"
  assert_dir "$wrap/feat/new"
  assert_eq "feat/new" "$(git -C "$wrap/feat/new" rev-parse --abbrev-ref HEAD)" "new branch"
  assert_eq "$(git -C "$wrap/trunk" rev-parse HEAD)" "$(git -C "$wrap/feat/new" rev-parse HEAD)" "branched from default branch"
  assert_file "$wrap/feat/new/base.txt"
  assert_not_exists "$wrap/feat/new/other.txt"
  assert_not_exists "$wrap/feat/new/feat.txt"
  assert_symlink_to "$wrap/feat/new/secret.txt" "$wrap/.shared/secret.txt"
  assert_symlink_to "$wrap/feat/new/.env" "$wrap/.shared/.env"
  assert_contains "$new_out" "Worktree ready" "new-worktree output"

  existing_out="$("$wrap/new-worktree.sh" feat/foo)"
  assert_dir "$wrap/feat/foo"
  assert_eq "feat/foo" "$(git -C "$wrap/feat/foo" rev-parse --abbrev-ref HEAD)" "existing branch worktree"
  assert_file "$wrap/feat/foo/feat.txt"
  assert_symlink_to "$wrap/feat/foo/secret.txt" "$wrap/.shared/secret.txt"
  assert_contains "$existing_out" "Worktree ready" "existing branch output"
}

test_empty_remote() {
  local t="$TEST_ROOT/empty-remote" src wrap wrap2 target2 status
  mkdir -p "$t"
  src="$t/empty-src"
  git init --quiet --initial-branch=trunk "$src"

  wrap="$t/wrapper"
  "$CLI" "$src" "$wrap" >"$t/stdout" 2>"$t/stderr"
  assert_dir "$wrap/.bare"
  assert_dir "$wrap/.shared"
  assert_file "$wrap/.git"
  assert_executable "$wrap/new-worktree.sh"
  assert_executable "$wrap/sync-shared.sh"
  assert_eq "1" "$(count_worktrees "$wrap")" "no worktree for empty repo"
  assert_contains "$(cat "$t/stderr")" "warning" "empty repo warning"

  target2="$t/explicit"
  status=0
  "$CLI" -b trunk "$src" "$target2" >/dev/null 2>"$t/explicit.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected failure when explicitly requesting a worktree in an empty repo\n' >&2
    return 1
  fi
  assert_not_exists "$target2"

  wrap2="$t/wrapper-nowt"
  "$CLI" --no-worktree "$src" "$wrap2" >/dev/null 2>"$t/nowt.err"
  assert_dir "$wrap2/.bare"
  assert_eq "1" "$(count_worktrees "$wrap2")" "no worktree with --no-worktree"
}

test_paths_with_spaces() {
  local t="$TEST_ROOT/spaces" src wrap
  mkdir -p "$t"
  src="$t/remote repo"
  cp -a "$FIXTURE" "$src"
  wrap="$t/my wrapper"
  "$CLI" "$src" "$wrap" >/dev/null
  assert_dir "$wrap/.bare"
  assert_dir "$wrap/trunk"
  assert_file "$wrap/trunk/base.txt"
  assert_executable "$wrap/new-worktree.sh"

  "$wrap/new-worktree.sh" feat/space --new >/dev/null
  assert_dir "$wrap/feat/space"
  assert_eq "$wrap/feat/space" "$(git -C "$wrap/feat/space" rev-parse --show-toplevel)" "space paths nested worktree"

  printf 'x\n' > "$wrap/.shared/plain.txt"
  "$wrap/sync-shared.sh" >/dev/null
  assert_symlink_to "$wrap/trunk/plain.txt" "$wrap/.shared/plain.txt"
  assert_symlink_to "$wrap/feat/space/plain.txt" "$wrap/.shared/plain.txt"
}

test_failure_cleanup() {
  local t="$TEST_ROOT/failure" target empty status
  mkdir -p "$t"

  target="$t/partial"
  status=0
  "$CLI" -w does-not-exist "$FIXTURE" "$target" >/dev/null 2>"$t/missing.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected failure for missing requested branch\n' >&2
    return 1
  fi
  assert_not_exists "$target"
  assert_contains "$(cat "$t/missing.err")" "does-not-exist" "missing branch error"

  target="$t/partial-branch"
  status=0
  "$CLI" --branch nope "$FIXTURE" "$target" >/dev/null 2>"$t/missing-branch.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected failure for missing --branch\n' >&2
    return 1
  fi
  assert_not_exists "$target"

  target="$t/bad-remote"
  status=0
  "$CLI" "$t/not-a-repository" "$target" >/dev/null 2>"$t/bad-remote.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected failure for bad repository\n' >&2
    return 1
  fi
  assert_not_exists "$target"

  empty="$t/empty-fail"
  mkdir -p "$empty"
  status=0
  "$CLI" -b nope "$FIXTURE" "$empty" >/dev/null 2>"$t/empty-fail.err" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected failure in pre-existing empty directory\n' >&2
    return 1
  fi
  assert_dir "$empty"
  assert_eq "" "$(ls -A -- "$empty")" "pre-existing empty dir restored empty"
}

test_cli_basics() {
  local t="$TEST_ROOT/basics" help_out status
  mkdir -p "$t"

  help_out="$("$CLI" --help)"
  assert_contains "$help_out" "Usage: git wt-clone" "help usage"

  status=0
  "$CLI" >/dev/null 2>&1 || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected non-zero exit without repository\n' >&2
    return 1
  fi

  help_out="$(PATH="$(dirname -- "$CLI"):$PATH" git wt-clone --help)"
  assert_contains "$help_out" "Usage: git wt-clone" "git wt-clone subcommand invocation"

  status=0
  "$CLI" --no-worktree -w other "$FIXTURE" "$t/conflict" >/dev/null 2>&1 || status=$?
  if [ "$status" -eq 0 ]; then
    printf '  FAIL: expected --no-worktree with -w to fail\n' >&2
    return 1
  fi
  assert_not_exists "$t/conflict"
}

TESTS_RUN=0
TESTS_FAILED=0

run_test() {
  local name="$1"
  TESTS_RUN=$((TESTS_RUN + 1))
  printf '\n== %s ==\n' "$name"
  if ( set -euo pipefail; "$name" ); then
    printf 'PASS: %s\n' "$name"
  else
    printf 'FAIL: %s\n' "$name" >&2
    TESTS_FAILED=$((TESTS_FAILED + 1))
  fi
}

run_test test_default_run
run_test test_branch_option
run_test test_additional_worktrees
run_test test_all_worktrees
run_test test_no_worktree
run_test test_origin_option
run_test test_slash_branch
run_test test_target_handling
run_test test_directory_derivation
run_test test_helpers
run_test test_empty_remote
run_test test_paths_with_spaces
run_test test_failure_cleanup
run_test test_cli_basics

printf '\n%d test(s), %d failed\n' "$TESTS_RUN" "$TESTS_FAILED"
if [ "$TESTS_FAILED" -ne 0 ]; then
  exit 1
fi
