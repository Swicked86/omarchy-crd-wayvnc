#!/bin/bash
# Checks each link of the chain: wayvnc, loopback binding, CRD service, X session processes.
ok=0
check() { if eval "$2" >/dev/null 2>&1; then echo "ok    $1"; else echo "FAIL  $1"; ok=1; fi; }
check "wayvnc service active"                  "systemctl --user is-active --quiet wayvnc"
check "port 5900 bound to 127.0.0.1 only"      "ss -ltn | grep -q '127.0.0.1:5900' && ! ss -ltn | grep -qE '(0.0.0.0|\\*|\\[::\\]):5900'"
check "CRD service active"                     "systemctl is-active --quiet chrome-remote-desktop@$(id -un)"
check "openbox running in CRD session"         "pgrep -x openbox"
check "vncviewer running in CRD session"       "pgrep -x vncviewer"
exit $ok
