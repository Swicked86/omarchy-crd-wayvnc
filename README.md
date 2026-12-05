# omarchy-crd-wayvnc

Use Chrome Remote Desktop (CRD) to view and control the live Hyprland desktop on Omarchy.

## Quick start with an AI agent

Paste this prompt into any coding agent that has shell access on your Omarchy machine (Claude Code, Codex, Grok, or whichever agent is set as your Omarchy default). The prompt is self-contained.

```text
Set up Chrome Remote Desktop (CRD) so it shows my live Hyprland desktop on this Omarchy machine. Use the repo https://github.com/Swicked86/omarchy-crd-wayvnc and follow its README.md ("Install" section) exactly. Work on your own and report at the end.

Steps:
1. Run `git clone https://github.com/Swicked86/omarchy-crd-wayvnc ~/omarchy-crd-wayvnc` (use `git -C ~/omarchy-crd-wayvnc pull` if it exists). Read README.md and scripts/install.sh before running anything.
2. Confirm the machine is Omarchy on Hyprland: `echo $WAYLAND_DISPLAY` is set and `hyprctl monitors` works. Run from a terminal inside the Hyprland session. If either check fails, stop and tell me.
3. Check that CRD is installed: `test -x /opt/google/chrome-remote-desktop/chrome-remote-desktop`. If missing, install the AUR package `chrome-remote-desktop` with the AUR helper present on the system (`yay` or `paru`). Registering this machine as a CRD host needs my Google sign-in and a PIN of my choice, which only I can do. If `~/.config/chrome-remote-desktop/host#*.json` does not exist, stop after the install and give me the exact steps from README.md ("Install", step 1). Continue once I confirm registration is done.
4. Run `scripts/install.sh` from the repo. If I have more than one monitor, ask which monitor to share and pass its name (from `hyprctl monitors`) as the first argument. The script uses sudo for pacman, one systemd drop-in under /etc/systemd/system, and restarting chrome-remote-desktop@$USER. Run the sudo commands together so I am prompted once. Restarting CRD ends any active remote session, so tell me before that step.
5. Run `scripts/verify.sh`. Every line must print `ok`. If a line prints FAIL, diagnose with the README "Troubleshooting" table and `journalctl --user -u wayvnc` and `journalctl -b -u chrome-remote-desktop@$USER`, fix the cause, and run verify again.
6. Tell me to connect from https://remotedesktop.google.com/access on another device and confirm I see my live desktop. If I report a black screen or a crash, continue troubleshooting from the README.
7. Append a short entry (date, packages installed, files created, revert steps) to my system changelog if one exists (`~/Documents/system-changes.md`).

Rules: modify only the files that README.md lists. Keep wayvnc bound to 127.0.0.1. Show me the final `scripts/verify.sh` output and list every file you created or changed.
```

CRD's Linux host only runs its own X11 session. It has no Wayland host, and Hyprland provides no RemoteDesktop portal backend. On a Hyprland-only install, connecting to CRD tries to start an X session that does not exist, and the connection crashes. This repo fills that gap with a loopback-only bridge:

```
remote device
   |  Chrome Remote Desktop (Google account auth, encrypted)
   v
CRD host, X session on its own Xorg display
   |  openbox + fullscreen vncviewer
   v
127.0.0.1:5900   (wayvnc, listens on loopback only)
   v
