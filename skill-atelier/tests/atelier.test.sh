#!/usr/bin/env bash
# Smoke test for .agents/skills/atelier/scripts/atelier. Run: bash tests/atelier.test.sh
# Builds a throwaway git repo with a fake run and checks exit code + first line of each subcommand.

set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
SF="$HERE/../.agents/skills/atelier/scripts/atelier"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"

pass=0
fail=0
out=""

# check <name> <expected-exit> <first-line-regex> <command...>
check() {
  local name=$1 want=$2 re=$3 rc=0
  shift 3
  out=$("$@" 2>&1) || rc=$?
  if [ "$rc" -eq "$want" ] && printf '%s\n' "$out" | sed -n '1p' | grep -qE -- "$re"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL $name: exit $rc (want $want), output:"
    printf '%s\n' "$out" | sed 's/^/    /'
  fi
}

# has <name> <regex>: the last output contains the regex
has() {
  if printf '%s\n' "$out" | grep -qE -- "$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $1: output lacks /$2/:"; printf '%s\n' "$out" | sed 's/^/    /'; fi
}

git init -q -b main .
git config user.email t@example.com
git config user.name t
mkdir -p src
printf 'class Foo {\n  int bar() { return 1; }\n}\n' > src/Foo.java
printf 'class FooTest {\n  @Test void whenX_thenY() { assertThat(1).isEqualTo(1); }\n}\n' > src/FooTest.java
git add -A && git commit -q -m init

ID=T-1
RUN=.atelier/runs/$ID

check "help" 0 '^Usage:' "$SF" help
check "clock" 0 '^[0-9]+$' "$SF" clock
check "no run dir" 2 '^error:' "$SF" state nope get phase

# init / state
check "init" 0 '^result=ok' "$SF" init "$ID" "T-1 add baz"
check "init twice" 1 '^result=exists' "$SF" init "$ID" "T-1 add baz"
grep -qxF '.atelier/' .git/info/exclude && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL exclude"; }
check "state set" 0 '^$' "$SF" state "$ID" phase=plan 'verify_cmd=true' 'lint_cmd=-' 'note=a=b'
check "state get" 0 '^plan$' "$SF" state "$ID" get phase
check "state get cmd" 0 '^true$' "$SF" state "$ID" get verify_cmd
check "state get note" 0 '^a=b$' "$SF" state "$ID" get note
check "state unknown key" 2 '^error:' "$SF" state "$ID" bogus=1
check "counter +1" 0 '^$' "$SF" state "$ID" verify_failures=+1
check "counters" 0 'amendments=0 verify_failures=1 review_rounds=0' "$SF" state "$ID" get counters

# log
T0=$("$SF" clock)
check "log" 0 '^row=1 duration=[0-9]+s$' "$SF" log "$ID" explore atelier-explorer explore ok haiku 1200 7 "$T0"
check "log n/a" 0 '^row=2 duration=\?$' "$SF" log "$ID" implement atelier-implementer implement ok sonnet n/a n/a -
check "tokens summed" 0 '^1200$' "$SF" state "$ID" get subagent_tokens

# fake plan
cat > $RUN/plan.md <<'EOF'
# Plan: add baz
Type: feature

## Goal
Add baz.

## Acceptance criteria
1. baz returns 2
2. baz rejects null

## Steps
### Step 1 — src/Foo.java (modify)
- add baz
- signature: `int baz(String s)`

### Step 2 — src/Baz.java (new)
- new class

## Test cases
| # | AC | Test (file :: name) | Given | When | Then |
|---|---|---|---|---|---|
| 1 | 1 | src/FooTest.java :: whenX_thenY | a | b | c |
| 2 | 2 | src/FooTest.java :: whenNull_thenThrow | a | b | c |

