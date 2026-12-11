# libm correctness probes

Sanity-level correctness tests for every libm function the shim
ships, and for the test-only `pow`, `tanh` and `expm1`. Not
IEEE-precision conformance: these check that `acos(-1)` is pi,
`pow(2,10)=1024`, `fmod(7.5,2)=1.5`, etc. against fixed-eps
tolerances.

The point isn't bit-exactness across LLVM versions; it's catching
the failure modes the no-imports check doesn't:

- A libm vendor bump (e.g., a wasi-libc rev) silently changes a
  function's behavior.
- A compile-flag change (`-fno-math-errno`, `-fno-trapping-math`,
  `-ffp-contract=off`) introduces a regression in something we
  didn't intend to touch.
- A function silently disappears from the archive (the test
  wouldn't link, surfacing the loss).

Coverage: 11 tests, exercising the 10 functions the shipped libm
defines (acos, fmax, fmin, fmod, frexp, ldexp, nextafter, remquo,
round, scalbn: what manifold's library code calls at the tested pins)
and the 3 that [`test/test-libm/`](../test-libm/) builds for the tests
only (pow, tanh, expm1). Every call goes through a volatile function
pointer, so clang cannot fold it to a constant and skip the archive.
The cases reach the edge cases a libm could get wrong: NaN and signed
zero in `fmax`/`fmin`, the quotient's sign in `remquo`, subnormal and
overflowing exponents in `scalbn`/`ldexp`, and each of `acos`'s
branches.

A third test, `libm_shipped_symbols`, runs `llvm-nm` on the shipped
libm archive and checks that it defines exactly those 10 functions, by
name, so a test-only function cannot drift back into it and a shipped
one cannot go missing.

## Tolerances

- **1e-12** default: tight enough to catch real regressions, loose
  enough that minor accuracy variations across LLVM versions don't
  trip.
- **1e-15** for `acos`, `tanh` and `expm1` cases whose expected
  values are written out to full precision.
- Exact comparison where the result is exact (`fmod`, `frexp`,
  `nextafter`, `round`, special values). The signed-zero `fmin`/`fmax`
  checks test musl's choice, which C only recommends.
- **`& 0x7`** for `remquo`'s quotient: C11 §7.12.10.3 only requires
  the low ≥3 bits of `*quo` to match the integral quotient. musl
  returns the full quotient; a different libm could legally fold.
  The mask keeps the test vendor-portable.

## How it's wired

```
libm_check.cpp  (compiled as C++ for WCS_TEST static-init)
        │
        ↓
   <wcs-test.h>     <math.h>
        │             │
        ↓             ↓
   wcs-test-harness.a   wasm-cxx-shim-test-libm.a (pow, tanh, expm1)
                        wasm-cxx-shim-libm.a      wasm-cxx-shim-libc.a
                            │
                            ↓
                    libm-check.wasm  →  node run.mjs
```

No libc++ involvement: `-nostdinc++` keeps libcxx out of the link;
the test source uses only `<math.h>` + `<wcs-test.h>`. Same shape as
the harness self-test, just exercising libm instead of harness
primitives.

## Files

- `libm_check.cpp` — the test source (C++, WCS_TEST registry).
- `check-shipped-symbols.sh` - the `libm_shipped_symbols` check.
- `CMakeLists.txt` — compile + link + ctest entries
  (`libm_check_imports_check`, `libm_check_run`,
  `libm_shipped_symbols`).

## Expected output

```
wasm-test-harness: starting...
[   1/  11] LibM.acos ... ok
[   2/  11] LibM.pow ... ok
...
[  11/  11] LibM.remquo ... ok
wasm-test-harness: 11 passed, 0 failed, 11 total
```
