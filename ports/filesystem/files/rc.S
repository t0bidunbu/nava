#!/bin/sh
# System start. An installed system has an /etc/fstab, the live system has none.
export PATH=/usr/sbin:/usr/bin

mount -t proc -o nosuid,noexec,nodev proc /proc
mount -t sysfs -o nosuid,noexec,nodev sysfs /sys
# The kernel has already mounted /dev when it started from a disk.
mountpoint -q /dev || mount -t devtmpfs -o mode=0755,nosuid devtmpfs /dev
mkdir -p /dev/pts /dev/shm
mount -t devpts -o mode=0620,gid=5 devpts /dev/pts
mount -t tmpfs -o mode=1777,nosuid,nodev tmpfs /dev/shm
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /run

if [ -f /etc/fstab ]; then
	root=$(awk '$1 !~ /^#/ && $2 == "/" { print $1 }' /etc/fstab)
	e2fsck -p "$root"
	status=$?
	if [ $status -ge 4 ]; then
		echo "The root file system has errors that need manual repair."
		echo "It is mounted read-only. Run: e2fsck $root"
		echo "The system restarts when you leave this shell."
		sh </dev/console >/dev/console 2>&1
		reboot -f
	elif [ $status -ge 2 ]; then
		echo "The root file system was repaired; restarting."
		reboot -f
	fi
	mount -o remount,rw /
	mount -a
fi

hostname -F /etc/hostname
syslogd
klogd

ip link set lo up
for dev in /sys/class/net/*; do
	[ -e "$dev/device" ] || continue
	udhcpc -b -i "${dev##*/}" -s /usr/share/udhcpc/default.script >/dev/null 2>&1 &
done