## Verify
`true`
EOF
check "validate plan (own file, no row)" 0 '^result=ok file=plan.md' "$SF" validate "$ID" plan.md atelier-orchestrator
check "validate plan again (own file)" 0 '^result=ok file=plan.md' "$SF" validate "$ID" plan.md atelier-orchestrator
printf '# Amendment 1 (amend)\nScope change: no\n\n## Changes to the plan\n' > $RUN/plan-amendment-1.md
check "validate amendment (own file)" 0 '^result=ok file=plan-amendment-1.md lines=4' "$SF" validate "$ID" plan-amendment-1.md atelier-orchestrator
check "validate amendment as subagent" 1 '^result=invalid file=plan-amendment-1.md' "$SF" validate "$ID" plan-amendment-1.md atelier-implementer
has "validate plan label text" 'validate it as atelier-orchestrator'
rm $RUN/plan-amendment-1.md
printf '# Implementation report\nStatus: DONE\n' > $RUN/impl-report.md
check "validate impl-report" 0 '^result=ok file=impl-report.md' "$SF" validate "$ID" impl-report.md atelier-implementer
check "validate impl-report again (no new row)" 1 '^result=invalid' "$SF" validate "$ID" impl-report.md atelier-implementer
has "validate again text" 'no new usage.md row'
printf '# Review\nVerdict: APPROVE\n\n## Findings\n' > $RUN/review.md
check "validate file of agent with no row" 1 '^result=invalid file=review.md' "$SF" validate "$ID" review.md atelier-reviewer
has "validate no row text" 'no new usage.md row'
check "validate subagent file as orchestrator" 1 '^result=invalid file=review.md' "$SF" validate "$ID" review.md atelier-orchestrator
has "validate orchestrator label text" 'atelier-orchestrator must not write it'
rm $RUN/impl-report.md $RUN/review.md
printf '# x\n' > $RUN/digest.md
check "validate digest" 1 '^result=invalid' "$SF" validate "$ID" digest.md atelier-explorer
has "validate digest heading" "lacks '## Verify'"
grep -qE '^\| 1 \| explore \| atelier-explorer \| explore \| invalid ' $RUN/usage.md && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL validate did not mark the row invalid"; }

# plan gate: AC 2 is covered; signature baz is missing in Foo.java (warning); Baz.java does not exist (ok)
check "plan-gate" 0 '^result=ok misses=0 warnings=1' "$SF" plan-gate "$ID"
check "plan-gate sets verify" 0 'verify=true full=- lint=-' "$SF" plan-gate "$ID"
printf 'Full: `mvn -q verify`\nLint: `mvn -q spotless:check`\n' >> $RUN/plan.md
check "plan-gate sets full+lint" 0 'full=mvn -q verify lint=mvn -q spotless:check' "$SF" plan-gate "$ID"
check "state full_cmd" 0 '^mvn -q verify$' "$SF" state "$ID" get full_cmd
sed -i.bak '/^Full:/d;/^Lint:/d' $RUN/plan.md
sed -i.bak 's/^| 2 | 2 |/| 2 | 1 |/' $RUN/plan.md
check "plan-gate AC miss" 1 '^result=miss misses=1' "$SF" plan-gate "$ID"
has "plan-gate AC text" 'AC 2 has no test case'
sed -i.bak 's/^| 2 | 1 |/| 2 | 2 |/' $RUN/plan.md
sed -i.bak 's/^`true`$/run the tests/' $RUN/plan.md
check "plan-gate no verify cmd" 1 '^result=miss misses=1' "$SF" plan-gate "$ID"
has "plan-gate verify text" 'no verify command'
sed -i.bak 's/^run the tests$/`true`/' $RUN/plan.md
"$SF" state "$ID" preexisting_dirty=src/ > /dev/null
check "plan-gate dirty warn" 0 '^result=ok misses=0 warnings=3' "$SF" plan-gate "$ID"
has "plan-gate dirty text" 'src/Foo.java is in preexisting_dirty'
"$SF" state "$ID" preexisting_dirty=- > /dev/null
rm -f $RUN/plan.md.bak

