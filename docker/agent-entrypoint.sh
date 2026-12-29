#!/bin/sh
set -eu

if [ -z "${UNAGENT_WORKSPACE:-}" ]; then
  echo "WORKSPACE is not set. Start the agent with: ./unagent.sh /path/to/project" >&2
  exit 1
fi

mkdir -p "$HOME/.claude" "$HOME/.config/opencode"

if [ ! -e "$HOME/.claude/settings.json" ]; then
  cp /etc/unagent/claude-settings.json "$HOME/.claude/settings.json"
fi

if [ ! -e "$HOME/.config/opencode/opencode.json" ]; then
  cp /etc/unagent/opencode.json "$HOME/.config/opencode/opencode.json"
fi

exec "$@"
