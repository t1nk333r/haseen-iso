#!/usr/bin/env bash
# vm.sh — the lab VM, inside the lab container (haseen-lab image).
#
#   vm.sh new CONFIG     fresh 40 GB disk, OVMF vars and a HASEENCFG drive
#   vm.sh install        boot the ISO with the HASEENCFG drive (unattended)
#   vm.sh boot           boot the installed disk
#   vm.sh shot OUT.png | type TEXT | key QCODE...   (while it runs)
#
# Everything lives in $WORK (default ~/.cache/haseen-iso-lab/vm); the host's
# disks are never given to the container.
set -Eeuo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${HASEEN_ISO_WORK:-$HOME/.cache/haseen-iso-lab}"
# LAB_VM names a second VM beside the first (its own disk and container).
LAB_VM="${LAB_VM:-vm}"
VM="$WORK/$LAB_VM"
NAME="haseen-lab-$LAB_VM"
mkdir -p "$VM"

in_lab() {
    docker run --rm -i -v "$WORK:/work" -v "$HERE:/lab:ro" haseen-lab bash -Eeuo pipefail -c "$1"
}

qemu_args() {
    cat <<Q
qemu-system-x86_64 -enable-kvm -machine q35 -cpu host -smp 4 -m 8G
 -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd
 -drive if=pflash,format=raw,file=/work/$LAB_VM/vars.fd
 -drive file=/work/$LAB_VM/disk.qcow2,format=qcow2,if=none,id=disk0 -device virtio-blk-pci,drive=disk0,serial=HASEENLAB-$LAB_VM
 -nic user,model=virtio-net-pci
 -vga std -display none
 -qmp unix:/work/$LAB_VM/qmp.sock,server,nowait
Q
}

start() { # SERIAL_LOG EXTRA...
    local log="$1"; shift
    docker rm -f "$NAME" >/dev/null 2>&1 || true
    docker run -d --name "$NAME" --device /dev/kvm -v "$WORK:/work" haseen-lab \
        bash -c "$(qemu_args | tr '\n' ' ') -serial file:/work/$LAB_VM/$log $*" >/dev/null
    echo "started $NAME; serial: $VM/$log"
}

case "${1:-}" in
new)
    rm -f "$VM/haseen-install.conf"
    [[ -z ${2:-} ]] || cp "$2" "$VM/haseen-install.conf"
    in_lab '
        cd /work/'"$LAB_VM"' && rm -f disk.qcow2 cfg.img
        qemu-img create -q -f qcow2 disk.qcow2 40G
        cp /usr/share/edk2/x64/OVMF_VARS.4m.fd vars.fd
        if [ -f haseen-install.conf ]; then
            dd if=/dev/zero of=cfg.img bs=1M count=16 status=none
            mformat -i cfg.img -v HASEENCFG ::
            mcopy -i cfg.img haseen-install.conf ::/haseen-install.conf
        fi
        chown -R '"$(id -u):$(id -g)"' .'
    ;;
install)
    iso="$(ls -t "$WORK"/out/haseen-*.iso | head -1)"
    cp -f "$iso" "$VM/live.iso"
    cfg=""
    [[ -f $VM/cfg.img ]] && cfg="-drive file=/work/$LAB_VM/cfg.img,format=raw,if=virtio"
    start serial-install.log "$cfg -drive file=/work/$LAB_VM/live.iso,media=cdrom,if=none,id=cd -device ide-cd,drive=cd,bootindex=1"
    ;;
boot) start serial-boot.log ;;
shot | type | key) docker exec -i "$NAME" python3 - "/work/$LAB_VM/qmp.sock" "$1" "${@:2}" <"$HERE/qmp.py" ;;
stop) docker rm -f "$NAME" ;;
*) sed -n '2,10p' "$0"; exit 2 ;;
esac
