# cmake/WasmCxxShimManifold.cmake
#
# Helper for consumers building manifold (elalish/manifold) on top of
# wasm-cxx-shim for the wasm32-unknown-unknown target. Captures the
# high-change-rate parts of the integration cocktail (FetchContent
# pin, manifold's CMake options) that drift fast across manifold
# versions. Lower-change-rate parts
# (the libc++ `__config_site` override in `test/smoke/include/`, and
# the `<mutex>` and `<memory>` stubs and `libcxx-extras.cpp` in
# `test/manifold-link/`) stay in the shim's test tree for
# libc++-source-drift insulation reasons documented in CLAUDE.md. The
# consumer copies those files into their own tree (or rolls
# equivalents).
#
# Loaded automatically by `find_package(wasm-cxx-shim)`. Source-tree
# consumers (`add_subdirectory(wasm-cxx-shim)`) can include explicitly:
#     include(${wasm-cxx-shim_SOURCE_DIR}/cmake/WasmCxxShimManifold.cmake)
#
# Usage:
#
#     find_package(wasm-cxx-shim REQUIRED COMPONENTS libc libm libcxx)
#     wasm_cxx_shim_add_manifold()  # uses tested defaults (see CHANGELOG)
#
# With overrides:
#
#     wasm_cxx_shim_add_manifold(
#         MANIFOLD_GIT_TAG       <ref>      # tag or SHA; default = shim's tested pin
#         EXTRA_MANIFOLD_PATCHES <p>...     # caller-supplied patches to apply
#     )
#
# To build a local manifold tree instead of fetching one, set
# FETCHCONTENT_SOURCE_DIR_MANIFOLD to it. FetchContent then uses that
# tree as it is: it neither downloads MANIFOLD_GIT_TAG nor applies
# EXTRA_MANIFOLD_PATCHES.
#
# After the call, the `manifold` and `manifoldc` CMake targets exist
# with the right manifold CMake options applied (MANIFOLD_TEST=OFF,
# MANIFOLD_PAR=OFF, MANIFOLD_NO_IOSTREAM=ON, etc.) and ambient
# `add_compile_options` set (-fno-exceptions / -fno-rtti / -nostdlib /
# -nostdinc++). The default pin (manifold master, pre-4.0) has no
# Clipper2: manifold replaced it with its own 2D boolean engine. With a
# 3.x MANIFOLD_GIT_TAG override, manifold's nested FetchContent still
# creates a `Clipper2` target, which the consumer links as well (this
# helper does not pre-declare it). Such a pin also needs libm functions
# the shim's libm leaves out: at v3.5.0, manifold and Clipper2 call
# ilogb, pow, sin, cos and atan2. Provide them from elsewhere (see
# libm/README.md).
#
# The consumer is responsible for:
#   * the `-isystem` chain (libc++ headers, the `__config_site`
#     override, the `<mutex>` stub directory, and the shim's
#     libm/libc include paths);
#   * compiling `libcxx-extras.cpp` (or equivalent) and adding it to
#     the link;
#   * the final `wasm-ld` invocation with `--no-entry --export=...`.
#
# The shim's `test/manifold-link/CMakeLists.txt` is a worked example
# that consumes this helper.
#
# ---
#
# Manifold's `MANIFOLD_NO_IOSTREAM` option (added upstream in #1690)
# does the work: defining it ON propagates `MANIFOLD_NO_IOSTREAM` /
# `MANIFOLD_NO_FILESYSTEM` (and, for 3.x pins, `CLIPPER2_NO_IOSTREAM`)
# as PUBLIC compile defs. The shim just sets the option ON. No
# carry-patches are shipped for default-pin builds.

include_guard(GLOBAL)

# Tested-pin default: manifold master at 2cac6b03 (pre-4.0; its
# CMakeLists still reports 3.5.1). Bumped when CI verifies a new manifold
# combination. Source of truth: this file. Changes here must be paired
# with a CHANGELOG.md entry. A version bump goes with it only when the
# shim's own components changed — a pin move that needs no shim-side
# work rides along in the next release.
set(_wasm_cxx_shim_manifold_default_manifold_tag
    "2cac6b03bddb6d08ae4eae9fc5cc847080084c1e"
    CACHE STRING
    "Default manifold pin used by wasm_cxx_shim_add_manifold()")

