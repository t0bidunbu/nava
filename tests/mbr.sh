#!/usr/bin/env bash
# Check the boot area that the installer writes, byte by byte.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
T=$(mktemp -d) || exit 1
trap 'rm -rf "${T:?}"' EXIT
FAILED=0
is() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got $2, expected $3"; FAILED=1; fi; }
hex() { od -An -v -tx1 -j"$1" -N"$2" "$T/head" | tr -d ' \n'; }

head -c 512 /dev/zero | tr '\0' 'B' > "$T/boot.img"
head -c 100000 /dev/zero | tr '\0' 'C' > "$T/core.img"
sh -c '. ports/installer/mbr.sh; plan_partitions 4194304; make_boot_area "$1/head" 305419896 "$1/boot.img" "$1/core.img"' - "$T"
is "size is 1 MiB" "$(stat -c %s "$T/head")" 1048576
is "boot code ends before the disk id" "$(hex 438 6)" 424278563412
is "partition 1: EFI, 2048 + 204800" "$(hex 446 16)" 00feffffeffeffff0008000000200300
is "partition 2: Linux, to the last MiB" "$(hex 462 16)" 00feffff83feffff0028030000d03c00
is "partitions 3 and 4 are empty" "$(hex 478 32)" "$(printf '0%.0s' {1..64})"
is "signature, then the GRUB core" "$(hex 510 4)" 55aa4343
is "GRUB core is complete" "$(tail -c +513 "$T/head" | head -c 100000 | cmp - "$T/core.img" && echo same)" same
big=$(sh -c '. ports/installer/mbr.sh; plan_partitions 9000000000; echo $((P2_START + P2_SIZE <= MBR_LIMIT))')
is "large disks stay within the MBR limit" "$big" 1
exit $FAILED
