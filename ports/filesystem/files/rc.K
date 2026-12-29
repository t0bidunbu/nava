#!/bin/sh
# System shutdown: stop everything that may write, then release the disks
export PATH=/usr/sbin:/usr/bin

killall5 -15
sleep 1
killall5 -9
sync

awk '$1 ~ /^\/dev\// && $2 != "/" { print $2 }' /proc/mounts | sort -r | while read -r dir; do
	umount "$dir"
done
if [ -f /etc/fstab ]; then
	mount -o remount,ro / || echo "The root file system could not be released."
fi
exit 0
