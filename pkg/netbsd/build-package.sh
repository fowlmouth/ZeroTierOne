#!/bin/sh
# Build a NetBSD binary package (.tgz) for ZeroTier One.
#
# Packages the zerotier-one binary from the netbsd-release CMake build
# tree into a pkg_install-format package that can be installed with
# pkg_add and managed with pkgin.
#
# Run from the repository root (or anywhere):
#    pkg/netbsd/build-package.sh [path-to-zerotier-one]
#
# Cross builds (see build-cross.sh) set:
#    ZT_PKG_VERSION          package version; the cross binary cannot be executed
#                            on the build host to ask it
#    ZT_PKG_MACHINE_ARCH     MACHINE_ARCH/MACHINE_GNU_ARCH recorded in build-info
#                            (the target arch, e.g. powerpc), overriding the host's

set -e

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILD_DIR="$ROOT/build-netbsd-release"
HERE="$(cd "$(dirname "$0")" && pwd)"
PREFIX=/usr/pkg
PKG_TOOLS=/usr/pkg/sbin

BIN="${1:-$BUILD_DIR/zerotier-one}"
if [ ! -x "$BIN" ]; then
	echo "zerotier-one binary not found: $BIN" >&2
	exit 1
fi

if [ -n "$ZT_PKG_VERSION" ]; then
	VERSION="$ZT_PKG_VERSION"
else
	VERSION="$("$BIN" -v)"
fi
PKGNAME="zerotier-$VERSION"
STAGE="$HERE/stage"
MACHINE_ARCH="${ZT_PKG_MACHINE_ARCH:-$(uname -p)}"

# --- staging tree ---
rm -rf "$STAGE"
mkdir -p \
	"$STAGE$PREFIX/bin" \
	"$STAGE$PREFIX/sbin" \
	"$STAGE$PREFIX/man/man1" \
	"$STAGE$PREFIX/man/man8" \
	"$STAGE$PREFIX/share/examples/rc.d"

install -m 0555 "$BIN" "$STAGE$PREFIX/sbin/zerotier-one"
ln -sf zerotier-one "$STAGE$PREFIX/sbin/zerotier-cli"
ln -sf ../sbin/zerotier-one "$STAGE$PREFIX/bin/zerotier-idtool"

install -m 0444 "$ROOT/doc/zerotier-cli.1" "$STAGE$PREFIX/man/man1/zerotier-cli.1"
install -m 0444 "$ROOT/doc/zerotier-idtool.1" "$STAGE$PREFIX/man/man1/zerotier-idtool.1"
install -m 0444 "$ROOT/doc/zerotier-one.8" "$STAGE$PREFIX/man/man8/zerotier-one.8"

install -m 0555 "$HERE/files/rc.zerotier" "$STAGE$PREFIX/share/examples/rc.d/zerotier"

# --- build info ---
cat > "$HERE/build-info" <<EOF
OPSYS=NetBSD
OS_VERSION=$(uname -r)
OS_KERNEL_VERSION=$(uname -v)
MACHINE_ARCH=${MACHINE_ARCH}
MACHINE_GNU_ARCH=${MACHINE_ARCH}
PKGTOOLS_VERSION=$(/usr/pkg/sbin/pkg_add -V)
EOF

# --- create package ---
rm -f "$HERE/$PKGNAME.tgz"
"$PKG_TOOLS/pkg_create" -v \
	-c "$HERE/files/comment" \
	-d "$HERE/files/descr" \
	-f "$HERE/files/plist" \
	-p "$STAGE$PREFIX" \
	-I "$PREFIX" \
	-B "$HERE/build-info" \
	-i "$HERE/files/INSTALL" \
	-k "$HERE/files/DEINSTALL" \
	-D "$HERE/files/display" \
	"$HERE/$PKGNAME.tgz"

rm -rf "$STAGE"

echo
echo "Created: $HERE/$PKGNAME.tgz"
echo "Install (as root): pkg_add $HERE/$PKGNAME.tgz"
