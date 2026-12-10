#!/usr/bin/env bash
# build.sh — build the haseen live ISO in the lab container (lab/Dockerfile).
#
# The ISO is archiso's releng profile with CachyOS's repositories, the tools
# the installer needs, and a haseen checkout in /opt/haseen; on tty1 it starts
# `haseen installer` (plan 260 in the haseen repository).
#
# Usage: ./build.sh [--local DIR] [--no-nvidia] [--live-params "WORDS"] [HASEEN_CHECKOUT]
#        (checkout default: ../cachyos-quickshellarchy)
# Output: out/haseen-*.iso
#
# --local DIR puts one machine's preset on the image as /opt/haseen-local:
# installer.conf (answers the installer starts from: `haseen installer
# --defaults`) and pkgs/ (package files such as a patched kernel, installed
# and held: plan 262). Such an image is for that machine only; DIR is never
# part of this repository.
#
# --no-nvidia leaves linux-firmware's NVIDIA part off the live system: the
# image takes linux-firmware's other parts instead of the meta package (as
# `haseen installer` does for a machine without an NVIDIA GPU, plan 263). Only
# for a machine with no NVIDIA GPU, which nouveau would need it for.
#
# --live-params adds kernel parameters to the live system's boot entries, such
# as `nomodeset` for a GPU whose driver hangs the stock kernel (luna's RX 7900,
# 2026-12-11): the installer is text only, so the firmware's framebuffer is
# enough, and the boot menu may never show to edit the line by hand. The
# installed system's parameters come from the preset (kernel_params), not here.
set -Eeuo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
LOCAL=''
NO_NVIDIA=''
LIVE_PARAMS=''
while [[ ${1:-} == --* ]]; do
    case "$1" in
    --local)
        LOCAL="$(cd "${2:?--local needs a directory}" && pwd)"
        shift 2
        ;;
    --no-nvidia)
        NO_NVIDIA=1
        shift
        ;;
    --live-params)
        LIVE_PARAMS="${2:?--live-params needs words}"
        [[ $LIVE_PARAMS =~ ^[A-Za-z0-9_.,:/=+-]+( [A-Za-z0-9_.,:/=+-]+)*$ ]] ||
            { echo "build.sh: --live-params takes plain words" >&2; exit 2; }
        shift 2
        ;;
    *)
        echo "build.sh: unknown option $1" >&2
        exit 2
        ;;
    esac
done
SRC="$(cd "${1:-$HERE/../cachyos-quickshellarchy}" && pwd)"
WORK="${HASEEN_ISO_WORK:-$HOME/.cache/haseen-iso-lab}"
mkdir -p "$WORK/out"
rm -rf "$WORK/haseen-src"
# A clean clone of the checkout's HEAD: what is committed is what ships.
git clone -q --no-local "$SRC" "$WORK/haseen-src"
git -C "$WORK/haseen-src" remote set-url origin https://github.com/t1nk333r/haseen.git

local_mount=()
[[ -z $LOCAL ]] || local_mount=(-v "$LOCAL:/local:ro")

docker run --rm --privileged -e NO_NVIDIA="$NO_NVIDIA" -e LIVE_PARAMS="$LIVE_PARAMS" \
    -v "$HERE:/iso:ro" -v "$WORK:/work" "${local_mount[@]}" \
    haseen-lab bash -Eeuo pipefail -c '
        rm -rf /work/profile /work/build
        cp -a /usr/share/archiso/configs/releng /work/profile
        P=/work/profile
        cp -a /iso/profile/. "$P/"
        # CachyOS repositories, for building and on the live system.
        cp /etc/pacman.conf "$P/pacman.conf"
        install -Dm644 /etc/pacman.conf "$P/airootfs/etc/pacman.conf"
        cat /iso/packages.extra >>"$P/packages.x86_64"
        if [ -n "$NO_NVIDIA" ]; then
            sed -i "/^linux-firmware\$/d" "$P/packages.x86_64"
            printf "linux-firmware-%s\n" amd amdgpu atheros broadcom cirrus intel \
                mediatek other radeon realtek ti >>"$P/packages.x86_64"
            echo "no NVIDIA firmware: $(grep -c "^linux-firmware-" "$P/packages.x86_64") firmware packages"
        fi
        sed -i -e "s/^iso_name=.*/iso_name=\"haseen\"/" \
            -e "s/^iso_label=.*/iso_label=\"HASEEN_\$(date +%Y%m)\"/" \
            -e "s|^iso_publisher=.*|iso_publisher=\"haseen <https://github.com/t1nk333r/haseen>\"|" \
            -e "s/^iso_application=.*/iso_application=\"haseen installer (CachyOS)\"/" \
            -e "s/^airootfs_image_tool_options=.*/airootfs_image_tool_options=(-comp zstd -Xcompression-level 15 -b 1M)/" \
            "$P/profiledef.sh"
        sed -i "/^file_permissions=(/a\  [\"/root/haseen-start.sh\"]=\"0:0:755\"" "$P/profiledef.sh"
        # A serial console too: the lab watches the live system on ttyS0.
        # The last console= is /dev/console, where boot errors and an
        # emergency shell go, so the screen (tty0) comes last: with ttyS0
        # last, a stuck boot on real hardware showed nothing (luna, 2026-12-11).
        sed -i "s/Arch Linux install medium/haseen live (CachyOS)/" "$P"/efiboot/loader/entries/*.conf "$P"/syslinux/*.cfg "$P"/grub/*.cfg
        sed -i "s/%KERNEL_PARAMS%/%KERNEL_PARAMS% console=ttyS0,115200 console=tty0${LIVE_PARAMS:+ $LIVE_PARAMS}/" \
            "$P"/efiboot/loader/entries/0[12]*.conf
        if [ -n "$LIVE_PARAMS" ]; then
            # The same words for BIOS (syslinux) and GRUB boots.
            sed -i "s/%KERNEL_PARAMS%/%KERNEL_PARAMS% $LIVE_PARAMS/" "$P"/syslinux/*.cfg "$P"/grub/*.cfg
        fi
        # mkarchiso copies airootfs without file modes (--no-preserve=mode),
        # which would leave every haseen command unexecutable: ship the tree
        # as a tarball and unpack it at boot (haseen-start.sh).
        mkdir -p "$P/airootfs/opt"
        tar -C /work -cf "$P/airootfs/opt/haseen.tar" --transform "s|^haseen-src|haseen|" haseen-src
        if [ -d /local ]; then
            cp -rL /local "$P/airootfs/opt/haseen-local"
            echo "local preset: $(ls -R /local | tr "\n" " ")"
        fi
        mkarchiso -v -w /work/build -o /work/out "$P"
        rm -rf /work/build
        chown -R '"$(id -u):$(id -g)"' /work/out /work/profile
    '
ls -l "$WORK/out"