your live Hyprland screen
```

CRD handles authentication and transport. wayvnc listens only on `127.0.0.1`, so port 5900 has no network exposure.

## Tested on

| Component | Version |
|---|---|
| Omarchy | 4.6.0 |
| Hyprland | 0.57.2 |
| chrome-remote-desktop (AUR) | 159.0.8154.7-1 |
| pipewire / wireplumber | 1.6.12 / 0.5.19 |
| Display | one 3840x2160 monitor |

The CRD package was the locally built AUR package (`pacman -Qm` lists it as a foreign package). Installs from Google's own `.deb`, other packagers, or other versions follow the same steps, and the steps were not run against them. Multi-monitor setups are untested.

## Install

### 1. Install and register Chrome Remote Desktop

Install the AUR package (any AUR helper works):

```
yay -S chrome-remote-desktop
```

Register the machine as a CRD host: open https://remotedesktop.google.com/headless, sign in, follow the "Set up another computer" flow, and run the `start-host` command it gives you in a terminal. Choose a PIN when asked. These registration steps come from Google's flow. The author did this step before writing this repo, so the exact prompts may differ.

### 2. Run the installer

From a terminal inside your Hyprland session:

```
git clone https://github.com/Swicked86/omarchy-crd-wayvnc
cd omarchy-crd-wayvnc
scripts/install.sh            # shares the focused monitor
scripts/install.sh DP-1       # or name a monitor (see: hyprctl monitors)
```

The installer:

1. Installs `wayvnc`, `tigervnc` (provides `vncviewer`), and `openbox` with pacman.
2. Writes `~/.config/systemd/user/wayvnc.service` and enables it (see "Fixes included" for the WirePlumber profile and portal ordering files it also installs). The service shares your chosen monitor on `127.0.0.1:5900`.
3. Writes `~/.chrome-remote-desktop-session`, which starts openbox and a fullscreen `vncviewer` inside CRD's X session. An existing file is saved as `~/.chrome-remote-desktop-session.bak`.
4. Writes the systemd drop-in `/etc/systemd/system/chrome-remote-desktop@.service.d/override.conf`. It sets `XDG_RUNTIME_DIR` and starts CRD under `dbus-run-session`.
5. Enables and restarts `chrome-remote-desktop@<your user>.service`.

### 3. Verify

```
scripts/verify.sh
```

Every line should print `ok`. Then connect from https://remotedesktop.google.com/access on another device and enter your PIN. You see your live Hyprland screen.

## Manual install

The installer renders these files from `files/`. To do it by hand:

```
sudo pacman -S wayvnc tigervnc openbox
```

`~/.config/systemd/user/wayvnc.service` (replace `wayland-1` with the output of `echo $WAYLAND_DISPLAY` and `HDMI-A-1` with a name from `hyprctl monitors`):

```
[Unit]
Description=wayvnc (loopback only, feeds Chrome Remote Desktop)
PartOf=graphical-session.target
After=graphical-session.target

[Service]
Environment=WAYLAND_DISPLAY=wayland-1
ExecStart=/usr/bin/wayvnc --output=HDMI-A-1 127.0.0.1 5900
Restart=on-failure
RestartSec=3

[Install]
WantedBy=graphical-session.target
```

`~/.chrome-remote-desktop-session` (make it executable with `chmod +x`):

```
#!/bin/bash
openbox &
sleep 1
while true; do
  vncviewer -SecurityTypes None -FullScreen -Maximize 127.0.0.1::5900
  sleep 2