function(wasm_cxx_shim_add_manifold)
    cmake_parse_arguments(_WCSAM
        ""
        "MANIFOLD_GIT_TAG"
        "EXTRA_MANIFOLD_PATCHES"
        ${ARGN})

    if(_WCSAM_UNPARSED_ARGUMENTS)
        message(FATAL_ERROR
            "wasm_cxx_shim_add_manifold: unrecognized arguments: ${_WCSAM_UNPARSED_ARGUMENTS}")
    endif()

    if(NOT _WCSAM_MANIFOLD_GIT_TAG)
        set(_WCSAM_MANIFOLD_GIT_TAG "${_wasm_cxx_shim_manifold_default_manifold_tag}")
    endif()

    include(FetchContent)

    # For 3.x pins, manifold owns its Clipper2 declaration
    # (manifoldDeps.cmake) and propagates CLIPPER2_NO_IOSTREAM=ON to it
    # when MANIFOLD_NO_IOSTREAM is on. We don't pre-declare Clipper2.
    set(_manifold_decl_args
        GIT_REPOSITORY https://github.com/elalish/manifold.git
        GIT_TAG        ${_WCSAM_MANIFOLD_GIT_TAG}
        UPDATE_DISCONNECTED TRUE)
    if(_WCSAM_EXTRA_MANIFOLD_PATCHES)
        # `git apply` flag set matches manifold-csg's proven recipe:
        # --ignore-whitespace + --whitespace=nowarn for cross-platform
        # robustness (CRLF, mixed indentation).
        list(APPEND _manifold_decl_args
            PATCH_COMMAND git apply --ignore-whitespace --whitespace=nowarn ${_WCSAM_EXTRA_MANIFOLD_PATCHES})
    endif()
    FetchContent_Declare(manifold ${_manifold_decl_args})

    # Manifold CMake options (the CLIPPER2_* ones only matter for 3.x
    # pins and are inert otherwise). Set BEFORE
    # FetchContent_MakeAvailable. MANIFOLD_NO_IOSTREAM=ON is the
    # load-bearing one — manifold's option chain (added by the
    # carry-patch) propagates it to MANIFOLD_NO_FILESYSTEM and
    # CLIPPER2_NO_IOSTREAM as PUBLIC compile defs.
    set(MANIFOLD_NO_IOSTREAM ON  CACHE BOOL "" FORCE)
    set(MANIFOLD_TEST        OFF CACHE BOOL "" FORCE)
    set(MANIFOLD_CBIND       ON  CACHE BOOL "" FORCE)
    set(MANIFOLD_PYBIND      OFF CACHE BOOL "" FORCE)
    set(MANIFOLD_JSBIND      OFF CACHE BOOL "" FORCE)
    set(MANIFOLD_PAR         OFF CACHE BOOL "" FORCE)
    set(MANIFOLD_EXCEPTIONS  OFF CACHE BOOL "" FORCE)
    set(MANIFOLD_DEBUG       OFF CACHE BOOL "" FORCE)
    set(MANIFOLD_EXPORT      OFF CACHE BOOL "" FORCE)
    set(CLIPPER2_TESTS       OFF CACHE BOOL "" FORCE)
    set(CLIPPER2_UTILS       OFF CACHE BOOL "" FORCE)
    set(CLIPPER2_EXAMPLES    OFF CACHE BOOL "" FORCE)

    # No shared libraries on wasm32-unknown-unknown. manifold defaults
    # BUILD_SHARED_LIBS to ON, and CMake warns about every SHARED library.
    set(BUILD_SHARED_LIBS OFF)

    # With CMAKE_EXPORT_COMPILE_COMMANDS on, manifold copies the compiler's
    # implicit include directories into CMAKE_CXX_STANDARD_INCLUDE_DIRECTORIES.
    # That puts clang's resource dir ahead of the -isystem chain, so its
    # <stddef.h> shadows libc++'s and <cstddef> fails. Clearing the list
    # here only affects manifold, since this is function scope.
    set(CMAKE_CXX_IMPLICIT_INCLUDE_DIRECTORIES "")

    # Compile flags applied to manifold (and Clipper2 on 3.x pins) via
    # the ambient add_compile_options. They are set on the calling
    # directory, so they also apply to targets the caller adds after
    # this call. manifold sets MANIFOLD_PAR=-1 and the
    # NO_IOSTREAM/NO_FILESYSTEM macros as PUBLIC compile definitions
    # itself.
    add_compile_options(
        -fno-exceptions
        -fno-rtti
        -nostdlib
        -nostdinc++
        -DCLIPPER2_MAX_DECIMAL_PRECISION=8
    )

    FetchContent_MakeAvailable(manifold)
endfunction()
