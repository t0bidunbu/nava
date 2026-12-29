#!/usr/bin/env bash
# Boot the ISO in QEMU (BIOS), log in on the serial console and use the system.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/vm.sh"

start_vm live-bios -cdrom out/nava.iso -nic user,model=virtio-net-pci
wait_for 'nava login:' 240 "boots to a login prompt"
send root
wait_for 'root@nava:' 30 "root can log in"
check "all packages are installed" '[ $(pkginfo -i | wc -l) -eq 6 ]'
check "file ownership is known" 'pkginfo -o /usr/bin/busybox | grep -q ^busybox-'
check "the network gets an address" 'for i in 1 2 3 4 5 6 7 8 9 10; do ip -4 addr | grep -q 10.0.2 && break; sleep 2; done; ip -4 addr | grep -q 10.0.2'
check "the install medium mounts" 'mount -t iso9660 -o ro /dev/sr0 /mnt'
check "a package installs" 'pkgadd /mnt/packages/zlib-*.txz && [ -f /usr/include/zlib.h ]'
check "a package is removed" 'pkgrm zlib && [ ! -e /usr/include/zlib.h ] && [ -d /usr/lib ]'
power_off
