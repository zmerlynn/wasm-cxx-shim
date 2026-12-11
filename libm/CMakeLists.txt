# libm — math library subset for wasm32-unknown-unknown.
#
# Independently buildable. 10 .c files vendored from musl via wasi-libc,
# plus internal helper headers and a public <math.h> chain.
#
# See README.md for symbol list, source provenance, and swap instructions.

# 10 .c files: the libm functions manifold's library code calls at the
# tested pins. Nine have exact results (fmax, fmin, fmod, frexp, ldexp,
# nextafter, remquo, round, scalbn). acos is inexact: manifold's
# CrossSection::Offset calls std::acos at 2cac6b03 and v4.0.0, and
# leaves libm once the pin includes elalish/manifold#2241. manifold
# otherwise brings its own trig in manifold/math.h so results do not
# depend on the platform's libm. pow and tanh, which manifold's tests
# call, are built separately in test/test-libm/ and not shipped.
# Glob-free for reproducibility: a stray file in src/musl/ won't silently
# get pulled in.
set(WASM_CXX_SHIM_LIBM_SOURCES
    src/musl/acos.c
    src/musl/fmax.c
    src/musl/fmin.c
    src/musl/fmod.c
    src/musl/frexp.c
    src/musl/ldexp.c
    src/musl/nextafter.c
    src/musl/remquo.c
    src/musl/round.c
    src/musl/scalbn.c
)

add_library(wasm-cxx-shim-libm STATIC ${WASM_CXX_SHIM_LIBM_SOURCES})
add_library(wasm-cxx-shim::libm ALIAS wasm-cxx-shim-libm)
set_target_properties(wasm-cxx-shim-libm PROPERTIES EXPORT_NAME libm)

# Include paths and flags for musl libm sources. A function, so
# test/test-libm/ builds its musl files the same way.
function(wasm_cxx_shim_libm_setup target)
    set(_libm_dir ${CMAKE_CURRENT_FUNCTION_LIST_DIR})
    target_include_directories(${target}
        # Public headers consumers see: our musl-derived <math.h> chain.
        PUBLIC $<BUILD_INTERFACE:${_libm_dir}/include>
    )
    # `BEFORE` is load-bearing: musl's `src/include/features.h` overrides the
    # public `include/features.h` to add `hidden`/`weak`/`weak_alias` macros
    # that musl libm sources rely on. Keep the override path EARLIER on the
    # include search than the public path.
    target_include_directories(${target} BEFORE PRIVATE
        ${_libm_dir}/src/internal
    )
    target_compile_options(${target} PRIVATE
        -Os
        # Stability: never let codegen fold mul+add into a fused-multiply-add
        # automatically. Results are then bit-identical regardless of consumer
        # compile flags or wasm runtime FMA support. We're a numerical-stack
        # shim - leaning toward determinism over a small speed win.
        -ffp-contract=off
        -fno-math-errno     # match musl behavior. We don't have errno anyway
        -fno-trapping-math  # match wasi-libc; redundant on wasm but harmless

        # Warning suppressions for vendored musl code (mirrors wasi-libc).
        -Wno-bitwise-op-parentheses
        -Wno-dangling-else
        -Wno-ignored-attributes
        -Wno-ignored-pragmas
        -Wno-logical-op-parentheses
        -Wno-macro-redefined  # clang's <float.h> defines NAN/INFINITY ahead of musl's <math.h>
        -Wno-missing-braces
        -Wno-parentheses
        -Wno-shift-op-parentheses
        -Wno-sign-compare
        -Wno-string-plus-int
        -Wno-unknown-pragmas
        -Wno-unused-but-set-variable
        -Wno-unused-function
        -Wno-unused-parameter
        -Wno-unused-variable
    )
endfunction()

wasm_cxx_shim_libm_setup(wasm-cxx-shim-libm)

# ---- install ----
# Consumers `find_package(wasm-cxx-shim COMPONENTS libm)` and link
# wasm-cxx-shim::libm. Per-component include subdir keeps libm
# self-sufficient; both libm and libc ship a `bits/alltypes.h` (same
# content) so each is independently usable.
target_include_directories(wasm-cxx-shim-libm INTERFACE
    $<INSTALL_INTERFACE:include/wasm-cxx-shim/libm>
)

# GNUInstallDirs included at top-level; CMAKE_INSTALL_* vars inherited.

install(TARGETS wasm-cxx-shim-libm
    EXPORT wasm-cxx-shim-libm-targets
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
)

install(DIRECTORY include/
    DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/wasm-cxx-shim/libm
    FILES_MATCHING PATTERN "*.h"
)

install(EXPORT wasm-cxx-shim-libm-targets
    NAMESPACE   wasm-cxx-shim::
    DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/wasm-cxx-shim
)
