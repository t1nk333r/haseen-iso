#!/usr/bin/env bash
# Started from ~/.zlogin on tty1 of the live system. A drive labelled
# HASEENCFG holding haseen-install.conf makes the install unattended (the
# lab, OEM-style installs); otherwise the installer asks.
set -uo pipefail
INSTALLER=/opt/haseen/bin/haseen-installer
# The tree ships as a tarball: mkarchiso drops file modes (build.sh).
[[ -d /opt/haseen ]] || tar -C /opt -xf /opt/haseen.tar
cfgdev="$(blkid -L HASEENCFG 2>/dev/null || true)"
if [[ -n $cfgdev ]]; then
    mkdir -p /run/haseencfg
    mount -o ro "$cfgdev" /run/haseencfg
    if [[ -r /run/haseencfg/haseen-install.conf ]]; then
        # Mirror the run on the serial console when there is one.
        if [[ -w /dev/ttyS0 ]]; then exec > >(tee /dev/ttyS0) 2>&1; fi
        echo "haseen: unattended install from $cfgdev"
        "$INSTALLER" --config /run/haseencfg/haseen-install.conf --yes
        echo "haseen-installer exit=$?"
        exit
    fi
fi
clear
"$INSTALLER" || echo "The installer stopped. Run $INSTALLER to start again."
