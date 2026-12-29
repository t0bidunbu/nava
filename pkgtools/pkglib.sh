# Shared helpers for pkgadd, pkgrm and pkginfo.
# POSIX sh: these tools must run under BusyBox ash on the target.

PROG=${0##*/}
# Never empty, so that no path below can collapse to "/". "/." is the live root.
ROOT=/.

say() { printf '%s\n' "$*"; }
die() { printf '%s: %s\n' "$PROG" "$*" >&2; exit 1; }

set_root() {
	[ -d "$1" ] || die "root directory not found: $1"
	ROOT=$(cd "$1" && pwd) || die "cannot enter $1"
	[ "$ROOT" != / ] || ROOT=/.
}

db_dir() { printf '%s/var/lib/pkg/packages\n' "${ROOT:?}"; }

# Split name-version-arch-release into P_NAME P_VERSION P_ARCH P_RELEASE.
pkg_split() {
	case $1 in
		*/*|.*|-*) return 1 ;;
		?*-?*-?*-?*) ;;
		*) return 1 ;;
	esac
	P_RELEASE=${1##*-}; _r=${1%-*}
	P_ARCH=${_r##*-};   _r=${_r%-*}
	P_VERSION=${_r##*-}
	P_NAME=${_r%-*}
	[ -n "$P_NAME" ] && [ -n "$P_VERSION" ] && [ -n "$P_ARCH" ] && [ -n "$P_RELEASE" ]
}

# Print the record name of an installed package, or fail.
find_record() {
	for _f in "$(db_dir)"/*; do
		[ -f "$_f" ] || continue
		if pkg_split "${_f##*/}" && [ "$P_NAME" = "$1" ]; then
			printf '%s\n' "${_f##*/}"
			return 0
		fi
	done
	return 1
}

record_files() { sed '1,/^FILE LIST:$/d' "$(db_dir)/$1"; }

# Files owned by every installed package except record $1.
other_files() {
	for _f in "$(db_dir)"/*; do
		[ -f "$_f" ] || continue
		[ "${_f##*/}" = "$1" ] || record_files "${_f##*/}"
	done
}

# Print the lines of file $1 that are not in file $2.
lines_not_in() {
	awk -v seen="$2" 'BEGIN { while ((getline l < seen) > 0) s[l] = 1 } !($0 in s)' "$1"
}

# Delete the paths listed in file $1: files first, then empty directories.
remove_paths() {
	grep -v '/$' "$1" | while IFS= read -r _p; do
		[ -n "$_p" ] || continue
		rm -f "${ROOT:?}/${_p:?}" || say "$PROG: could not remove /$_p" >&2
	done
	grep '/$' "$1" | sort -r | while IFS= read -r _p; do
		_p=${_p%/}
		[ -n "$_p" ] || continue
		if [ -d "$ROOT/$_p" ] && [ ! -L "$ROOT/$_p" ]; then
			rmdir "${ROOT:?}/${_p:?}" 2>/dev/null
		fi
	done
	return 0
}

make_tmp() {
	TMP=$(mktemp -d "${TMPDIR:-/tmp}/pkgtools.XXXXXX") || die "cannot create a temporary directory"
	trap 'rm -rf "${TMP:?}"' EXIT
	trap 'exit 1' HUP INT TERM
}