# amendments
cat > $RUN/plan-amendment-1.md <<'EOF'
# Amendment 1 (amend)
Scope change: no

## Cause
x

## Changes to the plan
- replace step 1 — src/Missing.java (modify): use other file
EOF
check "amendments" 0 '^amendments=1 next=2$' "$SF" amendments "$ID"
check "amendments counter" 0 'amendments=1 verify_failures=1' "$SF" state "$ID" get counters
check "plan-gate amendment" 1 '^result=miss misses=1' "$SF" plan-gate "$ID" --amendment 1
rm $RUN/plan-amendment-1.md

# gates: change an allowed file and an out-of-scope file
printf 'class Foo {\n  int bar() { return 1; }\n  int baz(String s) { return 2; }\n}\n' > src/Foo.java
printf 'class FooTest {\n  @Test void whenX_thenY() { assertThat(1).isEqualTo(1); }\n  @Test void whenNull_thenThrow() { }\n}\n' > src/FooTest.java
check "gates pass" 0 '^result=pass scope=0 tests=0 weakened=0' "$SF" gates "$ID"
check "gates state" 0 '^pass$' "$SF" state "$ID" get gates
printf 'x\n' > src/Other.java
check "gates scope" 1 '^result=fail scope=1' "$SF" gates "$ID"
has "gates scope text" 'src/Other.java is not in the plan'
rm src/Other.java
printf 'class FooTest {\n  @Test @Disabled void whenX_thenY() { }\n  @Test void whenNull_thenThrow() { }\n}\n' > src/FooTest.java
check "gates skip marker" 1 'weakened=[1-9]' "$SF" gates "$ID"
printf 'class FooTest {\n  @Test void whenNull_thenThrow() { }\n}\n' > src/FooTest.java
check "gates test missing" 1 'tests=1' "$SF" gates "$ID"
printf 'class FooTest {\n  @Test void whenX_thenY() { assertThat(2).isEqualTo(2); }\n  @Test void whenNull_thenThrow() { }\n}\n' > src/FooTest.java
check "gates changed assertion in planned test file" 0 '^result=pass' "$SF" gates "$ID"
printf 'class Baz {}\n' > src/Baz.java
printf 'class BazTest {\n  @Disabled @Test void x() { }\n}\n' > src/BazTest.java
check "gates skip in new test file" 1 'scope=1 tests=0 weakened=1' "$SF" gates "$ID"
has "gates new file text" 'skip marker in new file src/BazTest.java'
rm src/BazTest.java
mkdir -p src/__snapshots__ && printf 'snap\n' > src/__snapshots__/FooTest.snap
check "gates snapshot allowed" 0 '^result=pass scope=0' "$SF" gates "$ID"
rm -r src/__snapshots__ src/Baz.java
printf 'class FooTest {\n  @Test void whenX_thenY() { assertThat(1).isEqualTo(1); }\n  @Test void whenNull_thenThrow() { }\n}\n' > src/FooTest.java

# dirty: an untracked dir is recorded per file
mkdir -p scratch && printf 'a\n' > scratch/a.txt
check "dirty" 0 '^dirty=3$' "$SF" dirty "$ID"
has "dirty file" '^scratch/a.txt$'
check "changed hides dirty" 0 '^changed=0$' "$SF" changed "$ID"
"$SF" state "$ID" preexisting_dirty=scratch/ > /dev/null
check "changed hides dirty dir" 0 '^changed=2$' "$SF" changed "$ID"
"$SF" state "$ID" preexisting_dirty=- > /dev/null
rm -r scratch

# changed: modified, new tracked-by-HEAD check
check "changed" 0 '^changed=2$' "$SF" changed "$ID"
has "changed head" '^head src/Foo.java$'
has "changed test file" '^head src/FooTest.java$'

