#!/bin/sh
# System start
export PATH=/usr/sbin:/usr/bin

mount -t proc -o nosuid,noexec,nodev proc /proc
mount -t sysfs -o nosuid,noexec,nodev sysfs /sys
mount -t devtmpfs -o mode=0755,nosuid devtmpfs /dev
mkdir -p /dev/pts /dev/shm
mount -t devpts -o mode=0620,gid=5 devpts /dev/pts
mount -t tmpfs -o mode=1777,nosuid,nodev tmpfs /dev/shm
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /run

hostname -F /etc/hostname
syslogd
klogd

ip link set lo up
for dev in /sys/class/net/*; do
	[ -e "$dev/device" ] || continue
	udhcpc -b -i "${dev##*/}" -s /usr/share/udhcpc/default.script >/dev/null 2>&1 &
done
