#!/usr/bin/env bash
# Boot the ISO in QEMU with UEFI firmware.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/vm.sh"

uefi_options
start_vm live-uefi "${UEFI[@]}" -cdrom out/nava.iso -nic none
wait_for 'nava login:' 300 "UEFI: boots to a login prompt"
send root
wait_for 'root@nava:' 30 "UEFI: root can log in"
check "UEFI: the kernel was started by UEFI" '[ -d /sys/firmware/efi ]'
power_off
