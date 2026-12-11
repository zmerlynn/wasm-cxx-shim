#!/usr/bin/env bash
# tools/wasm-test-harness/test/expect-no-tests-fails.sh <node> <run.mjs> <wasm>
#
# Runs the generic runner on a wasm that links the harness but registers
# no tests. Its log carries a valid "0 passed, 0 failed, 0 total"
# summary, so this is what a lost static initializer or an object left
# out of the link looks like. Passes only if run.mjs exits nonzero AND
# says no tests ran. A runner that exited 0 here would let such a wasm
# pass every ctest that uses it.
set -u

out=$("$1" "$2" "$3" 2>&1)
rc=$?
printf '%s\n' "${out}"
if [ "${rc}" -ne 0 ] && printf '%s\n' "${out}" | grep -q 'no tests ran'; then
    echo "harness zero-tests check: OK"
    exit 0
fi
echo "harness zero-tests check: FAIL (rc=${rc}, want nonzero and 'no tests ran')"
exit 1
