#!/bin/sh
# Cross-compile zerotier-one for a NetBSD/powerpc machine (default: evbppc) on
# a NetBSD host of a different architecture, then build the binary package.
#
# One-time host setup (details in cross-powerpc.cmake and README-cross.md):
#   - cross toolchain:  build.sh -m evbppc -T ~/cross/tooldir-evbppc -U tools
#                       (from the NetBSD source tree of the target release)
#   - target sysroot:   base.tgz + comp.tgz of the target release extracted
#                       into ~/cross/sysroot-evbppc
#   - cmake, ninja, and (once, for rustybits.h) cargo on the host
#   - opentelemetry-cpp API: the target prefix is cross-built automatically
#     into .deps-cross-<machine> (the host's .deps cannot be reused because
#     its OTel config records 64-bit bitness)
#
# Usage:
#    pkg/netbsd/build-cross.sh [machine]     # default: evbppc
#
# NETBSD_TOOLDIR / NETBSD_SYSROOT override the ~/cross defaults.

set -e

MACHINE="${1:-evbppc}"
case "$MACHINE" in
evbppc|macppc|sandpoint|ofppc|prep|rs6000|bebox)
	MACHINE_ARCH=powerpc
	;;
*)
	echo "unsupported machine: $MACHINE (only powerpc machines are wired up)" >&2
	exit 1
	;;
esac

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT/build-netbsd-$MACHINE-release"

NETBSD_TOOLDIR="${NETBSD_TOOLDIR:-$HOME/cross/tooldir-$MACHINE}"
NETBSD_SYSROOT="${NETBSD_SYSROOT:-$HOME/cross/sysroot-$MACHINE}"
export NETBSD_TOOLDIR NETBSD_SYSROOT

CC="$NETBSD_TOOLDIR/bin/powerpc--netbsd-gcc"
if [ ! -x "$CC" ]; then
	echo "cross compiler not found: $CC" >&2
	echo "build one from the NetBSD source tree of the target release:" >&2
	echo "    ./build.sh -m $MACHINE -T $NETBSD_TOOLDIR -U tools" >&2
	exit 1
fi
if [ ! -f "$NETBSD_SYSROOT/usr/lib/libc.so.12" ]; then
	echo "target sysroot not found: $NETBSD_SYSROOT" >&2
	echo "extract the target's base.tgz and comp.tgz there" >&2
	exit 1
fi

# The cross build skips Rust entirely (no Rust std for the target; zeroidc is
# disabled on the BSDs anyway), but service/OneService.cpp includes the
# cbindgen-generated rustybits.h. That header is architecture-independent, so
# generate it with a one-time host cargo build if it is missing.
if [ ! -f "$ROOT/rustybits/target/rustybits.h" ]; then
	echo "generating rustybits.h (one-time host cargo build)..."
	(cd "$ROOT/rustybits" && cargo build --release --no-default-features)
fi

# OpenTelemetry API: the daemon links the header-only OTel API, and OTel's
# installed config-version records the pointer size of the build that
# installed it -- CMake rejects a prefix when the target bitness differs
# (powerpc is 32-bit), so the host prefix (.deps) cannot be reused. Build an
# API-only prefix for the target with the cross toolchain instead, from the
# same pinned opentelemetry-cpp checkout the host bootstrap uses.
CROSS_DEPS="$ROOT/.deps-cross-$MACHINE"
OTEL_SRC="$ROOT/.deps-build/opentelemetry-cpp-src"
if [ ! -f "$CROSS_DEPS/lib/cmake/opentelemetry-cpp/opentelemetry-cpp-config.cmake" ]; then
	if [ ! -d "$OTEL_SRC/.git" ]; then
		echo "fetching opentelemetry-cpp source (host bootstrap) ..."
		(cd "$ROOT" && bash scripts/bootstrap-deps.sh)
	fi
	echo "building opentelemetry-cpp API prefix for $MACHINE in $CROSS_DEPS ..."
	cmake -S "$OTEL_SRC" -B "$ROOT/.deps-build/otel-$MACHINE" -G Ninja \
		-DCMAKE_TOOLCHAIN_FILE="$HERE/cross-powerpc.cmake" \
		-DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INSTALL_PREFIX="$CROSS_DEPS" \
		-DCMAKE_POSITION_INDEPENDENT_CODE=ON \
		-DBUILD_TESTING=OFF \
		-DOPENTELEMETRY_INSTALL=ON \
		-DWITH_API_ONLY=ON
	cmake --build "$ROOT/.deps-build/otel-$MACHINE"
	cmake --install "$ROOT/.deps-build/otel-$MACHINE"
fi

cmake -S "$ROOT" -B "$BUILD_DIR" -G Ninja \
	-DCMAKE_TOOLCHAIN_FILE="$HERE/cross-powerpc.cmake" \
	-DCMAKE_PREFIX_PATH="$CROSS_DEPS" \
	-DCMAKE_BUILD_TYPE=Release
cmake --build "$BUILD_DIR" --target zerotier-one

# The powerpc binary cannot run on the build host: take the version from
# version.h and record the target arch in the package build-info.
VERSION=$(awk '
	/^#define[ \t]+ZEROTIER_ONE_VERSION_MAJOR[ \t]/ { major = $3 }
	/^#define[ \t]+ZEROTIER_ONE_VERSION_MINOR[ \t]/ { minor = $3 }
	/^#define[ \t]+ZEROTIER_ONE_VERSION_REVISION[ \t]/ { rev = $3 }
	END { printf "%d.%d.%d", major, minor, rev }' "$ROOT/version.h")

ZT_PKG_VERSION="$VERSION" \
ZT_PKG_MACHINE_ARCH="$MACHINE_ARCH" \
	"$HERE/build-package.sh" "$BUILD_DIR/zerotier-one"