# review-diff / snapshot / recheck-diff
printf 'new\n' > src/Baz.java
check "snapshot" 0 '^[0-9a-f]{40}$' "$SF" snapshot "$ID"
check "review-diff" 0 '^lines=[0-9]+ tree=[0-9a-f]{40}$' "$SF" review-diff "$ID"
grep -q 'src/Baz.java' $RUN/review.diff && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL review.diff lacks untracked file"; }
printf 'new2\n' > src/Baz.java
check "recheck-diff" 0 '^lines=[1-9][0-9]* tree=' "$SF" recheck-diff "$ID"

# preexisting dirty is excluded from the snapshot
printf 'dirty\n' > src/Dirty.java
"$SF" state "$ID" preexisting_dirty=src/Dirty.java > /dev/null
a=$("$SF" snapshot "$ID"); printf 'dirty2\n' > src/Dirty.java; b=$("$SF" snapshot "$ID")
[ "$a" = "$b" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL preexisting_dirty not excluded"; }
"$SF" state "$ID" preexisting_dirty=- > /dev/null
rm src/Dirty.java

# run: pass, fail with tail, skipped, timeout
check "run baseline pass" 0 '^result=pass exit=0 duration=[0-9]+s' "$SF" run "$ID" baseline
check "baseline state" 0 '^green$' "$SF" state "$ID" get baseline
"$SF" state "$ID" 'verify_cmd=echo "FAIL Tests run: 3, Failures: 1"; exit 3' > /dev/null
check "run verify fail" 1 '^result=fail exit=3' "$SF" run "$ID" verify+lint
has "run verify tail" 'FAIL Tests run'
"$SF" state "$ID" 'verify_cmd=sleep 10' > /dev/null
check "run timeout" 124 '^result=timeout exit=124' env ATELIER_TIMEOUT=1 "$SF" run "$ID" verify+lint
check "last_verify state" 0 '^timeout$' "$SF" state "$ID" get last_verify
"$SF" state "$ID" verify_cmd=none lint_cmd=- > /dev/null
check "run skipped" 0 '^result=skipped' "$SF" run "$ID" verify+lint
check "run full skipped" 0 '^result=skipped' "$SF" run "$ID" full

# preexisting: baseline red with the same error line
printf 'FAIL Tests run: 5, Failures: 2\n' > $RUN/baseline.log
printf 'FAIL Tests run: 9, Failures: 4\nok\n' > $RUN/verify.log
check "preexisting same" 0 '^result=preexisting new=0 preexisting=1' "$SF" preexisting "$ID"
printf 'FAIL Tests run: 9, Failures: 4\nERROR in Foo\n' > $RUN/verify.log
check "preexisting new" 1 '^result=new new=1 preexisting=1' "$SF" preexisting "$ID"
printf 'all fine\n' > $RUN/verify.log
check "preexisting unclassified" 1 '^result=unclassified' "$SF" preexisting "$ID"

# report
check "report short" 0 '^Subagent (tokens|duration)' "$SF" report "$ID" --short
check "report" 0 '^\| agent \| spawns' "$SF" report "$ID"
has "report counts" 'Counts: invalid=1 deviation=0 retry=0 amendments=1'
has "report commands" 'verify\+lint #1 fail'
has "report total" '^\| total \| 2 \| 1200 \|'

# start + log with stored start; space-free modes in report
"$SF" start "$ID" atelier-implementer
check "log from start file" 0 '^row=[0-9]+ duration=[0-9]+s$' "$SF" log "$ID" implement atelier-implementer fix:verify ok sonnet 10 1 -
check "start file removed" 1 '' test -e $RUN/.start.atelier-implementer
"$SF" log "$ID" implement atelier-implementer fix:verify:retry ok sonnet 10 1 - > /dev/null
check "report fix counts" 0 '^\| agent \| spawns' "$SF" report "$ID"
has "report fix" 'retry=1 fix\(verify\)=2'

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
