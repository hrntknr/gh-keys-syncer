#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(dirname "$0")"

if [ -d "$SCRIPT_DIR/.git" ]; then
  git -C "$SCRIPT_DIR" fetch --depth=1 origin
  git -C "$SCRIPT_DIR" reset --hard origin/HEAD
fi

AK="$HOME/.ssh/authorized_keys"
GH_USER="${GITHUB_USER:-$(whoami)}"

mkdir -p "$HOME/.ssh"
touch "$AK"
chmod 600 "$AK"

KEYS="$(curl -fsSL "https://github.com/${GH_USER}.keys")"

if grep -q '^# begin gh-keys-syncer' "$AK"; then
  KEYS_FILE="$(mktemp)"
  printf '%s\n' "$KEYS" > "$KEYS_FILE"
  awk -v keyfile="$KEYS_FILE" '
    BEGIN { inside = 0 }
    /^# begin gh-keys-syncer/ {
      print
      while ((getline line < keyfile) > 0) print line
      inside = 1
      next
    }
    inside && /^# end gh-keys-syncer/ {
      inside = 0
      print
      next
    }
    !inside { print }
  ' "$AK" > "$AK.tmp" && mv "$AK.tmp" "$AK"
  rm -f "$KEYS_FILE"
else
  {
    cat "$AK"
    echo "# begin gh-keys-syncer"
    echo "$KEYS"
    echo "# end gh-keys-syncer"
  } > "$AK.tmp" && mv "$AK.tmp" "$AK"
fi
