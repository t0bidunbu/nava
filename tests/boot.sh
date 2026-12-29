#!/usr/bin/env bash
# Boot the ISO in QEMU, log in on the serial console and use the system.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[ -f out/nava.iso ] || { echo "out/nava.iso is missing" >&2; exit 1; }

LOG=out/boot.log
: > "$LOG"
accel=()
[ ! -w /dev/kvm ] || accel=(-enable-kvm)
# The console is a pipe for input and the log file for output.
TMP=$(mktemp -d) || exit 1
mkfifo "$TMP/console" || exit 1
exec 3<>"$TMP/console"
qemu-system-x86_64 "${accel[@]}" -m 1024 -cdrom out/nava.iso -display none -serial stdio \
	-monitor none -no-reboot -nic user,model=virtio-net-pci <&3 >"$LOG" 2>&1 &
VMPID=$!
trap 'kill "$VMPID" 2>/dev/null; rm -rf "${TMP:?}"' EXIT

fail() { echo "FAIL: $*" >&2; tail -n 60 "$LOG" >&2; exit 1; }
wait_for() {
	local i
	for ((i = 0; i < $2; i++)); do
		grep -qE "$1" "$LOG" && { echo "ok: $3"; return; }
		kill -0 "$VMPID" 2>/dev/null || fail "QEMU stopped before: $3"
		sleep 1
	done
	fail "timed out: $3"
}
# The echoed command never contains the marker itself, because of the quotes.
check() {
	N=$((N + 1))
	printf '%s && echo PASS""ED-%s-\n' "$2" "$N" >&3
	wait_for "PASSED-$N-" 60 "$1"
}
N=0

wait_for 'nava login:' 240 "boots to a login prompt"
printf 'root\n' >&3
wait_for 'root@nava:' 30 "root can log in"
check "all base packages are installed" '[ $(pkginfo -i | wc -l) -eq 4 ]'
check "file ownership is known" 'pkginfo -o /usr/bin/busybox | grep -q ^busybox-'
check "the network gets an address" 'for i in 1 2 3 4 5 6 7 8 9 10; do ip -4 addr | grep -q 10.0.2 && break; sleep 2; done; ip -4 addr | grep -q 10.0.2'
check "the install medium mounts" 'mount -t iso9660 -o ro /dev/sr0 /mnt'
check "a package installs" 'pkgadd /mnt/packages/zlib-*.txz && [ -f /usr/include/zlib.h ]'
check "a package is removed" 'pkgrm zlib && [ ! -e /usr/include/zlib.h ] && [ -d /usr/lib ]'
printf 'poweroff\n' >&3
for ((i = 0; i < 60; i++)); do
	kill -0 "$VMPID" 2>/dev/null || { echo "ok: powers off"; exit 0; }
	sleep 1
done
fail "timed out: powers off"
