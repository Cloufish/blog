#!/usr/bin/env bash
#
# Fail if a tracked file has a name that Windows cannot store. One such file
# stops the whole repo from being checked out there.
#
# Also fail if a file in _posts is not named like a post, because Jekyll leaves
# it out without a word.
#
# Usage: bash tools/check-filenames.sh

set -u

bad_character='[<>:"\|?*]'
bad_ending='[. ](/|$)'
post_name='/[0-9]{4}-[0-9]{1,2}-[0-9]{1,2}-[^/]+\.(md|markdown|html)$'
status=0

while IFS= read -r -d '' path; do
  if [[ $path =~ $bad_character || $path =~ $bad_ending ]]; then
    echo "Name not allowed on Windows: $path"
    status=1
  fi
  if [[ $path == _posts/* && $path != _posts/.gitkeep && ! $path =~ $post_name ]]; then
    echo "Not published, because the name is not YYYY-MM-DD-title.md: $path"
    status=1
  fi
done < <(git ls-files -z)

exit "$status"
