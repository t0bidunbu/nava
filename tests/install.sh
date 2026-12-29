#!/usr/bin/env bash
# Install from the ISO to an empty disk, then boot that disk with BIOS and UEFI.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/vm.sh"

DISK=$TMP/disk.img
SECRET=test-only-password
truncate -s 2G "$DISK" || exit 1

login() {
	wait_for 'nava login:' 300 "$1: boots from the disk"
	send root
	wait_for 'Password:' 30 "$1: asks for the password"
	sleep 1
	send "$SECRET"
	wait_for 'root@nava:' 30 "$1: root can log in"
}

start_vm install -boot d -cdrom out/nava.iso -drive file="$DISK",format=raw,if=virtio -nic none
wait_for 'nava login:' 300 "installer: the live system boots"
send root
wait_for 'root@nava:' 30 "installer: root can log in"
send 'nava-install'
wait_for 'which disk' 30 "installer: finds its medium and asks for a disk"
seen 'vda  2048 MiB' || fail "the disk is not listed"
send vda
wait_for 'again to continue' 10 "installer: asks for confirmation"
send no
wait_for 'nothing was changed' 10 "installer: can be cancelled"
check "installer: cancelling leaves the disk empty" '! head -c 1048576 /dev/vda | tr -d "\000" | grep -q .'
check "installer: refuses its own medium" 'nava-install sr0 2>&1 | grep -q "not a disk"'
send 'nava-install /dev/vda'
wait_for 'again to continue' 30 "installer: asks again"
send vda
wait_for 'New password:' 180 "installer: copies the system and asks for a password"
sleep 1
send "$SECRET"
wait_for 'Retype password:' 10 "installer: asks to repeat the password"
sleep 1
send "$SECRET"
wait_for 'is installed on vda' 60 "installer: finishes"
check "installer: leaves nothing mounted" '! grep -q "^/dev/" /proc/mounts'
power_off

start_vm disk-bios -drive file="$DISK",format=raw,if=virtio -nic none
login BIOS
check "BIOS: root is a writable ext4 file system" 'grep -qE " / ext4 rw" /proc/mounts'
check "BIOS: the base packages are installed" '[ $(pkginfo -i | wc -l) -eq 5 ] && [ ! -e /usr/sbin/nava-install ]'
check "BIOS: a file can be written" 'echo persistent > /root/note'
power_off

# Another controller and name (sda): the system must not depend on vda.
uefi_options
start_vm disk-uefi "${UEFI[@]}" -drive file="$DISK",format=raw,if=none,id=d0 \
	-device ide-hd,drive=d0,bus=ide.0,bootindex=0 -nic none
login UEFI
check "UEFI: the kernel was started by UEFI" '[ -d /sys/firmware/efi ] && [ -b /dev/sda2 ]'
check "UEFI: the file from the last start is there" 'grep -qx persistent /root/note'
check "UEFI: the last shutdown was clean" '! dmesg | grep -iE "ext4.*recover"'
check "UEFI: the EFI partition mounts" 'mount /boot/efi && [ -f /boot/efi/EFI/BOOT/BOOTX64.EFI ]'
power_off
