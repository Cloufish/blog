#!/usr/bin/env bash
#
# Fail if any file mentions a subdomain of cloufish.xyz other than www and blog.
# Prints where it is, never the name itself, because build logs are public.
#
# Usage: bash tools/check-hostnames.sh PATH...

set -u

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

matches="$(grep -rnoHIiE '([a-z0-9_-]+\.)+cloufish\.xyz' --exclude-dir=.git -- "$@")"
if [[ $? -gt 1 ]]; then
  echo "Could not search every file" >&2
  exit 2
fi

found="$(grep -viE ':(www|blog)\.cloufish\.xyz$' <<<"$matches" | sed 's/:[^:]*$//' | sort -u)"

if [[ -n $found ]]; then
  echo "Private hostname found in:"
  echo "$found"
  exit 1
fi
