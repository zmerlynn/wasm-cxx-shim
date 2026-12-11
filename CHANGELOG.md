# Changelog

All notable changes to wasm-cxx-shim are documented here.

The shim follows [semantic versioning](https://semver.org/), with the
caveat that for the v0.x series symbol additions are minor bumps and
breaking changes are also minor (we're explicitly volatile until v1.0).

## Tested upstream combinations

The shim's `wasm_cxx_shim_add_manifold()` helper bundles a known-good
pin of manifold + Clipper2 with the carry-patches that make them link
on `wasm32-unknown-unknown`. Each tagged shim release verifies the
combination in CI:

| Shim version          | manifold                                      | Clipper2                                     | Patches shipped       |
|-----------------------|-----------------------------------------------|----------------------------------------------|-----------------------|
| v0.8.0                | `2cac6b03` (master, pre-4.0; no Clipper2)     | none (manifold master dropped it)            | 0                     |
| v0.7.0                | `74493803` (master, pre-4.0; no Clipper2)     | none (manifold master dropped it)            | 0                     |
| v0.6.0                | `46e5d2c9` (master, pre-4.0; no Clipper2)     | none (manifold master dropped it)            | 0                     |
| v0.5.0                | `v3.5.0` (also verified against `v3.5.2`)     | inherits manifold's pin                      | 0                     |
| v0.4.0                | `3ce9622b` (master, includes elalish/manifold#1690) | inherits manifold's pin (manifold owns the FetchContent_Declare) | 0                     |
| v0.4.0-alpha.1        | `5f95a3ac` (master + vendored elalish/manifold#1690) | inherits manifold's pin (manifold owns the FetchContent_Declare) | 1 (verbatim diff of #1690) |
| v0.3.0                | `v3.4.1`                                      | `46f639177fe418f9689e8ddb74f08a870c71f5b4`   | 0001 + 0002 + 0003    |
| v0.2.0                | `v3.4.1`                                      | `46f639177fe418f9689e8ddb74f08a870c71f5b4`   | 0001 + 0002 + 0003 (carried in `test/manifold-link/patches/`; helper not yet present) |

Consumers calling `wasm_cxx_shim_add_manifold()` (introduced in v0.3.0)
with no arguments get the row matching their installed shim version.
Pinning to other refs is supported via `MANIFOLD_GIT_TAG` /
`EXTRA_MANIFOLD_PATCHES` parameters; see
`cmake/WasmCxxShimManifold.cmake`.

When upstream PRs land for the carry-patches, the corresponding patch
drops from a future shim release and the table notes the upstream
version where the macro guard appears natively.

---

## Unreleased

**Breaking.** The shim now ships only what manifold at the default pin
and `v4.0.0` needs. A consumer that relied on the removed libm
functions, libc declarations or C++ runtime stubs (see Removed) has to
bring its own, and manifold 3.x pins need shim v0.8.0 or older.

The default pin stays `2cac6b03`, which CI builds and tests. The full
suite with manifold on was also run locally, not in CI, at `v4.0.0`,
the pin manifold3d-sys builds.

### Added

- `test/test-libm/`: `pow`, `tanh` and the `expm1` it calls, with
  their helpers, from the same wasi-libc commit as `libm/`, for
  manifold's tests (`tanh` for v4.0.0's `sdf_test.cpp`). Not shipped
  or installed. `test/manifold-tests/libm_from_manifold_math.cpp`
  defines the tests' `sin`, `cos`, `tan`, `asin` and `atan2` on top of
  `manifold::math`.
- `libm_shipped_symbols`: checks by name that the shipped libm defines
  exactly its 10 functions.
- gtest adapter: `EXPECT_STREQ`, for manifold v4.0.0's
  `manifoldc_test.cpp`. Two null pointers compare equal, as in
  GoogleTest.
- `gtest_adapter_check`: each gtest adapter macro gets a `PassAdapter`
  test that must pass and a `FailAdapter` test that must fail, checked
  by name with `run.mjs --expect-fail-suite=FailAdapter`. manifold's
  own tests only showed that passing assertions pass. Runs with the
  shim's own tests, no manifold needed.
- `harness_zero_tests_fails`: `run.mjs` must reject a wasm that links
  the harness but registers no tests.
- `malloc-check`: grows linear memory behind malloc's back between
  mallocs and reallocs, the way Rust's `System` allocator does in the
  same module, and checks that no allocation overlaps the foreign
  pages, that their contents survive, and that the heap keeps growing
  above them. The libc README says why that works and what it costs.
- `smoke_O0_imports_check` / `smoke_O0_run`: the smoke test also builds
  at `-O0`, linking `test/manifold-link/libcxx-extras.cpp` compiled at
  `-O0`. libc++ keeps branches there that `-Os` folds away, so a Debug
  consumer references more of the runtime. `smoke.cpp` gains a
  `std::bind` over `_1`, `_2` and `_3` (expected total 114) and calls
  `sqrt` and `fmod` on volatile arguments, so neither folds to a
  constant.
- `test/manifold-link/libcxx-extras.cpp`: `std::placeholders::_1` to
  `_3`. A Debug build of manifold's C bindings references them through
  `std::bind`.
- `negative_link_compile_failure_fails`: `expect-link-failure.sh` must
  fail, and say so, when its source does not compile.
- `libm-check`: `expm1` cases, tanh's branch below `0x1p-1022`, each
  of `acos`'s branches, `pow` with fractional exponents, and the edge
  cases a libm could get wrong in `fmax`/`fmin` (NaN, signed zero),
  `remquo` (the quotient's sign) and `scalbn`/`ldexp` (subnormal and
  overflowing exponents). Every call goes through a volatile function
  pointer, so none folds to a constant.
- `wasm_cxx_shim_add_manifold()` documents `FETCHCONTENT_SOURCE_DIR_MANIFOLD`
  for building a local manifold tree. FetchContent already honored it.

### Changed

- The manifold-link and manifold-tests size budgets are not registered
  in Debug builds. They are set from a MinSizeRel build, which an
  unoptimized manifold far exceeds.
- `wasm_cxx_shim_add_manifold()` clears
  `CMAKE_CXX_IMPLICIT_INCLUDE_DIRECTORIES` in its own scope. With
  `CMAKE_EXPORT_COMPILE_COMMANDS` on, manifold copies that list into
  `CMAKE_CXX_STANDARD_INCLUDE_DIRECTORIES`, which put clang's resource
  dir ahead of libc++ and broke `<cstddef>` for a consumer with compile
  commands on. The top-level CMakeLists and the toolchain file no longer
  clear it for every target.
- `wasm_cxx_shim_add_manifold()` sets `BUILD_SHARED_LIBS` off for
  manifold, which silences CMake's warnings about SHARED libraries, and
  no longer passes `-DMANIFOLD_PAR=-1`: manifold defines it itself when
  `MANIFOLD_PAR` is off.
- The configure fails on a clang older than 20, since `__config_site`
  uses LLVM 20's numeric `_LIBCPP_HAS_*` macros. The toolchain file no
  longer probes LLVM 18 and 19.
- With tests on, `node` and `wasm-objdump` are required at configure
  time. A missing one used to drop the tests that need it, so ctest
  could pass with every zero-import check gone.

- `run.mjs` passes only if at least one test ran, its per-test parse
  agrees with the summary and with `wcs_run_tests()`, and every test
  passed. It used to pass any wasm whose `wcs_run_tests()` returned 0,
  including one with no registered tests.
- `WASM_CXX_SHIM_LIBCXX_HEADERS` reaches every test compile. The
  top-level CMakeLists looks the headers up once. Only the smoke test
  honored the variable before, so setting it built manifold against a
  different libc++.
- Test objects compiled with `add_custom_command` write depfiles, so
  editing a header rebuilds them.
- The `wasm32` test preset fails when it finds no tests.

### Removed

- **manifold 3.x support.** `wasm_cxx_shim_add_manifold()` no longer
  sets Clipper2's options, `MANIFOLD_EXCEPTIONS`, `MANIFOLD_EXPORT` or
  `-DCLIPPER2_MAX_DECIMAL_PRECISION=8`, and the test links no longer
  pick up a `Clipper2` target. None of these exist at the default pin
  or `v4.0.0`. A 3.x pin would not link against the trimmed libm
  anyway: measured at v3.5.0, manifold and the Clipper2 it fetches
  need `ilogb`, `pow`, `sin`, `cos` and `atan2`. Use shim v0.8.0 or
  older for 3.x.
- The size budgets on the smoke, libm-check and harness self-test
  wasms. They measure test programs, nothing a consumer ships, and
  libm-check sat at 98% of its budget. The manifold-link probe and
  manifold-tests budgets stay.
- `harness_self_test_imports_check`, which checked the same libc and
  harness archives as `libm_check_imports_check`.
- `libcxx`: `__cxa_throw`, `__cxa_throw_bad_array_new_length`,
  `std::exception`'s key functions (`exception.cpp`, with
  `std::bad_exception`), `operator new[]` and every `operator delete[]`.
  Nothing in manifold, its C bindings or tests, at the default pin or
  v4.0.0, in Release or Debug, references them. With `-fno-exceptions`
  libc++'s throw helpers call `__libcpp_verbose_abort`. **A consumer
  that throws now fails to link instead of trapping at run time.**
- `test/manifold-link/libcxx-extras.cpp`: `std::bad_weak_ptr`'s key
  functions and `std::__throw_bad_alloc`. Nothing references them, and
  `bad_weak_ptr`'s destructor was the only reference to
  `std::exception`'s. A consumer's own copy of the old file still
  links, since nothing uses `bad_weak_ptr` and wasm-ld drops its
  destructor with the now-undefined `std::exception::~exception()`
  reference. Drop them when re-syncing the copy.
- `libm` ships only the functions manifold's library code calls at
  the default pin and v4.0.0: `fmax`, `fmin`, `fmod`, `frexp`,
  `ldexp`, `nextafter`, `remquo`, `round`, `scalbn` and `acos` (10
  `.c` files, down from 45). **Gone: `sin`, `cos`, `tan`, `asin`,
  `atan`, `atan2`, `pow`, `exp`, `log`, `log2`, `log10`, `hypot`,
  `fma`, `ilogb`, and `sqrt`, `fabs`, `ceil`, `floor`, `trunc`,
  `copysign` as library symbols** (clang compiles calls to the last
  six to wasm instructions). A consumer calling the others needs them
  from elsewhere. `acos` leaves once the default pin includes
  elalish/manifold#2241 and manifold3d-sys's pin moves past it.
- `libc` headers trimmed to what this libc implements and what
  manifold, its C bindings, its tests and libc++'s headers need to
  compile. `stdlib.h` keeps the allocator, `abort`, `abs` and
  `ldiv`/`lldiv` with their types. `stdio.h` keeps `FILE`, the three
  streams, `EOF`, `fprintf`, `vfprintf`, `printf` and `remove`.
  `time.h` keeps `time_t`. `bits/alltypes.h` (libc and libm copies)
  keeps `size_t`, `FILE`, `__isoc_va_list`, `float_t`, `double_t` and
  `mbstate_t`. **Code that called an unimplemented function the old
  headers declared (`fopen`, `system`, ...) now fails to compile
  rather than to link.**
- `libc/include/alloca.h` and `libc/include/wchar.h`. Nothing includes
  them: with wide characters off, libc++ gets `mbstate_t` from
  `bits/alltypes.h`.
- `test/smoke/include/__assertion_handler`. With hardening mode NONE no
  assertion reaches a handler, and libc++ ships its own header.
- `test/manifold-link/include/memory` keeps only `atomic_load` and
  `atomic_store` for `shared_ptr`, the two manifold calls. The
  `_explicit`, exchange, compare-exchange and `is_lock_free` stubs had
  no caller.
- `test/manifold-link/libcxx-extras.cpp`: `std::align` and
  `std::__throw_system_error`. Neither is referenced by manifold at the
  default pin or v4.0.0, in Release or Debug. manifold uses no
  `unique_lock`.

### Fixed

- `LICENSE` ended with two lines of stray tool output after the MIT
  text.
- License inventory: `LICENSES/LICENSE-llvm` (libc++'s `LICENSE.TXT` at
  `llvmorg-20.1.8`) covers `__config_site` and the libc++-derived parts
  of `libcxx-extras.cpp`. `LICENSE-dlmalloc` has the full CC0 1.0 text.
  The musl row lists `math.h` and the musl-derived `features.h` and
  `bits/alltypes.h`, and leaves out the shim's own `endian.h`.
  `dlmalloc.c` and `sbrk.c` say that wasi-libc offers them under
  Apache-2.0 WITH LLVM-exception, Apache-2.0 or MIT, and that the shim
  uses MIT.
- Provenance: the links to pca006132's experiment named a comment id
  that does not exist (the post is 11318698). Source links name the
  commits the files match (wasi-libc `41edcb99` for libc, `4ec32c50`
  for libm, musl `5122f9f3` for the libc headers, `llvmorg-20.1.8` for
  libc++) instead of moving branches. `malloc.c` and the musl sources
  are described as wasi-libc's copies, and `math.h` as carrying a
  wasi-libc block that upstream musl lacks.
- `sbrk.c` said a negative increment is never called. dlmalloc's
  `sys_alloc` calls it to give back a partial segment, and it traps.
- `expect-link-failure.sh` exited 0 when its source failed to compile,
  so a typo or header drift passed `negative_link_unimplemented`
  without the link ever running.
- The toolchain file's missing-`wasm-ld` message expanded an unset
  variable and suggested `brew install lld@`.
- `scripts/fetch-libm-sources.sh` finds the shim root from its own
  location instead of `git rev-parse`, so it works outside a git
  checkout.
- Configuring with tests on and one of `WASM_CXX_SHIM_BUILD_LIBC`,
  `_LIBM` or `_LIBCXX` off failed with generator-expression errors from
  the test directories. It now stops with a message saying the tests
  need all three components.
- `__config_site` called hardening mode 2 "extensive". In LLVM 20 and
  21 it is `_LIBCPP_HARDENING_MODE_NONE`, libc++'s default.
- `test/manifold-tests` docs no longer say manifold vendors GoogleTest,
  and give current reasons for skipping `manifold_test.cpp` and
  `context_test.cpp`.

## v0.8.0 - abort, nextafter and a discarding fprintf (manifold 2cac6b03) (2026-11-28)

Moves the tested pin to manifold master `2cac6b03`. Since `74493803`
manifold calls `std::abort()` when a `Vec` allocation fails
(elalish/manifold#2005), prints to `stderr` before aborting on a short
C API options struct, and uses `nextafter` to count revolve divisions.
Its tests also use `EXPECT_NO_THROW`, a death test, and threads that
wait on a flag.

### Added

- `libc`: `abort()`, as a wasm trap (`__builtin_trap()`), like
  `__libcpp_verbose_abort` and `__cxa_throw` in `libcxx`.
- `libc`: `stdin`, `stdout` and `stderr`, and `fprintf` / `vfprintf`
  that drop their output and return 0. The rest of stdio still fails to
  link.
- `libm`: `nextafter`, vendored from wasi-libc's musl tree like the
  rest, with a `libm-check` test. 45 `.c` files now.
- gtest adapter: `EXPECT_NO_THROW` / `ASSERT_NO_THROW` run the
  statement. `EXPECT_DEATH` / `ASSERT_DEATH` and `GTEST_FLAG_SET` are
  no-ops, so a death test passes without testing anything.

### Changed

- Default `MANIFOLD_GIT_TAG` moved to manifold master `2cac6b03`.
- `test/manifold-tests` `<thread>` stand-in: runs each function in
  `join()` (or `detach()`, or the destructor) instead of the
  constructor, so threads that wait on a flag the test sets afterwards
  do not spin forever. Adds a no-op `std::this_thread::yield()`.

## v0.7.0 - drop the fake steady_clock (manifold 74493803) (2026-11-16)

Moves the tested pin to manifold master `74493803`, which includes
elalish/manifold#1963: boolean2's phase timing now compiles only under
`MANIFOLD_DEBUG` / `MANIFOLD_TIMING`, so manifold no longer names
`steady_clock` in a default build.

### Removed

- `test/manifold-link/libcxx-extras.cpp`: the fake `steady_clock::now()`.
- `test/smoke/include/__config_site`: `_LIBCPP_HAS_MONOTONIC_CLOCK` is
  back to 0, as before v0.6.0.

### Changed

- Default `MANIFOLD_GIT_TAG` moved to manifold master `74493803`.

### Upgrading

Consumers who copied `__config_site` or `libcxx-extras.cpp` and still
build manifold at `46e5d2c9` (or anything before #1963) must keep the
v0.6.0 copies: those pins name `steady_clock` unconditionally and fail
to compile with the monotonic clock off.

## v0.6.0 - manifold master (46e5d2c9) catch-up (2026-11-16)

Catches up to manifold master at `46e5d2c9` (pre-4.0). Upstream replaced
Clipper2 with its own 2D boolean engine ("boolean2") and changed its C
API to return handles instead of taking caller-allocated memory. Two
libm functions and two libc++ source-file pieces were missing.

### Added

- `libm`: `frexp` (boolean2) and `fmod` (manifold's own tests), vendored
  from wasi-libc's musl tree like the rest. 44 `.c` files now. Their
  `libm-check` tests call through volatile function pointers, so clang
  cannot fold them away, and cover signed zero, subnormals, infinity
  and NaN.
- `test/manifold-link/libcxx-extras.cpp`:
  - a FAKE `steady_clock::now()` that advances one nanosecond per call.
    boolean2's timing diagnostics name the clock; they are off by
    default and the readings mean nothing.
  - `std::__throw_system_error` as a trap. libc++'s `unique_lock`, which
    the `<mutex>` stub now reuses, calls it on misuse.
  - an adapted port of libc++'s `src/memory_resource.cpp`: the default
    resources and an `unsynchronized_pool_resource` with upstream's
    `pool_options` handling that serves every request from its adhoc
    pool. Unlike upstream, it traps instead of wrapping on a request
    too large to round up. `synchronized_pool_resource` and
    `monotonic_buffer_resource` are not provided and fail to link.
- `test/manifold-tests/include/`: test-only stand-ins for `<thread>`
  (runs each function in the constructor; the one upstream concurrency
  test this enables therefore runs serially and cannot catch a race)
  and `<iostream>` (discarding `cerr` / `cout` / `clog` / `endl` when
  libc++'s localization is off).
- gtest adapter: assertions accept a streamed message
  (`EXPECT_NEAR(a, b, eps) << "context"`), manipulators included, and
  evaluate each operand once, as real GoogleTest's do. It includes
  `<iostream>` as real gtest.h does. `SCOPED_TRACE` is a no-op.

### Changed

- Default `MANIFOLD_GIT_TAG` moved to manifold master `46e5d2c9`.
  A 3.x tag still works as an override: the helper keeps its harmless
  `CLIPPER2_*` options and the test links pick up `Clipper2` only when
  that target exists. `probe.c` uses the new handle-returning C API,
  so it would need the 3.x form with a 3.x pin.
- `libcxx`: aligned `operator new` rounds the size up to a multiple of
  the alignment before calling `aligned_alloc`, as C11 requires, and
  traps on overflow. The bundled dlmalloc did not need it; a stricter
  replacement libc would.
- gtest adapter: `EXPECT_NEAR` / `ASSERT_NEAR` now pass at exactly
  `|a - b| == eps`, as GoogleTest's do. The old harness macro was strict.
- `test/smoke/include/__config_site`: `_LIBCPP_HAS_MONOTONIC_CLOCK` is
  now 1, which declares `steady_clock` (and `high_resolution_clock`).
  Nothing reads a real clock and `clock_gettime` stays unimplemented.
- `test/manifold-link/include/mutex`: takes `lock_guard`,
  `unique_lock` and the lock tags from libc++'s `<__mutex/*.h>`
  (present under these names in LLVM 18-21) instead of redefining
  them. Those headers are not gated on threads, and boolean2 pulls in
  `<memory_resource>`, which includes them, so the old copies collided.
- `negative-link`: checks each of the nine out-of-scope functions by
  name, so implementing one of them (say `clock_gettime`) fails the
  test even while the others stay undefined.
- `scripts/fetch-libm-sources.sh` defaults to the wasi-libc commit the
  tree was vendored from (`4ec32c50`), recorded in `libm/README.md`,
  instead of `main`.
- Inner manifold-tests count: 121 to 225, from upstream's new tests in
  the same six files. Sizes: `manifold-link-probe.wasm` 392 KB to
  405 KB, `manifold-tests.wasm` 1.16 MB to 1.37 MB, both inside their
  budgets (the latter with ~7% headroom left).

### Earlier on main (the v3.5.2 pin, never released on its own)

- Default `MANIFOLD_GIT_TAG` bumped from `v3.5.0` to `v3.5.2`. No
  version bump: `libc`, `libm`, and `libcxx` are untouched, so v0.5.0
  as tagged also builds against `v3.5.2` — point `MANIFOLD_GIT_TAG` at
  it and you get the same result. v3.5.0's `ExecutionContext`
  groundwork (the `assert.h` and atomic-`shared_ptr` gaps closed in
  v0.5.0) already covered the symbol surface the two upstream patch
  releases build on — nothing new was missing.
- Inner manifold-tests count: 120 → 121. The addition is
  `CBIND.execution_context_factories`, covering the new
  `manifold_execution_context_{of_meshgl,level_set,smooth}` C entry
  points. Upstream also added
  `Boolean.ConcurrentSharedNodeOriginalIDStable` and
  `Boolean.ConcurrentSharedOpNodeOriginalIDStable`, both inside
  `#if MANIFOLD_PAR == 1` and so absent from the serial build.
- `manifold-tests.wasm` and `manifold-link-probe.wasm` sizes are flat
  (1.16 MB / 392 KB); both budgets unchanged.
- Doc-staleness sweep: README's helper description still described the
  three carry-patches dropped back in v0.4.0, and `docs/plan.md` still
  had the v0.5.0 phase marked in-flight.

### Notes for downstream consumers

- Upstream's new `test/context_test.cpp` (56 tests, most of them
  `MANIFOLD_PAR == 1`-gated) is not in the inner test list: it
  includes `<thread>` and `<chrono>` at file scope, neither of which
  the libcxx subset ships. Adding it means two more stub headers for
  a handful of serial-build tests.

## v0.5.0 — manifold v3.5.0 catch-up (2026-05-23)

Bumps the manifold pin to `v3.5.0` (the upstream release, 20 commits
past v0.4.0's pin). Two symbol gaps surfaced and were closed; no
carry-patches were reintroduced.

### Added

- `libc/include/assert.h` — minimal freestanding implementation
  (`__builtin_trap()` on failure, `static_assert` → `_Static_assert`
  for C). Surfaced by manifold v3.5.0's new `disjoint_sets.h` which
  includes `<cassert>`; libc++'s `<cassert>` falls through to
  `<assert.h>` via `__has_include`, and the shim previously didn't
  ship one. Generally useful — not manifold-specific.
- `test/manifold-link/include/memory` — `#include_next <memory>` +
  stubs for the `std::atomic_load/store/exchange/is_lock_free(shared_ptr*)`
  free function family. libc++ gates these behind
  `#if _LIBCPP_HAS_THREADS` (which `__config_site` sets to 0).
  Manifold v3.5.0 attaches `ExecutionContext` to `Manifold` via
  `std::shared_ptr<ExecutionContext> ctx_` and accesses it with
  these atomic-for-shared_ptr free functions; without the stubs,
  the compile fails with "no matching function for call to
  atomic_load". Same pattern as the existing `<mutex>` stub:
  single-threaded freestanding code is correct without atomicity.

### Changed

- Default `MANIFOLD_GIT_TAG` bumped from `3ce9622b` to `v3.5.0`.
- Inner manifold-tests count: 121 → 120. The dropped test is
  `Smooth.SineSurface`, removed upstream in v3.5.0
  (`git diff 3ce9622b..v3.5.0 -- test/smooth_test.cpp`). Not
  consumer-facing churn.
- `manifold-tests.wasm` size: 1.07 MB → 1.16 MB (still under the
  1.40 MB budget; growth is the new ExecutionContext infrastructure).
- `manifold-link-probe.wasm` size: 339 KB → 391 KB (under the
  450 KB budget; same cause).

### Notes for downstream consumers

- Callers using `wasm_cxx_shim_add_manifold()` with defaults will be
  on `v3.5.0` automatically. Override with `MANIFOLD_GIT_TAG <ref>`
  if you need to stay on a v3.4.x pin.
- The `<memory>` stub at `test/manifold-link/include/memory` is
  consumer-copyable (alongside the existing `<mutex>` stub) for
  out-of-tree integrations. The upstream-friendly fix is a
  `MANIFOLD_NO_THREADS` flag on manifold that gates the
  atomic_*(&ctx_) usage; until then, the stub.

## v0.4.0 — manifold #1690 merged upstream, carry-patch dropped (2026-05-04)

Manifold's `MANIFOLD_NO_IOSTREAM` build option is now upstream
(merged in [elalish/manifold#1690][pr1690]). The shim drops its
single carry-patch entirely and bumps the manifold pin to a master
commit past the merge. From here, the helper is just a thin wrapper
that sets `MANIFOLD_NO_IOSTREAM=ON` and lets manifold's own option
chain propagate the macros.

[pr1690]: https://github.com/elalish/manifold/pull/1690

### Removed

- `cmake/manifold-patches/0001-manifold-no-iostream.patch` and the
  whole `cmake/manifold-patches/` directory. The vendored #1690 diff
  is no longer needed; manifold owns the option upstream.
- `SKIP_BUILTIN_PATCHES` argument from
  `wasm_cxx_shim_add_manifold()`. There are no builtin patches to
  skip. Callers that were passing it can drop the argument; callers
  using `EXTRA_MANIFOLD_PATCHES` continue to work unchanged.
- The `install(DIRECTORY .../manifold-patches ...)` rule (the
  directory no longer exists).

### Changed

- Default `MANIFOLD_GIT_TAG` bumped to `3ce9622b` (upstream master
  HEAD at release time, includes #1690 + one downstream commit).
- Helper smoke test updated for the new file layout.

## v0.4.0-alpha.1 — manifold pin bump + #1690 carry-patch (2026-05-03)

Pre-release. Pins manifold to a current upstream master commit and
folds the three shim-side iostream patches into a single vendored
diff of [elalish/manifold#1690][pr1690] (the upstream PR that adds
`MANIFOLD_NO_IOSTREAM` natively). Once #1690 lands and the shim's
manifold pin moves past it, the carry-patch drops entirely and a
v0.4.0 (non-alpha) release follows.

[pr1690]: https://github.com/elalish/manifold/pull/1690

### Added

- `cmake/manifold-patches/0001-manifold-no-iostream.patch` — verbatim
  diff of #1690 against the pinned upstream manifold commit. Replaces
  the three previously-shipped patches.
- Six additional manifold test files now run on the shim:
  `boolean_complex_test`, `manifoldc_test`, `smooth_test` (plus the
  existing `boolean_test`, `cross_section_test`, `sdf_test`). Total
  test count: **121** (up from 71).

### Changed

- `wasm_cxx_shim_add_manifold()`: refactored for the post-#1690
  world. Drops the Clipper2 pre-declaration, sets
  `MANIFOLD_NO_IOSTREAM=ON` as a CMake cache var, and lets manifold's
  carry-patched option chain propagate `MANIFOLD_NO_FILESYSTEM` and
  `CLIPPER2_NO_IOSTREAM` as PUBLIC compile defs.
- API: removed `CLIPPER2_GIT_TAG` and `EXTRA_CLIPPER2_PATCHES`
  parameters (manifold owns the Clipper2 declaration; shim no longer
  has a say). `MANIFOLD_GIT_TAG`, `EXTRA_MANIFOLD_PATCHES`, and
  `SKIP_BUILTIN_PATCHES` continue to work.
- Default `MANIFOLD_GIT_TAG` bumped from `v3.4.1` to a master commit
  (`5f95a3ac`) so the carry-patch applies cleanly.
- `manifold_tests_size_budget` raised from 1.10 MB to 1.40 MB to
  accommodate the expanded test set.

### Removed

- The three shim-side iostream patches
  (`0001-clipper2-strip-iostream`, `0002-manifold-ifdef-iostream`,
  `0003-manifold-test-main-ifdef-filesystem`). Replaced by the
  single vendored #1690 diff.

### Notes for downstream consumers

- This is an **alpha pre-release** pinned to a specific manifold
  commit. The carry-patch may be re-rolled if #1690 evolves in
  review (would land as alpha.2, alpha.3, etc.). The non-alpha
  v0.4.0 ships once #1690 merges.
- Consumers calling `wasm_cxx_shim_add_manifold()` without
  overrides will be on the bumped pin automatically. Override
  with `MANIFOLD_GIT_TAG <ref>` if you need to stay on the v0.3.0
  combination — pair with `EXTRA_MANIFOLD_PATCHES` to supply your
  own iostream patches in that case.

## v0.3.0 — CMake integration helper (2026-05-02)

### Added

- `cmake/WasmCxxShimManifold.cmake` — `wasm_cxx_shim_add_manifold()`
  helper that captures the high-change-rate parts of the
  manifold-on-shim integration cocktail (FetchContent pins, three
  carry-patches, manifold + Clipper2 CMake options, base compile
  flags) in one function call. Loaded automatically by
  `find_package(wasm-cxx-shim)`. Installed to
  `${LIBDIR}/cmake/wasm-cxx-shim/` alongside the integration patches.
- `cmake/manifold-patches/` — canonical home for the three
  integration patches. Previously under `test/manifold-link/patches/`;
  moved so the helper resolves them via `${CMAKE_CURRENT_LIST_DIR}/`
  uniformly across source-tree and install-tree consumption.
- `cmake/check-manifold-helper.cmake` — `cmake -P` script that loads
  the helper and asserts the API surface (command registered,
  defaults populated, shipped patches resolve). Wired as the
  `wasm_cxx_shim_helper_api_smoke` ctest entry; runs on the
  lightweight matrix too.
- Shipped `find_package(wasm-cxx-shim)` config now auto-loads the
  helper via the package's optional include — no extra `include()`
  step required at the consumer side.

### Changed

- `test/manifold-link/CMakeLists.txt` refactored to dogfood the
  helper. ~70 lines of inline FetchContent_Declare + patch commands
  + manifold options + base compile flags collapse to a single
  `wasm_cxx_shim_add_manifold()` call. The dir continues to handle
  shim-side specifics (libcxx headers detection + the `-isystem`
  chain pointing at `__config_site` / `<mutex>` stub).
- `test/consumer/external/CMakeLists.txt` now asserts the helper
  command is registered after `find_package`, end-to-end-testing
  the auto-load against the install tree.

### Notes

- **Backwards compatible with v0.2.0 consumers.** The helper is
  additive. Existing consumers that wired up the integration
  manually (manifold-csg's build.rs, the inline cocktail in older
  `test/manifold-link/CMakeLists.txt` shapes) continue to work
  byte-equivalently. Migration to the helper is opt-in.
- The helper supports overrides for arbitrary refs + custom patch
  sets: `MANIFOLD_GIT_TAG`, `CLIPPER2_GIT_TAG`,
  `EXTRA_MANIFOLD_PATCHES`, `EXTRA_CLIPPER2_PATCHES`,
  `SKIP_BUILTIN_PATCHES`. See `cmake/WasmCxxShimManifold.cmake`'s
  docstring.

## v0.2.0 — manifold integration (2026-05-02)

### Added

- Phase 7-B1: manifold v3.4.1's library + C-API link against the shim
  with zero unexpected wasm imports. `test/manifold-link/` ships a
  probe ctest entry plus the carry-patches needed for the link.
- Phase 7-B2: manifold's own GoogleTest-based tests
  (`boolean_test.cpp` + `sdf_test.cpp` + `cross_section_test.cpp`)
  run on the shim under Node — 71/71 passing. Generic
  `tools/wasm-test-harness/` mechanism (registry + log buffer +
  GoogleTest adapter) lets unmodified consumer test sources compile
  against an adapter header.
- libm correctness probes (`test/libm-check/`), negative-link gate
  (`test/negative-link/`), wasm size budgets across all shipped
  wasms.
- CI: new `manifold` job mirroring the lightweight matrix; 8 required
  status checks total.

### Changed

- `libc` adds `strlen` (musl/wasi-libc); transitively pulled by
  manifold's `std::string` use.

## v0.1.0 — first usable release (2026-05-02)

### Added

- Three independently-buildable CMake components: `libc` (dlmalloc +
  musl `mem*`), `libm` (musl/wasi-libc), `libcxx` (C++ ABI + runtime
  stubs).
- Smoke test exercising vector + unordered_map + virtual dispatch +
  libm — produces a 13.5 KB wasm with zero imports.
- Consumer test validating `find_package(wasm-cxx-shim COMPONENTS …)`
  against an installed prefix.
- CI matrix: {Ubuntu, macOS} × {LLVM 20, 21}.
