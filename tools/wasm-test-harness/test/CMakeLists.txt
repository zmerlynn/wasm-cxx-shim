# tools/wasm-test-harness/test — self-test for the harness itself.
#
# Builds a tiny wasm from self_test.cpp (C-flavored C++, no libc++)
# against the harness library + libc and runs it under a custom Node
# runner that asserts the harness's pass/fail counts and specific log
# output (assertion counts within a test, REQUIRE's early return).
# The test deliberately includes failing assertions.
#
# Also checks that the generic runner rejects a wasm with no registered
# tests, and checks the gtest adapter (gtest_adapter_check.cpp, below).

set(_self_obj  "${CMAKE_CURRENT_BINARY_DIR}/harness-self-test.cpp.obj")
set(_self_wasm "${CMAKE_CURRENT_BINARY_DIR}/harness-self-test.wasm")

# C++ rather than C: WCS_TEST's static-initializer registration needs
# C++ dynamic initialization. -nostdinc++ means we don't pull libc++
# (the test source includes only <wcs-test.h>).
add_custom_command(
    OUTPUT  ${_self_obj}
    COMMAND ${CMAKE_CXX_COMPILER}
        --target=wasm32-unknown-unknown
        -std=c++17 -Os -fno-exceptions -fno-rtti -nostdlib -nostdinc++
        -isystem ${CMAKE_SOURCE_DIR}/tools/wasm-test-harness/include
        -isystem ${CMAKE_SOURCE_DIR}/libc/include
        -c ${CMAKE_CURRENT_SOURCE_DIR}/self_test.cpp
        -o ${_self_obj}
        -MD -MF ${_self_obj}.d
    DEPFILE ${_self_obj}.d
    DEPENDS self_test.cpp
            wasm-cxx-shim-test-harness    # for the include header
    COMMENT "harness self-test: compiling self_test.cpp"
    VERBATIM
)

add_custom_command(
    OUTPUT  ${_self_wasm}
    COMMAND ${WASM_CXX_SHIM_WASM_LD}
        --no-entry
        --export=wcs_run_tests
        --export=wcs_log_buffer
        --export=wcs_log_size
        ${_self_obj}
        $<TARGET_FILE:wasm-cxx-shim-test-harness>
        $<TARGET_FILE:wasm-cxx-shim-libc>
        -o ${_self_wasm}
    DEPENDS ${_self_obj}
            wasm-cxx-shim-test-harness
            wasm-cxx-shim-libc
    COMMENT "harness self-test: linking harness-self-test.wasm"
    VERBATIM
)

add_custom_target(wasm-cxx-shim-test-harness-self-test ALL
    DEPENDS ${_self_wasm}
)

add_test(NAME wasm_test_harness_self_test
    COMMAND ${NODE_EXECUTABLE}
        ${CMAKE_CURRENT_SOURCE_DIR}/run.mjs
        ${_self_wasm}
)

# ---- zero registered tests ----
#
# The harness and libc with no test object: wcs_run_tests() runs and
# logs a valid "0 passed, 0 failed, 0 total" summary. The generic
# runner must reject that, since it is what a lost static initializer
# or a test object left out of the link produces.
set(_zero_wasm "${CMAKE_CURRENT_BINARY_DIR}/harness-zero-tests.wasm")
add_custom_command(
    OUTPUT  ${_zero_wasm}
    COMMAND ${WASM_CXX_SHIM_WASM_LD}
        --no-entry
        --export=wcs_run_tests
        --export=wcs_log_buffer
        --export=wcs_log_size
        $<TARGET_FILE:wasm-cxx-shim-test-harness>
        $<TARGET_FILE:wasm-cxx-shim-libc>
        -o ${_zero_wasm}
    DEPENDS wasm-cxx-shim-test-harness
            wasm-cxx-shim-libc
    COMMENT "harness self-test: linking harness-zero-tests.wasm"
    VERBATIM
)
add_custom_target(harness-zero-tests ALL DEPENDS ${_zero_wasm})

add_test(NAME harness_zero_tests_fails
    COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/expect-no-tests-fails.sh
        ${NODE_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tools/wasm-test-harness/run.mjs
        ${_zero_wasm}
)

# ---- gtest adapter check ----
#
# The adapter with the include chain test/manifold-tests compiles it
# with, without manifold or its -DMANIFOLD_* defines. Every FailAdapter test in gtest_adapter_check.cpp must fail
# and every other test must pass, checked by name. The adapter includes
# <iostream>, so this compile needs libc++'s headers, the __config_site
# override and test/manifold-tests/include's <iostream> stand-in.
set(_adapter_obj  "${CMAKE_CURRENT_BINARY_DIR}/gtest_adapter_check.cpp.obj")
set(_adapter_wasm "${CMAKE_CURRENT_BINARY_DIR}/gtest-adapter-check.wasm")
add_custom_command(
    OUTPUT  ${_adapter_obj}
    COMMAND ${CMAKE_CXX_COMPILER}
        --target=wasm32-unknown-unknown
        -std=c++17 -Os -fno-exceptions -fno-rtti -nostdlib -nostdinc++
        -isystem ${CMAKE_SOURCE_DIR}/test/smoke/include
        -isystem ${CMAKE_SOURCE_DIR}/test/manifold-tests/include
        -isystem ${CMAKE_SOURCE_DIR}/tools/wasm-test-harness/adapters/gtest
        -isystem ${CMAKE_SOURCE_DIR}/tools/wasm-test-harness/include
        -isystem ${WASM_CXX_SHIM_LIBCXX_HEADERS}
        -isystem ${CMAKE_SOURCE_DIR}/libm/include
        -isystem ${CMAKE_SOURCE_DIR}/libc/include
        -c ${CMAKE_CURRENT_SOURCE_DIR}/gtest_adapter_check.cpp
        -o ${_adapter_obj}
        -MD -MF ${_adapter_obj}.d
    DEPFILE ${_adapter_obj}.d
    DEPENDS gtest_adapter_check.cpp
    COMMENT "harness self-test: compiling gtest_adapter_check.cpp"
    VERBATIM
)
add_custom_command(
    OUTPUT  ${_adapter_wasm}
    COMMAND ${WASM_CXX_SHIM_WASM_LD}
        --no-entry
        --export=wcs_run_tests
        --export=wcs_log_buffer
        --export=wcs_log_size
        ${_adapter_obj}
        $<TARGET_FILE:wasm-cxx-shim-test-harness>
        $<TARGET_FILE:wasm-cxx-shim-libc>
        -o ${_adapter_wasm}
    DEPENDS ${_adapter_obj}
            wasm-cxx-shim-test-harness
            wasm-cxx-shim-libc
    COMMENT "harness self-test: linking gtest-adapter-check.wasm"
    VERBATIM
)
add_custom_target(gtest-adapter-check ALL DEPENDS ${_adapter_wasm})

add_test(NAME gtest_adapter_check
    COMMAND ${NODE_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tools/wasm-test-harness/run.mjs
        --expect-fail-suite=FailAdapter
        ${_adapter_wasm}
)
