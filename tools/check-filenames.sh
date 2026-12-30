#!/usr/bin/env bash
#
# Fail if a tracked file has a name that Windows cannot store. One such file
# stops the whole repo from being checked out there.
#
# Usage: bash tools/check-filenames.sh

set -u

bad_character='[<>:"\|?*]'
bad_ending='[. ](/|$)'
status=0

while IFS= read -r -d '' path; do
  if [[ $path =~ $bad_character || $path =~ $bad_ending ]]; then
    echo "Name not allowed on Windows: $path"
    status=1
  fi
done < <(git ls-files -z)

exit "$status"
