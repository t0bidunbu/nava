#!/usr/bin/env bash
# Tests for pkgmk, pkgadd, pkgrm and pkginfo. Needs no root and no compiler.
set -u
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# Real symlinks under Git Bash on Windows.
export MSYS=winsymlinks:sys CYGWIN=winsymlinks:sys

T=$(mktemp -d "${TMPDIR:-/tmp}/navatest.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT
export SOURCE_DIR=$T/sources PACKAGE_DIR=$T/packages WORK_DIR=$T/work
# Tests choose the variant themselves, whatever the caller has set.
export MULTILIB=0
R=$T/root
mkdir "$R"
FAILED=0 COUNT=0

ok() { # description, command...
	local d=$1; shift; COUNT=$((COUNT + 1))
	if "$@" > "$T/log" 2>&1; then echo "ok   $d"
	else echo "FAIL $d"; sed 's/^/     /' "$T/log"; FAILED=$((FAILED + 1)); fi
}
no() { # description, expected message, command...
	local d=$1 m=$2; shift 2; COUNT=$((COUNT + 1))
	if "$@" > "$T/log" 2>&1; then echo "FAIL $d (succeeded)"; FAILED=$((FAILED + 1))
	elif ! grep -q -- "$m" "$T/log"; then echo "FAIL $d (wrong message)"; sed 's/^/     /' "$T/log"; FAILED=$((FAILED + 1))
	else echo "ok   $d"; fi
}
mk() { bash "$REPO/pkgtools/pkgmk" "$@"; }
add() { sh "$REPO/pkgtools/pkgadd" -r "$R" "$@"; }
del() { sh "$REPO/pkgtools/pkgrm" -r "$R" "$@"; }
info() { sh "$REPO/pkgtools/pkginfo" -r "$R" "$@"; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
port() { mkdir -p "$T/ports/$1"; cat > "$T/ports/$1/Pkgfile"; }
P=$PACKAGE_DIR

# The real shell-only ports, copied so that footprints stay out of the repo.
cp -r "$REPO/ports/filesystem" "$REPO/ports/pkgtools" "$T/ports/" 2>/dev/null ||
	{ mkdir "$T/ports"; cp -r "$REPO/ports/filesystem" "$REPO/ports/pkgtools" "$T/ports/"; }
rm -f "$T"/ports/*/.footprint.*
ok "filesystem builds" mk "$T/ports/filesystem"
ok "pkgtools builds" mk "$T/ports/pkgtools"
ok "filesystem installs" add "$P/filesystem-0.1-x86_64-1.txz"
ok "pkgtools installs" add "$P/pkgtools-0.1-x86_64-1.txz"
ok "/bin is a symlink" test -L "$R/bin"
ok "tools reachable through /sbin" test -f "$R/sbin/pkgadd"
ok "installed tools find their library" sh "$R/usr/sbin/pkginfo" -h

port demo <<'X'
name=demo; version=1; release=1
build() { mkdir -p "$PKG"/{etc,usr/bin,usr/share/demo}; echo one > "$PKG/etc/demo.conf"
	echo v1 > "$PKG/usr/bin/demo"; echo old > "$PKG/usr/share/demo/old file"; ln -s demo "$PKG/usr/bin/demo-link"; }
build32() { mkdir -p "$PKG/usr/lib32"; echo 32 > "$PKG/usr/lib32/libdemo.so"; }
X
ok "demo builds" mk "$T/ports/demo"
ok "unchanged port is skipped" sh -c "bash '$REPO/pkgtools/pkgmk' '$T/ports/demo' | grep -q 'up to date'"
sum1=$(sha256sum < "$P/demo-1-x86_64-1.txz")
ok "forced rebuild" mk -f "$T/ports/demo"
ok "rebuild is byte-identical" test -s "$P/demo-1-x86_64-1.txz" -a "$sum1" = "$(sha256sum < "$P/demo-1-x86_64-1.txz")"
ok "multilib variant builds" env MULTILIB=1 bash "$REPO/pkgtools/pkgmk" "$T/ports/demo"
ok "each variant has its own footprint" test -f "$T/ports/demo/.footprint.x86_64_multilib" -a -f "$T/ports/demo/.footprint.x86_64"
ok "only the multilib footprint has lib32" sh -c "grep -q lib32/libdemo '$T/ports/demo/.footprint.x86_64_multilib' && ! grep -q lib32 '$T/ports/demo/.footprint.x86_64'"

ok "demo installs" add "$P/demo-1-x86_64-1.txz"
no "second install is refused" "already installed" add "$P/demo-1-x86_64-1.txz"
ok "owner lookup" sh -c "sh '$REPO/pkgtools/pkginfo' -r '$R' -o /usr/bin/demo | grep -qx demo-1-x86_64-1"
no "essential package is protected" "essential" del filesystem

echo mine > "$R/etc/demo.conf"
port demo <<'X'
name=demo; version=2; release=1
build() { mkdir -p "$PKG"/{etc,usr/bin}; echo two > "$PKG/etc/demo.conf"; echo v2 > "$PKG/usr/bin/demo"; }
X
no "changed contents fail the footprint" "footprint mismatch" mk "$T/ports/demo"
ok "footprint update" mk -uf "$T/ports/demo"
ok "upgrade" add -u "$P/demo-2-x86_64-1.txz"
ok "new version is in place" grep -qx v2 "$R/usr/bin/demo"
ok "edited configuration is kept" grep -qx mine "$R/etc/demo.conf"
ok "new configuration is saved as .new" grep -qx two "$R/etc/demo.conf.new"
ok "obsolete file is gone" absent "$R/usr/share/demo/old file"
ok "obsolete directory is gone" absent "$R/usr/share/demo"
ok "obsolete symlink is gone" absent "$R/usr/bin/demo-link"
ok "one record per package" test "$(info -i | grep -c '^demo ')" -eq 1

port clash <<'X'
name=clash; version=1; release=1
build() { mkdir -p "$PKG/usr/bin"; echo clash > "$PKG/usr/bin/demo"; }
X
ok "clash builds" mk "$T/ports/clash"
no "file conflict is refused" "already exist" add "$P/clash-1-x86_64-1.txz"
ok "conflict changed nothing" grep -qx v2 "$R/usr/bin/demo"
ok "conflict can be forced" add -f "$P/clash-1-x86_64-1.txz"
ok "clash is removed" del clash
ok "file still owned by demo survives" test -f "$R/usr/bin/demo"
ok "demo is removed" del demo
ok "demo files are gone" absent "$R/usr/bin/demo"
ok "shared directories survive" test -d "$R/usr/bin" -a -d "$R/home"

port badbin <<'X'
name=badbin; version=1; release=1
build() { mkdir -p "$PKG/bin"; echo x > "$PKG/bin/x"; }
X
no "real /bin is rejected" "is a symlink on Nava OS" mk "$T/ports/badbin"
port broken <<'X'
name=broken; version=1; release=1
build() { mkdir -p "$PKG/usr"; false; echo x > "$PKG/usr/x"; }
X
no "failing build step stops the build" "build() failed" mk "$T/ports/broken"
echo tampered > "$SOURCE_DIR/file.txt"
port badsum <<'X'
name=badsum; version=1; release=1
source=(https://example.invalid/file.txt)
sha256sums=(0000000000000000000000000000000000000000000000000000000000000000)
build() { :; }
X
no "wrong checksum is rejected" "checksum mismatch" mk "$T/ports/badsum"
sed -i 's/^sha256sums.*/sha256sums=(SKIP)/' "$T/ports/badsum/Pkgfile"
no "download without checksum is rejected" "need a sha256" mk "$T/ports/badsum"

echo evil > "$T/evil"
mkdir -p "$T/in"
( cd "$T/in" && tar -P -cf - ../evil | xz > "$P/evil-1-x86_64-1.txz" )
no "path traversal is rejected" "unsafe paths" add "$P/evil-1-x86_64-1.txz"
( cd "$T/in" && mkdir bin && echo x > bin/x && tar -cf - bin | xz > "$P/dirclash-1-x86_64-1.txz" )
no "directory over symlink is rejected" "types clash" add "$P/dirclash-1-x86_64-1.txz"
ok "/bin is still a symlink" test -L "$R/bin"

echo "$((COUNT - FAILED)) of $COUNT passed"
[ $FAILED -eq 0 ]
