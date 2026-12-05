#!/bin/bash
# Installs the wayvnc -> Chrome Remote Desktop bridge on Omarchy (Hyprland).
# Run from a terminal inside your Hyprland session as your normal user.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
user="$(id -un)"
uid="$(id -u)"

if [ -z "${WAYLAND_DISPLAY:-}" ] || ! command -v hyprctl >/dev/null; then
  echo "Run this inside a Hyprland session (WAYLAND_DISPLAY and hyprctl required)." >&2
  exit 1
fi

# Monitor to share: first argument, otherwise the focused monitor.
output="${1:-$(hyprctl monitors -j | python3 -c 'import json,sys; m=json.load(sys.stdin); print(next((x["name"] for x in m if x.get("focused")), m[0]["name"]))')}"
echo "Sharing output: $output  (Wayland display: $WAYLAND_DISPLAY)"

if [ ! -x /opt/google/chrome-remote-desktop/chrome-remote-desktop ]; then
  echo "chrome-remote-desktop is missing. Install it from the AUR first (see README step 1)." >&2
  exit 1
fi

sudo pacman -S --needed --noconfirm wayvnc tigervnc openbox

mkdir -p ~/.config/systemd/user
sed -e "s|@WAYLAND_DISPLAY@|$WAYLAND_DISPLAY|" -e "s|@OUTPUT@|$output|" \
  "$here/files/wayvnc.service.in" > ~/.config/systemd/user/wayvnc.service

if [ -e ~/.chrome-remote-desktop-session ]; then
  cp ~/.chrome-remote-desktop-session ~/.chrome-remote-desktop-session.bak
  echo "Existing session file saved to ~/.chrome-remote-desktop-session.bak"
fi
install -m 755 "$here/files/chrome-remote-desktop-session" ~/.chrome-remote-desktop-session

dropin=/etc/systemd/system/chrome-remote-desktop@.service.d/override.conf
sed -e "s|@UID@|$uid|" "$here/files/crd-override.conf.in" | sudo install -D -m 644 /dev/stdin "$dropin"

# WirePlumber 0.5 ships no "chrome-remote-desktop" profile, which CRD launches with --profile.
mkdir -p ~/.config/wireplumber/wireplumber.conf.d
install -m 644 "$here/files/60-chrome-remote-desktop.conf" ~/.config/wireplumber/wireplumber.conf.d/

# Start both portals after PipeWire so xdg-desktop-portal-hyprland can connect to it.
for u in xdg-desktop-portal-hyprland xdg-desktop-portal; do
  install -D -m 644 "$here/files/portal-wait-for-pipewire.conf" ~/.config/systemd/user/$u.service.d/wait-for-pipewire.conf
done

# Optional: verbose portal log, shows which app requests a screen share (journalctl --user -u xdg-desktop-portal).
if [ "${PORTAL_DEBUG:-0}" = 1 ]; then
  install -D -m 644 "$here/files/portal-verbose.conf" ~/.config/systemd/user/xdg-desktop-portal.service.d/debug-log.conf
fi

systemctl --user daemon-reload
systemctl --user enable --now wayvnc.service
sudo systemctl daemon-reload
sudo systemctl enable chrome-remote-desktop@"$user".service
sudo systemctl restart chrome-remote-desktop@"$user".service

echo
echo "Done. Verify with scripts/verify.sh, then connect from remotedesktop.google.com/access."
