#!/usr/bin/env bash
set -euo pipefail

APP="ad-password-expiry-agent"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN_DIR="$HOME/.local/bin"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/$APP"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/$APP"
SYSTEMD_USER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

mkdir -p "$BIN_DIR" "$CONFIG_DIR" "$STATE_DIR" "$SYSTEMD_USER_DIR"

install -m 0755 "$ROOT_DIR/src/ad-password-expiry-agent.sh" "$BIN_DIR/$APP"
install -m 0644 "$ROOT_DIR/systemd/ad-password-expiry-agent.service" "$SYSTEMD_USER_DIR/ad-password-expiry-agent.service"
install -m 0644 "$ROOT_DIR/systemd/ad-password-expiry-agent.timer" "$SYSTEMD_USER_DIR/ad-password-expiry-agent.timer"

if [[ ! -f "$CONFIG_DIR/agent.conf" ]]; then
cat > "$CONFIG_DIR/agent.conf" <<'CFG'
# Days before expiry when notification starts
NOTIFY_DAYS=14

# auto|en|ru
LANG_PREF=auto

# Freedesktop icon names
ICON_WARNING=dialog-warning
ICON_INFO=dialog-information
CFG
fi

systemctl --user daemon-reload
systemctl --user enable --now ad-password-expiry-agent.timer

echo "Installed $APP."
echo "Binary: $BIN_DIR/$APP"
echo "Config: $CONFIG_DIR/agent.conf"
echo "Timer: ad-password-expiry-agent.timer"
