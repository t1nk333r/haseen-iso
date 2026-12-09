# The lab: CachyOS's own image with archiso to build the live ISO and QEMU
# with OVMF to install it on a throwaway disk. Nothing here touches the host's
# disks; the installer only ever runs inside the VM.
FROM cachyos/cachyos:latest
RUN pacman -Syu --noconfirm --needed archiso mkinitcpio-archiso git squashfs-tools \
        grub qemu-base edk2-ovmf dosfstools mtools socat python && \
    pacman -Scc --noconfirm
