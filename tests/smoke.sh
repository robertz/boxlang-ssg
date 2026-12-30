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
# The specs run under their own empty BoxLang home, as on CI, so globally installed
# modules (bx-compat-cfml changes null handling) cannot hide a failure.
mkdir -p "$REPO_ROOT/tests/tmp/spec-home"
SPEC_OUT="$( BOXLANG_HOME="$REPO_ROOT/tests/tmp/spec-home" ./testbox/run --directory=tests.specs 2>&1 | strip_ansi )"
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

# A module in the BoxLang home's modules/ wins over one of the same name in ./boxlang_modules,
# so an installed boxlang-ssg would shadow this working tree. The CLI checks therefore run
# under an empty BoxLang home, with every module coming from ./boxlang_modules.
rm -rf "$SMOKE_DIR"
mkdir -p "$SMOKE_DIR/boxlang_modules" "$SMOKE_DIR/boxlang-home" || exit 1
export BOXLANG_HOME="$SMOKE_DIR/boxlang-home"
ln -s "$REPO_ROOT" "$SMOKE_DIR/boxlang_modules/ssg"
for module in bx-yaml bx-markdown bx-jsoup; do
	if [[ ! -d "$REPO_ROOT/boxlang_modules/$module" ]]; then
		fail "setup: $module is not installed in ./boxlang_modules (install-bx-module $module --local)"
		continue
	fi
	ln -s "$REPO_ROOT/boxlang_modules/$module" "$SMOKE_DIR/boxlang_modules/$module"
done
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

INIT_OUT="$( boxlang module:ssg init site 2>&1 )"
INIT_CODE=$?
if [[ "$INIT_CODE" != "0" ]]; then
	echo "$INIT_OUT"
	fail "init: exit code $INIT_CODE, expected 0"
elif [[ ! -f site/ssg-config.json || ! -f site/.gitignore || ! -f site/_data/.gitkeep || ! -f site/index.bxm ]]; then
	echo "$INIT_OUT"
	ls -la site
	fail "init: starter files missing from site/"
elif [[ "$INIT_OUT" != *"Created a site in"* ]]; then
	echo "$INIT_OUT"
	fail "init: output does not report the created site"
else
	pass "init"
fi

REINIT_OUT="$( boxlang module:ssg init site 2>&1 )"
REINIT_CODE=$?
if [[ "$REINIT_CODE" != "1" || "$REINIT_OUT" != *"ssg-config.json already exists"* ]]; then
	echo "$REINIT_OUT"
	fail "init again: exit code $REINIT_CODE, expected 1 with an 'already exists' message"
else
	pass "init refuses an existing site"
fi

BUILD_OUT="$( boxlang module:ssg build --source site 2>&1 )"
BUILD_CODE=$?
if [[ "$BUILD_CODE" != "0" ]]; then
	echo "$BUILD_OUT"
	fail "build: exit code $BUILD_CODE, expected 0"
elif [[ ! -f site/_site/index.html || ! -f site/_site/posts/hello-world/index.html ]]; then
	echo "$BUILD_OUT"
	fail "build: site/_site/index.html or a post page was not written"
elif ! grep -q "<html" site/_site/index.html; then
	fail "build: site/_site/index.html has no <html> element"
elif [[ "$BUILD_OUT" != *"Built "*" files in "*" ms"* ]]; then
	echo "$BUILD_OUT"
	fail "build: output has no summary line"
else
	pass "build"
fi

LIST_OUT="$( boxlang module:ssg list --source site 2>&1 )"
LIST_CODE=$?
if [[ "$LIST_CODE" != "0" ]] || ! grep -qx "posts/hello-world.md" <<<"$LIST_OUT" || grep -q "_includes" <<<"$LIST_OUT"; then
	echo "$LIST_OUT"
	fail "list: exit code $LIST_CODE or unexpected output"
else
	pass "list"
fi

CHECK_OUT="$( boxlang module:ssg check --source site 2>&1 )"
CHECK_CODE=$?
if [[ "$CHECK_CODE" != "0" || "$CHECK_OUT" != *"Checked "*" links in "*" pages"* ]]; then
	echo "$CHECK_OUT"
	fail "check: exit code $CHECK_CODE or no summary line"
