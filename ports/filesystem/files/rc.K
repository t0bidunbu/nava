#!/bin/sh
# System shutdown; init then stops all processes and unmounts nothing itself
export PATH=/usr/sbin:/usr/bin
sync
umount -a -r 2>/dev/null
exit 0
