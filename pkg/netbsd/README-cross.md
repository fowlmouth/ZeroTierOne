# Cross-compiling the NetBSD package (evbppc / powerpc)

`build-cross.sh` cross-compiles `zerotier-one` for a NetBSD/powerpc machine
(default: `evbppc`) on a NetBSD host of any other architecture, then builds
the pkg_install package with `build-package.sh`. The native build is not
affected: cross-compiling is opt-in via a CMake toolchain file.

    pkg/netbsd/build-cross.sh [machine]

## One-time host setup

Two things are needed on the build host, both under `~/cross` by default
(override with the `NETBSD_TOOLDIR` / `NETBSD_SYSROOT` environment
variables):

1. **Cross toolchain** from the NetBSD source tree of the *target* release:

       git clone ... netbsd-src            # or extract the source sets
       cd netbsd-src
       ./build.sh -m evbppc -T ~/cross/tooldir-evbppc -U tools

   This produces `~/cross/tooldir-evbppc/bin/powerpc--netbsd-{gcc,g++,ar,...}`.
   No binary `cross-powerpc-netbsd-gcc` package exists in pkgsrc, so building
   it from source is the supported route (about half an hour on a modern
   machine).

2. **Target sysroot** from the target's release sets:

       mkdir -p ~/cross/sysroot-evbppc
       cd ~/cross/sysroot-evbppc
       tar -xzf .../NetBSD-<version>/evbppc/binary/sets/base.tgz
       tar -xzf .../NetBSD-<version>/evbppc/binary/sets/comp.tgz

Also needed on the host: `cmake`, `ninja`, and `cargo` (only for the
one-time generation of `rustybits/target/rustybits.h`, which is
architecture-independent; the cross build itself skips Rust because Rust has
no std for `powerpc-unknown-netbsd` and zeroidc is disabled on the BSDs
anyway).

OpenTelemetry is kept (the daemon links the header-only OTel API). The
host's `.deps` prefix cannot be reused because OTel's installed
config-version records the bitness of the build that installed it, and CMake
rejects it for a 32-bit target; `build-cross.sh` therefore cross-builds an
API-only OTel prefix with the toolchain into `.deps-cross-<machine>` on
first use.

## What the cross build does differently

- `CMAKE_TOOLCHAIN_FILE=pkg/netbsd/cross-powerpc.cmake` selects the
  `powerpc--netbsd` compilers and points header/library searches at the
  sysroot (OpenSSL is taken from the target's base system there).
- rustybits is skipped (no cargo run, nothing linked): with zeroidc disabled
  on the BSDs, no rustybits symbol is referenced by the C++ code.
- The build tree is separate: `build-netbsd-<machine>-release/`.
- `build-package.sh` receives `ZT_PKG_VERSION` (the powerpc binary cannot be
  executed on the host to ask it) and `ZT_PKG_MACHINE_ARCH=powerpc`, so the
  package's build-info describes the target, not the build host.
