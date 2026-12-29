# Builds the first MiB of a disk: GRUB boot code, partition table, GRUB core.

PART_START=2048       # sector of partition 1, at 1 MiB
ESP_SECTORS=204800    # 100 MiB
MBR_LIMIT=4294967295  # an MBR counts sectors in 32 bits

# Print a number as 4 little-endian bytes.
le32() {
	for _shift in 0 8 16 24; do
		printf "\\$(printf %03o $((($1 >> _shift) & 255)))"
	done
}

# Print a partition entry: type (octal), first sector, sector count.
mbr_entry() {
	printf '\000\376\377\377'
	printf "\\$1"
	printf '\376\377\377'
	le32 "$2"
	le32 "$3"
}

# Set P1_START P1_SIZE P2_START P2_SIZE for a disk of $1 sectors.
plan_partitions() {
	_total=$1
	[ "$_total" -le $MBR_LIMIT ] || _total=$MBR_LIMIT
	P1_START=$PART_START
	P1_SIZE=$ESP_SECTORS
	P2_START=$((P1_START + P1_SIZE))
	# Whole MiB, leaving the last one free.
	P2_SIZE=$(((_total - P2_START) / 2048 * 2048 - 2048))
}

# make_boot_area output disk-id boot.img core.img; needs plan_partitions first.
make_boot_area() {
	dd if=/dev/zero of="$1" bs=1048576 count=1 2>/dev/null &&
	dd if="$3" of="$1" bs=440 count=1 conv=notrunc 2>/dev/null &&
	{
		le32 "$2"
		printf '\000\000'
		mbr_entry 357 "$P1_START" "$P1_SIZE"   # 0xEF, EFI system partition
		mbr_entry 203 "$P2_START" "$P2_SIZE"   # 0x83, Linux
	} | dd of="$1" bs=1 seek=440 conv=notrunc 2>/dev/null &&
	printf '\125\252' | dd of="$1" bs=1 seek=510 conv=notrunc 2>/dev/null &&
	dd if="$4" of="$1" bs=512 seek=1 conv=notrunc 2>/dev/null
}