else
	pass "check"
fi

# Processes sharing a site must take turns with its output directory. Each gets its own BoxLang
# home, because BoxLang itself writes to its home at startup.
cp -R site shared-site
for i in $( seq 150 ); do
	printf -- '---\ntitle: Post %s\ntype: post\ndate: 2024-01-01\n---\n\nText\n' "$i" > "shared-site/posts/shared-$i.md"
done
SHARED_PIDS=()
for i in 1 2 3; do
	mkdir -p "shared-home-$i"
	(
		for run in 1 2; do
			BOXLANG_HOME="$SMOKE_DIR/shared-home-$i" boxlang module:ssg check --source shared-site || exit 1
		done
	) > "shared-$i.log" 2>&1 &
	SHARED_PIDS+=( $! )
done
SHARED_FAILED=0
for i in 1 2 3; do
	if ! wait "${SHARED_PIDS[$(( i - 1 ))]}"; then
		cat "shared-$i.log"
		SHARED_FAILED=1
	fi
done
if [[ "$SHARED_FAILED" != "0" ]]; then
	fail "check in three processes at once: a process failed"
else
	pass "check in three processes at once"
fi

NEW_OUT="$( boxlang module:ssg new "Smoke Test: One" --draft --source site 2>&1 )"
NEW_CODE=$?
if [[ "$NEW_CODE" != "0" || "$NEW_OUT" != "posts/smoke-test-one.md" ]]; then
	echo "$NEW_OUT"
	fail "new: exit code $NEW_CODE or unexpected output"
elif ! grep -qx 'title: "Smoke Test: One"' site/posts/smoke-test-one.md || ! grep -qx 'published: false' site/posts/smoke-test-one.md; then
	cat site/posts/smoke-test-one.md
	fail "new: site/posts/smoke-test-one.md has unexpected front matter"
else
	pass "new"
fi

RENEW_OUT="$( boxlang module:ssg new "Smoke Test: One" --source site 2>&1 )"
RENEW_CODE=$?
if [[ "$RENEW_CODE" != "1" || "$RENEW_OUT" != *"already exists"* ]]; then
	echo "$RENEW_OUT"
	fail "new again: exit code $RENEW_CODE, expected 1 with an 'already exists' message"
else
	pass "new refuses an existing file"
fi

NEWBUILD_OUT="$( boxlang module:ssg build --drafts --source site 2>&1 )"
NEWBUILD_CODE=$?
if [[ "$NEWBUILD_CODE" != "0" || ! -f site/_site/posts/smoke-test-one/index.html ]]; then
	echo "$NEWBUILD_OUT"
	fail "build with the new post: exit code $NEWBUILD_CODE or site/_site/posts/smoke-test-one/index.html not written"
else
	pass "build with the new post"
fi
rm -f site/posts/smoke-test-one.md

printf '%s\n' '<bx:output>#noSuchFunction()#</bx:output>' > site/broken.bxm
BROKEN_OUT="$( boxlang module:ssg build --source site 2>&1 )"
BROKEN_CODE=$?
if [[ "$BROKEN_CODE" != "2" ]]; then
	echo "$BROKEN_OUT"
	fail "broken build: exit code $BROKEN_CODE, expected 2"
elif [[ "$BROKEN_OUT" != *"broken.bxm: "* ]]; then
	echo "$BROKEN_OUT"
	fail "broken build: output does not name broken.bxm"
else
	pass "broken build exits 2 and names the file"
fi
rm -f site/broken.bxm

CLEAN_OUT="$( boxlang module:ssg clean --source site 2>&1 )"
CLEAN_CODE=$?
if [[ "$CLEAN_CODE" != "0" || -d site/_site || ! -f site/index.bxm ]]; then
	echo "$CLEAN_OUT"
	fail "clean: exit code $CLEAN_CODE or site/_site still present"
else
	pass "clean"
fi

if (( FAILURES > 0 )); then
	echo "$FAILURES smoke check(s) failed"
	exit 1
fi
echo "All smoke checks passed"
