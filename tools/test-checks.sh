#!/usr/bin/env bash
#
# Tests for check-hostnames.sh, check-filenames.sh and hooks/pre-commit.
#
# Usage: bash tools/test-checks.sh

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Test hostnames are built from D so that this file passes the check itself.
D="cloufish.xyz"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

OUT="$TMP/output"
passed=0
failed=0

report() { # ok|FAIL description
  if [[ $1 == ok ]]; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
  echo "$1 - $2"
}

expect() { # exit_code description command...
  local want="$1" name="$2" got
  shift 2
  "$@" >"$OUT" 2>&1
  got=$?
  if [[ $got -eq $want ]]; then
    report ok "$name"
  else
    report FAIL "$name (exit $got, expected $want)"
    sed 's/^/    /' "$OUT"
  fi
}

refute_output() { # text description, checks the output of the last command
  if [[ -s $OUT ]] && ! grep -qiF -- "$1" "$OUT"; then
    report ok "$2"
  else
    report FAIL "$2"
  fi
}

new_repo() {
  repo="$(mktemp -d "$TMP/repo.XXXXXX")"
  git -C "$repo" init -q
  git -C "$repo" config user.name test
  git -C "$repo" config user.email test@example.com
  git -C "$repo" config core.autocrlf false
  git -C "$repo" config core.hooksPath "$ROOT/tools/hooks"
}

check_host() { # text
  local dir
  dir="$(mktemp -d "$TMP/site.XXXXXX")"
  printf '%s\n' "$1" >"$dir/page.html"
  bash "$ROOT/tools/check-hostnames.sh" "$dir"
}

check_name() { # path, added straight to the index because Windows cannot store some names
  new_repo
  local blob
  blob="$(echo x | git -C "$repo" hash-object -w --stdin)"
  git -C "$repo" -c core.protectNTFS=false update-index --add --cacheinfo "100644,$blob,$1"
  (cd "$repo" && bash "$ROOT/tools/check-filenames.sh")
}

commit_with_hook() { # staged text, [text in the working copy afterwards]
  new_repo
  printf '%s\n' "$1" >"$repo/post.md"
  git -C "$repo" add post.md
  [[ $# -gt 1 ]] && printf '%s\n' "$2" >"$repo/post.md"
  git -C "$repo" commit -q -m test
}

expect 0 "root, www and blog allowed" check_host "https://$D, https://www.$D and https://blog.$D"
expect 1 "subdomain found" check_host "see https://private-app.$D/x"
refute_output "private-app" "found hostname is not printed"
expect 1 "nested and upper case found" check_host "A.B.${D^^}"
expect 1 "subdomain next to www found" check_host "www.$D private-app.$D"
expect 1 "name below blog found" check_host "private-app.blog.$D"
expect 0 "similar domain ignored" check_host "my$D"
expect 0 "wildcard text allowed" check_host "*.$D"
expect 2 "hostname check needs a path" bash "$ROOT/tools/check-hostnames.sh"
expect 2 "missing path is an error" bash "$ROOT/tools/check-hostnames.sh" "$TMP/does-not-exist"

expect 1 "question mark in name" check_name 'a?.md'
expect 1 "colon in folder name" check_name 'notes: one/c.md'
expect 1 "folder ending in a dot" check_name 'a./c.md'
expect 1 "name ending in a space" check_name 'c.md '
expect 0 "accented name allowed" check_name 'über-été.md'

expect 1 "hook blocks a staged hostname" commit_with_hook "https://private-app.$D"
refute_output "private-app" "hook does not print the hostname"
expect 1 "hook checks the staged version" commit_with_hook "https://private-app.$D" "clean"
expect 0 "hook allows a clean commit" commit_with_hook "https://blog.$D"

echo "$passed passed, $failed failed"
[[ $failed -eq 0 ]]
