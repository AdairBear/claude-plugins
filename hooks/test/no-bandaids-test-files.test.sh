#!/usr/bin/env bash
# Regression tests for no-bandaids.sh test-file handling.
#
# Bug: the TS strict rules (as-any, non-null-assertion, underscore-unused,
# return-assertion) fired on *.test.ts / *.spec.ts / __tests__ files, unlike
# every Rust/Swift/Kotlin/Go strict rule which gates on IS_TEST_FILE == false.
# Editing a test file with an intentional `as any` on a mock got DENY'd.
#
# Run: bash hooks/test/no-bandaids-test-files.test.sh
set -uo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$HERE/no-bandaids.sh"
pass=0; fail=0

# assert <expected-exit> <label> <json>
assert() {
  local expected="$1" label="$2" json="$3" got
  printf '%s' "$json" | bash "$HOOK" >/dev/null 2>&1
  got=$?
  if [[ "$got" == "$expected" ]]; then
    printf 'ok   — %s (exit %s)\n' "$label" "$got"; pass=$((pass+1))
  else
    printf 'FAIL — %s (expected %s, got %s)\n' "$label" "$expected" "$got"; fail=$((fail+1))
  fi
}

j() { # build hook input: <tool> <file_path> <content>
  printf '{"tool_name":"%s","tool_input":{"file_path":"%s","content":"%s","new_string":"%s"},"cwd":"/repo"}' \
    "$1" "$2" "$3" "$3"
}

# ── Test files must ALLOW the four relaxed strict rules ──────────────
assert 0 "as any in *.test.ts"                 "$(j Write /repo/src/foo.test.ts 'const x = bar as any;')"
assert 0 "non-null assertion in *.spec.tsx"    "$(j Edit  /repo/comp.spec.tsx   'return data!.value;')"
assert 0 "as any under __tests__/ dir"         "$(j Write /repo/__tests__/h.ts  'const x = bar as any;')"
assert 0 "return assertion in *.test.ts"       "$(j Write /repo/a.test.ts       'return res as Foo;')"
assert 0 "underscore-unused in *.test.ts"      "$(j Write /repo/b.test.ts       'catch (_err) {}')"

# ── Non-test files must still BLOCK (enforcement not silenced) ───────
assert 2 "as any in non-test foo.ts"           "$(j Write /repo/src/foo.ts      'const x = bar as any;')"
assert 2 "non-null assertion in non-test.ts"   "$(j Write /repo/src/bar.ts      'return data!.value;')"

# ── Rules that intentionally apply everywhere still BLOCK in tests ───
assert 2 "double-cast blocks even in test"     "$(j Write /repo/x.test.ts       'const x = bar as unknown as Foo;')"

echo "----"
echo "$pass passed, $fail failed"
[[ "$fail" == 0 ]]
