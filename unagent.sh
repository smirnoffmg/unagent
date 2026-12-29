#!/bin/sh
set -eu

if [ $# -lt 1 ]; then
  echo "usage: $0 PROJECT_DIR [command...]" >&2
  exit 2
fi

repo=$(CDPATH= cd -P -- "$(dirname -- "$0")" && pwd)
workspace=$(CDPATH= cd -P -- "$1" && pwd)
shift

# -ef compares inodes, so letter case on macOS cannot slip past the check.
is_within() {
  dir=$1
  while :; do
    [ "$dir" -ef "$2" ] && return 0
    [ "$dir" = / ] && return 1
    dir=$(dirname -- "$dir")
  done
}

if is_within "$repo" "$workspace" || is_within "$workspace" "$repo"; then
  echo "refusing $workspace: the agent could rewrite its own sandbox in $repo" >&2
  exit 1
fi

WORKSPACE=$workspace exec docker compose -f "$repo/compose.yaml" run --rm agent "$@"
