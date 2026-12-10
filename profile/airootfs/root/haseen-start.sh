#!/usr/bin/env bash
# Started from ~/.zlogin on tty1 of the live system. A drive labelled
# HASEENCFG holding haseen-install.conf makes the install unattended (the
# lab, OEM-style installs); otherwise the installer asks.
set -uo pipefail
INSTALLER=/opt/haseen/bin/haseen-installer
# The tree ships as a tarball: mkarchiso drops file modes (build.sh).
[[ -d /opt/haseen ]] || tar -C /opt -xf /opt/haseen.tar
# archiso's pacman-init.service fills the keyring at boot; tty1 can log in
# before it is done, and pacstrap then fails on unknown keys (lab, plan 262).
# Starting a oneshot unit waits for the start already under way.
systemctl start pacman-init.service 2>/dev/null || true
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
# An image built for one machine (build.sh --local) carries its preset.
preset=()
[[ -r /opt/haseen-local/installer.conf ]] && preset=(--defaults /opt/haseen-local/installer.conf)
"$INSTALLER" "${preset[@]}" || echo "The installer stopped. Run $INSTALLER ${preset[*]} to start again."
