# The miniBox guest as a CMake toolchain for a library built with the
# wrapper compilers of toolchain.sh (which carry the guest's flags): no host
# library or header is looked for, and probes are compiled, never run.
# GUEST_TOOLS names the wrappers' folder, MINIBOX_SYSROOT the guest sysroot.
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER "$ENV{GUEST_TOOLS}/gcc")
set(CMAKE_CXX_COMPILER "$ENV{GUEST_TOOLS}/g++")
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
set(CMAKE_FIND_ROOT_PATH "$ENV{MINIBOX_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
