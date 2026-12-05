# CMake toolchain file for cross-compiling to NetBSD/powerpc (evbppc, macppc,
# ...) using a build.sh toolchain and target sysroot. Override their locations
# with NETBSD_TOOLDIR / NETBSD_SYSROOT. Usually invoked via
# pkg/netbsd/build-cross.sh; see pkg/netbsd/README-cross.md for details.

set(CMAKE_SYSTEM_NAME NetBSD)
set(CMAKE_SYSTEM_PROCESSOR powerpc)

if(NOT NETBSD_TOOLDIR)
	if(DEFINED ENV{NETBSD_TOOLDIR})
		set(NETBSD_TOOLDIR "$ENV{NETBSD_TOOLDIR}")
	else()
		set(NETBSD_TOOLDIR "$ENV{HOME}/cross/tooldir-evbppc")
	endif()
endif()
if(NOT NETBSD_SYSROOT)
	if(DEFINED ENV{NETBSD_SYSROOT})
		set(NETBSD_SYSROOT "$ENV{NETBSD_SYSROOT}")
	else()
		set(NETBSD_SYSROOT "$ENV{HOME}/cross/sysroot-evbppc")
	endif()
endif()

set(_zt_target powerpc--netbsd)
set(CMAKE_C_COMPILER   ${NETBSD_TOOLDIR}/bin/${_zt_target}-gcc)
set(CMAKE_CXX_COMPILER ${NETBSD_TOOLDIR}/bin/${_zt_target}-g++)
set(CMAKE_AR           ${NETBSD_TOOLDIR}/bin/${_zt_target}-ar CACHE FILEPATH "cross archiver")
set(CMAKE_RANLIB       ${NETBSD_TOOLDIR}/bin/${_zt_target}-ranlib CACHE FILEPATH "cross ranlib")
set(CMAKE_STRIP        ${NETBSD_TOOLDIR}/bin/${_zt_target}-strip CACHE FILEPATH "cross strip")

set(CMAKE_SYSROOT ${NETBSD_SYSROOT})

# Headers/libraries only from the sysroot; host programs and package configs
# (arch-independent headers) stay usable.
set(CMAKE_FIND_ROOT_PATH ${NETBSD_SYSROOT})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE BOTH)
