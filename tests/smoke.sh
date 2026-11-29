#!/usr/bin/env bash
set -u

REPO_ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
SMOKE_DIR="$REPO_ROOT/tests/tmp/smoke"
FAILURES=0

fail() {
	echo "FAIL: $1"
	FAILURES=$(( FAILURES + 1 ))
}

pass() {
	echo "ok:   $1"
}

strip_ansi() {
	sed $'s/\x1b\\[[0-9;]*m//g'
}

# TestBox 7.2.x's runner throws after printing its report on BoxLang 1.19, so it always
# exits non-zero; the reporter output is the only reliable result.
cd "$REPO_ROOT" || exit 1
SPEC_OUT="$( ./testbox/run --directory=tests.specs 2>&1 | strip_ansi )"
SPEC_PASSED="$( echo "$SPEC_OUT" | sed -nE 's/^\[ .* Passed: ([0-9]+) \]$/\1/p' | tail -1 )"
SPEC_FAILED="$( echo "$SPEC_OUT" | sed -nE 's/^\[ .* Failed: ([0-9]+) \]$/\1/p' | tail -1 )"
SPEC_ERRORS="$( echo "$SPEC_OUT" | sed -nE 's/^\[ .* Errors: ([0-9]+) \]$/\1/p' | tail -1 )"
if [[ -z "$SPEC_PASSED" || -z "$SPEC_FAILED" || -z "$SPEC_ERRORS" ]]; then
	echo "$SPEC_OUT"
	fail "specs: no TestBox summary in output"
elif [[ "$SPEC_FAILED" != "0" || "$SPEC_ERRORS" != "0" || "$SPEC_PASSED" == "0" ]]; then
	echo "$SPEC_OUT"
	fail "specs: passed=$SPEC_PASSED failed=$SPEC_FAILED errors=$SPEC_ERRORS"
else
	pass "specs: $SPEC_PASSED passed"
fi

rm -rf "$SMOKE_DIR"
mkdir -p "$SMOKE_DIR/boxlang_modules" || exit 1
ln -s "$REPO_ROOT" "$SMOKE_DIR/boxlang_modules/ssg"
if [[ -d "$REPO_ROOT/boxlang_modules" ]]; then
	for entry in "$REPO_ROOT"/boxlang_modules/*/; do
		[[ -d "$entry" ]] || continue
		ln -s "${entry%/}" "$SMOKE_DIR/boxlang_modules/$( basename "$entry" )"
	done
fi
cd "$SMOKE_DIR" || exit 1

HELP_OUT="$( boxlang module:ssg help 2>&1 )"
HELP_CODE=$?
if [[ "$HELP_CODE" != "0" ]]; then
	echo "$HELP_OUT"
	fail "help: exit code $HELP_CODE, expected 0"
elif [[ "$HELP_OUT" != *"Usage:"* ]]; then
	echo "$HELP_OUT"
	fail "help: output does not contain 'Usage:'"
else
	pass "help"
fi

NOARGS_OUT="$( boxlang module:ssg 2>&1 )"
NOARGS_CODE=$?
if [[ "$NOARGS_CODE" != "1" ]]; then
	echo "$NOARGS_OUT"
	fail "no args: exit code $NOARGS_CODE, expected 1"
elif [[ "$NOARGS_OUT" != *"Usage:"* ]]; then
	echo "$NOARGS_OUT"
	fail "no args: output does not contain 'Usage:'"
else
	pass "no args"
fi

if (( FAILURES > 0 )); then
	echo "$FAILURES smoke check(s) failed"
	exit 1
fi
echo "All smoke checks passed"
