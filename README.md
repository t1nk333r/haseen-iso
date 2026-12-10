# haseen-iso

The haseen live ISO: CachyOS's repositories on archiso's `releng` profile,
with `haseen installer` on the first console. The installer itself lives in
the haseen repository (`bin/haseen-installer`, plan 260); this repository
only builds the image and runs the lab.

GPL-3.0 (`LICENSE`): `build.sh` copies archiso's releng profile, which is
GPL-3.0, which is also why this is not part of haseen (MIT). The image calls
itself "haseen live (CachyOS)"; it is not an official CachyOS image. Images
are never released: each one is built for the owner's own use, fresh from
haseen's `main`, when a machine is reformatted.

## Build

Needs Docker and nothing else on the host.

```sh
docker build -t haseen-lab lab/          # once: CachyOS + archiso + QEMU + OVMF
./build.sh [path/to/haseen/checkout]     # default ../cachyos-quickshellarchy
```

`./build.sh --local DIR [checkout]` builds an image for one machine: `DIR`
holds an `installer.conf` preset (the installer's answers, plus
`localpkgs`, `kernel_params` and `protect`; plan 262) and a `pkgs/` directory
of package files, such as a patched kernel. It ships as `/opt/haseen-local`,
and the installer starts from that preset. Keep `DIR` outside this
repository: it names a machine and its disks.

`--no-nvidia` leaves linux-firmware's NVIDIA part off the live system, for a
machine with no NVIDIA GPU. The installed system already skips it on such a
machine (plan 263).

`--live-params "WORDS"` adds kernel parameters to the live system's boot
entries, for example `nomodeset` when the stock kernel's GPU driver hangs the
machine; the installer is text only and needs no GPU driver.

The ISO lands in `~/.cache/haseen-iso-lab/out/`. It ships a clean clone of
the checkout's `HEAD` (commit first), as `/opt/haseen.tar`, because mkarchiso
copies `airootfs` without file modes.

## What the ISO does

- boots archiso (UEFI and BIOS boot it; the installer needs UEFI);
- logs root in on tty1 and runs `/root/haseen-start.sh`:
  - with a drive labelled `HASEENCFG` holding `haseen-install.conf`, an
    unattended install (`haseen installer --config … --yes`), mirrored on
    the serial console;
  - otherwise the interactive installer: disk and encryption first, then the
    base system installs in the background while it asks for the computer
    name, user, password, time zone, keymap and optional layers.

## Lab

`lab/vm.sh` runs QEMU with KVM and OVMF inside the lab container; the host's
disks are never passed to it.

```sh
lab/vm.sh new lab/lab.conf   # fresh 40 GB disk + HASEENCFG drive (omit the file for interactive)
lab/vm.sh install            # boot the ISO; serial log in ~/.cache/haseen-iso-lab/vm/
lab/vm.sh boot               # boot the installed disk
lab/vm.sh shot /work/vm/x.png; lab/vm.sh type 'text'; lab/vm.sh key ret
LAB_VM=vm2 lab/vm.sh …       # a second VM beside the first
```
