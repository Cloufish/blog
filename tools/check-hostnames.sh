#!/usr/bin/env bash
#
# Fail if a file, or the name of a file, contains a subdomain of cloufish.xyz
# other than www and blog. Prints where it is, never the name itself, because
# build logs are public.
#
# Usage: bash tools/check-hostnames.sh PATH...

set -u

# Links to share a post contain its address in encoded form (https%3A%2F%2Fblog...),
# so one encoded character may come before the name.
encoded='(%[0-9a-f]{2})?'
hostname="$encoded([a-z0-9_-]+\.)+cloufish\.xyz"
public=":$encoded(www|blog)\.cloufish\.xyz$"

if [[ $# -eq 0 ]]; then
  echo "Usage: $0 PATH..." >&2
  exit 2
fi

for path in "$@"; do
  if [[ ! -e $path ]]; then
    echo "No such path: $path" >&2
    exit 2
  fi
done

fail() {
  echo "Could not search every file" >&2
  exit 2
}

# Both lists have lines of the form LOCATION:HOSTNAME
in_text="$(grep -rnoHIiE "$hostname" --exclude-dir=.git -- "$@")"
[[ $? -gt 1 ]] && fail

paths="$(find "$@" -mindepth 1 -name .git -prune -o -printf '%P\n')" || fail
in_names="$(grep -iE "$hostname" <<<"$paths" | while IFS= read -r path; do
  grep -oiE "$hostname" <<<"$path" | while IFS= read -r name; do
    printf '%s (file name):%s\n' "$path" "$name"
  done
done)"

found="$(printf '%s\n' "$in_text" "$in_names" |
  grep -v '^$' |
  grep -viE "$public" |
  sed -E -e 's/:[^:]*$//' -e "s/$hostname/[hidden]/gI" |
  sort -u)"

if [[ -n $found ]]; then
  echo "Private hostname found in:"
  echo "$found"
  exit 1
fi
