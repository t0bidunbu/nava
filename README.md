Nava OS is a linux operating system that can be built from the ground up using a basic toolchain/filesystem. Nava OS currently uses the basic toolchain/filesystem from the Multilib Linux
From Scratch (MLFS) (SysV Edition) and there after helps to build the individual packages so the OS gets very clean build packages.

- uses the basic shell script packaging system from Slackware's pkgtools and CRUX's pkgutils's pkgmk.
- supports both 64-bit and 32-bit libraries in each package as much as possible.

Note: The above approach of using MLFS may change in future because there is issue with the files that get generated at the end that form the footprint as the current system is not able to
create different footprints based on the path chosen.

Last but not the least, I would like to dedicate Nava OS to my parents - Ramesh GK


## Status

Version 0.1 is a small live system: Linux kernel, BusyBox userland with SysV style init, and Nava's own package
tools. It is built with the toolchain of the build host. Building on an MLFS toolchain is still to be done, and so is an
installer: the live system keeps all changes in memory.

## Building

Needs a 64-bit Linux host. No root is required.

    bash nava check        # look for missing build tools
    bash nava test         # test the package tools
    bash nava image        # build everything into out/nava.iso
    bash nava test-boot    # boot the ISO in QEMU and test it
    bash nava run          # boot the ISO in a QEMU window

Set `MULTILIB=1` to build 32-bit libraries as well (needs `gcc-multilib`). The GitHub workflow does all of this and
offers the ISO as a download. Log in as `root`; there is no password.

## Packages

    pkgmk [-f] [-uf|-if] portdir     build a package (build host)
    pkgadd [-r root] [-u] [-f] file  install or upgrade
    pkgrm [-r root] [-f] name        remove
    pkginfo -i | -l name | -o path   list packages, list files, find the owner

A port is a directory in `ports/` with a `Pkgfile`; see `ports/zlib` for one with 32-bit libraries. Multilib builds
have their own architecture tag and their own footprint (`.footprint.x86_64_multilib`), so the two variants no longer
conflict. The first build of a port writes its footprint; later builds must match it.