done
```

`/etc/systemd/system/chrome-remote-desktop@.service.d/override.conf` (replace `1000` with the output of `id -u`):

```
[Service]
Environment=XDG_RUNTIME_DIR=/run/user/1000
ExecStart=
ExecStart=/usr/bin/dbus-run-session -- /opt/google/chrome-remote-desktop/chrome-remote-desktop --start --new-session
```

Also copy `files/60-chrome-remote-desktop.conf` to `~/.config/wireplumber/wireplumber.conf.d/`, and `files/portal-wait-for-pipewire.conf` to `~/.config/systemd/user/xdg-desktop-portal-hyprland.service.d/wait-for-pipewire.conf` and `~/.config/systemd/user/xdg-desktop-portal.service.d/wait-for-pipewire.conf`. Then:

```
systemctl --user daemon-reload
systemctl --user enable --now wayvnc
sudo systemctl daemon-reload
sudo systemctl enable --now chrome-remote-desktop@$USER
```

The wayvnc unit sets `WAYLAND_DISPLAY` itself because the systemd user manager on Omarchy has no `WAYLAND_DISPLAY` in its environment. Without that line, wayvnc exits with "WAYLAND_DISPLAY is not set in the environment".

## Security notes

- CRD authenticates with your Google account and PIN and encrypts the connection. wayvnc has no password and listens on loopback only. Any process running on the machine can connect to port 5900. This fits a single-user machine. On a shared machine, add a wayvnc password (see `man wayvnc`, authentication options) and pass it to `vncviewer`.
- `verify.sh` fails if port 5900 binds to any address other than `127.0.0.1`.
- The remote device controls your real session. If `hyprlock` is active, the remote device sees the lock screen.

## Troubleshooting

| Symptom | Check |
|---|---|
| Connecting shows a crash or "start X" error | `~/.chrome-remote-desktop-session` exists and is executable. Check `journalctl -b -u chrome-remote-desktop@$USER`. |
| Black screen | `systemctl --user status wayvnc` and `journalctl --user -u wayvnc`. Confirm the `--output` name matches `hyprctl monitors`. |
| wayvnc exits with "WAYLAND_DISPLAY is not set" | The `Environment=WAYLAND_DISPLAY=...` line is missing from the unit. |
| Wrong monitor shown | Edit `--output=` in `~/.config/systemd/user/wayvnc.service`, then `systemctl --user restart wayvnc`. |
| Laggy | The video is encoded twice (wayvnc, then CRD). Lower the monitor resolution or share a smaller output. |

## Fixes included

| Problem | Fix |
|---|---|
| CRD logs `failed to load components: profile 'chrome-remote-desktop' not found` every 5 seconds, then gives up on PipeWire (`Too many launch failures`) | `files/60-chrome-remote-desktop.conf` defines the missing WirePlumber profile as `inherits = [ main ]`. Installed to `~/.config/wireplumber/wireplumber.conf.d/`. After the fix the loop no longer appears in the journal. |
| `xdg-desktop-portal-hyprland` starts before PipeWire (`pw didn't allow for a context connection`) and later segfaults in `pw_stream_new` | `files/portal-wait-for-pipewire.conf` orders both portals after `pipewire.socket` and `wireplumber.service`. After a restart the portal logs `[pipewire] connected`. |
| wayvnc exits with "WAYLAND_DISPLAY is not set" | The unit sets `Environment=WAYLAND_DISPLAY` itself. |

## Multiple monitors

wayvnc shares one output at a time. Switch the shared output on the fly:

```
wayvncctl output-list
wayvncctl output-set DP-2
wayvncctl output-cycle
```

## Known issues

- **Screen-share picker at login.** `hyprland-preview-share-picker` (tabs Windows, Outputs, Region) appeared once at login on the test machine, and the requester was not identified. The portal started before PipeWire at that boot, which the ordering fix above addresses. To identify a requester on your machine, install with `PORTAL_DEBUG=1 scripts/install.sh`, log in again, and read `journalctl --user -u xdg-desktop-portal -b`. Verbose lines show the app that asked.
- **Manual portal restarts.** On Omarchy the systemd user manager can lack `WAYLAND_DISPLAY`, and `xdg-desktop-portal-hyprland` has `ConditionEnvironment=WAYLAND_DISPLAY`. Before restarting the portals by hand, run `systemctl --user import-environment WAYLAND_DISPLAY`.
- **Double encoding.** The video is encoded twice (wayvnc, then CRD), which adds latency.

## Uninstall

```
scripts/uninstall.sh
```

This disables the wayvnc service, removes the generated files, and restores a backed-up session file. Installed packages remain. To stop CRD itself: `sudo systemctl disable --now chrome-remote-desktop@$USER.service`.

## Alternatives

Omarchy community projects use RDP instead of CRD:

- https://github.com/omacom/omarchy/discussions/3350 (xrdp plus WayVNC)
- https://github.com/mikeydoo/omarchy-rdp (headless second session)
- https://github.com/opteon-sdc/omarchy-rdp (RDP server capturing the live desktop)

## License

MIT
