# Helpers for the QEMU tests. Usage: start_vm log-name qemu-options...
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
[ -f out/nava.iso ] || { echo "out/nava.iso is missing" >&2; exit 1; }
TMP=$(mktemp -d) || exit 1
VMPID= N=0
trap '[ -z "$VMPID" ] || kill "$VMPID" 2>/dev/null; rm -rf "${TMP:?}"' EXIT

fail() { echo "FAIL: $*" >&2; tail -n 60 "$LOG" | tr -d '\r' >&2; exit 1; }

start_vm() {
	local accel=()
	LOG=out/$1.log; shift
	: > "$LOG"; POS=1
	[ ! -w /dev/kvm ] || accel=(-enable-kvm)
	# The console is a pipe for input and the log file for output.
	rm -f "$TMP/console"
	mkfifo "$TMP/console" || exit 1
	exec 3<>"$TMP/console"
	qemu-system-x86_64 "${accel[@]}" -m 1024 -display none -serial stdio -monitor none \
		-no-reboot "$@" <&3 >"$LOG" 2>&1 &
	VMPID=$!
}

# UEFI firmware with its own writable copy of the settings.
uefi_options() {
	local dir=/usr/share/OVMF
	cp $dir/OVMF_VARS_4M.fd "$TMP/vars.fd" || exit 1
	UEFI=(-machine q35 -drive if=pflash,format=raw,readonly=on,file=$dir/OVMF_CODE_4M.fd
		-drive if=pflash,format=raw,file="$TMP/vars.fd")
}

# Look only at output that appeared after the last send.
send() { POS=$(($(wc -c < "$LOG") + 1)); printf '%s\n' "$1" >&3; }
seen() { tail -c "+$POS" "$LOG" | grep -aqE "$1"; }
wait_for() { # pattern, seconds, description
	local i
	for ((i = 0; i < $2; i++)); do
		seen "$1" && { echo "ok: $3"; return; }
		kill -0 "$VMPID" 2>/dev/null || fail "QEMU stopped before: $3"
		sleep 1
	done
	fail "timed out: $3"
}
# The echoed command never contains the marker itself, because of the quotes.
check() { # description, command
	N=$((N + 1))
	send "$2 && echo PASS\"\"ED-$N-"
	wait_for "PASSED-$N-" 60 "$1"
}
power_off() {
	local i
	send poweroff
	for ((i = 0; i < 60; i++)); do
		kill -0 "$VMPID" 2>/dev/null || { VMPID=; echo "ok: powers off"; return; }
		sleep 1
	done
	fail "timed out: powers off"
}
