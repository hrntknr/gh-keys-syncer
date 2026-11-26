#!/bin/bash
set -euo pipefail

REPO_URL="https://github.com/hrntknr/gh-keys-syncer.git"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/share/gh-keys-syncer}"
CRON_SCHEDULE="${CRON_SCHEDULE:-0 * * * *}"
GITHUB_USER="${GITHUB_USER:-}"

command -v git >/dev/null 2>&1 || { echo "git is required"; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "curl is required"; exit 1; }

if [ -d "$INSTALL_DIR/.git" ]; then
  echo "[*] Updating repo in $INSTALL_DIR"
  git -C "$INSTALL_DIR" fetch --depth=1 origin
  git -C "$INSTALL_DIR" reset --hard origin/HEAD
else
  echo "[*] Cloning repo to $INSTALL_DIR"
  mkdir -p "$(dirname "$INSTALL_DIR")"
  git clone --depth=1 "$REPO_URL" "$INSTALL_DIR"
fi

SYNC_SCRIPT="$INSTALL_DIR/syncer.sh"
chmod +x "$SYNC_SCRIPT"

mkdir -p "$HOME/.ssh"
touch "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"

remove_cron() {
  command -v crontab >/dev/null 2>&1 || return 0
  local tmp
  tmp="$(mktemp)"
  crontab -l 2>/dev/null | sed '/gh-keys-syncer/d' > "$tmp" || true
  crontab "$tmp"
  rm -f "$tmp"
}

install_cron() {
  local tmp
  tmp="$(mktemp)"
  crontab -l 2>/dev/null | sed '/gh-keys-syncer/d' > "$tmp" || true
  if [ -n "$GITHUB_USER" ]; then
    echo "${CRON_SCHEDULE} GITHUB_USER=${GITHUB_USER} \"$SYNC_SCRIPT\" # gh-keys-syncer" >> "$tmp"
  else
    echo "${CRON_SCHEDULE} \"$SYNC_SCRIPT\" # gh-keys-syncer" >> "$tmp"
  fi
  crontab "$tmp"
  rm -f "$tmp"
}

install_launchd() {
  local plist="$HOME/Library/LaunchAgents/gh-keys-syncer.plist"
  mkdir -p "$HOME/Library/LaunchAgents"
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    echo '<plist version="1.0">'
    echo '<dict>'
    echo '  <key>Label</key><string>gh-keys-syncer</string>'
    echo '  <key>ProgramArguments</key>'
    echo "  <array><string>$SYNC_SCRIPT</string></array>"
    if [ -n "$GITHUB_USER" ]; then
      echo '  <key>EnvironmentVariables</key>'
      echo "  <dict><key>GITHUB_USER</key><string>$GITHUB_USER</string></dict>"
    fi
    echo '  <key>StartCalendarInterval</key>'
    echo '  <dict><key>Minute</key><integer>0</integer></dict>'
    echo '</dict>'
    echo '</plist>'
  } > "$plist"
  launchctl bootout "gui/$(id -u)/gh-keys-syncer" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist"
}

install_systemd() {
  local unit_dir="$HOME/.config/systemd/user"
  mkdir -p "$unit_dir"
  {
    echo '[Unit]'
    echo 'Description=Sync authorized_keys from GitHub'
    echo ''
    echo '[Service]'
    echo 'Type=oneshot'
    if [ -n "$GITHUB_USER" ]; then
      echo "Environment=GITHUB_USER=$GITHUB_USER"
    fi
    echo "ExecStart=$SYNC_SCRIPT"
  } > "$unit_dir/gh-keys-syncer.service"
  cat > "$unit_dir/gh-keys-syncer.timer" <<'EOF'
[Unit]
Description=Hourly GitHub keys sync

[Timer]
OnCalendar=hourly
Persistent=true

[Install]
WantedBy=timers.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now gh-keys-syncer.timer
}

case "$(uname -s)" in
  Darwin)
    install_launchd
    remove_cron
    ;;
  Linux)
    if [ -n "${XDG_RUNTIME_DIR:-}" ] && command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
      install_systemd
      remove_cron
    else
      install_cron
    fi
    ;;
  *)
    install_cron
    ;;
esac

if [ -n "$GITHUB_USER" ]; then
  echo "[*] Running initial sync for ${GITHUB_USER}..."
  GITHUB_USER="$GITHUB_USER" "$SYNC_SCRIPT"
else
  echo "[*] Running initial sync..."
  "$SYNC_SCRIPT"
fi

echo "[✓] Installed successfully."
