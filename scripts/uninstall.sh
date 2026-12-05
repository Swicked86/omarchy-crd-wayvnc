#!/bin/bash
# Removes the bridge. Installed packages are left in place.
systemctl --user disable --now wayvnc.service 2>/dev/null
rm -f ~/.config/wireplumber/wireplumber.conf.d/60-chrome-remote-desktop.conf ~/.config/systemd/user/xdg-desktop-portal*.service.d/wait-for-pipewire.conf ~/.config/systemd/user/xdg-desktop-portal.service.d/debug-log.conf
rm -f ~/.config/systemd/user/wayvnc.service ~/.chrome-remote-desktop-session
[ -e ~/.chrome-remote-desktop-session.bak ] && mv ~/.chrome-remote-desktop-session.bak ~/.chrome-remote-desktop-session
systemctl --user daemon-reload
sudo systemctl restart chrome-remote-desktop@"$(id -un)".service
echo "Removed. To stop CRD entirely: sudo systemctl disable --now chrome-remote-desktop@$(id -un).service"
