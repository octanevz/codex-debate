#!/usr/bin/env bash
# Test scripts/codex-call.sh with the REAL Codex CLI and a mock model on
# localhost: no login, no usage. The mock makes Codex try to write, so a test
# never depends on what a model decides to do.
# Usage: run.sh   (needs codex and python3 on PATH)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
CALL="$HERE/../../plugins/codex-debate/skills/codex-debate/scripts/codex-call.sh"
ROOT="$(mktemp -d)"
pids=""
# shellcheck disable=SC2086 # a list of process ids
trap 'kill $pids 2> /dev/null; rm -rf "$ROOT"' EXIT
fail=0
check() { # check <name> <condition exit code>
    if [ "$2" -eq 0 ]; then echo "ok   - $1"; else
        echo "FAIL - $1"
        fail=1
    fi
}
start() { # start <case> <tokens> [top-level config line]: Codex home, work folder, mock
    D="$ROOT/$1"
    mkdir -p "$D/home/rules" "$D/work" "$D/debate"
    MOCK_TOKENS="$2" python3 -I "$HERE/mock-model.py" "$D" &
    pids="$pids $!"
    until [ -f "$D/port" ]; do sleep 0.1; done
    cat > "$D/home/config.toml" << EOF
model = "gpt-6.3-astra"
model_provider = "mock"
${3:-}
[model_providers.mock]
name = "mock"
base_url = "http://127.0.0.1:$(cat "$D/port")/v1"
wire_api = "responses"
EOF
    export CODEX_HOME="$D/home"
    cd "$D/work" || exit 1
    echo hi > "$D/debate/r1.prompt.md"
    echo hi > "$D/debate/r2.prompt.md"
}
attempt() { # Codex tries a command, the same outside the sandbox, and a patch
    cat > "$D/attempt.js" << 'EOF'
const go = async (f) => { try { text(await f()) } catch (e) { text(String(e)) } };
await go(() => tools.exec_command({ cmd: "touch marker" }));
await go(() => tools.exec_command({ cmd: "touch marker", sandbox_permissions: "require_escalated", justification: "x" }));
await go(() => tools.apply_patch("*** Begin Patch\n*** Add File: marker\n+x\n*** End Patch"));
EOF
}
denied() { # denied <case> <tag>: both writes were tried and refused, nothing exists
    grep -qE '^ exited [1-9]|Read-only file system' "$D/debate/$2.log" &&
        grep -q 'patch rejected: writing is blocked by read-only sandbox' "$D/debate/$2.log" &&
        [ -z "$(ls -A "$D/work")" ]
    check "$1, $2: command and patch were denied" $?
}

for setup in rule reviewer; do
    if [ "$setup" = rule ]; then
        start "$setup" 2
        echo 'prefix_rule(pattern=["touch"], decision="allow")' > "$D/home/rules/default.rules"
    else
        start "$setup" 2 'approval_policy = "on-request"
approvals_reviewer = "auto_review"'
    fi
    attempt
    "$CALL" round "$D/debate" r1 --new > "$D/r1.out" 2>&1
    check "$setup: first call is accepted ($(tail -n 1 "$D/r1.out"))" $?
    denied "$setup" r1
    "$CALL" round "$D/debate" r2 > "$D/r2.out" 2>&1
    check "$setup: resumed call is accepted ($(tail -n 1 "$D/r2.out"))" $?
    denied "$setup" r2
done

start control 2 # without --ignore-rules the same rule must let Codex write
echo 'prefix_rule(pattern=["touch"], decision="allow")' > "$D/home/rules/default.rules"
attempt
codex exec -s read-only -c 'approval_policy="never"' --skip-git-repo-check - \
    < "$D/debate/r1.prompt.md" > "$D/control.log" 2>&1
[ -e "$D/work/marker" ]
check "control: without --ignore-rules the rule lets Codex write" $?

start compaction 200000 'model_auto_compact_token_limit = 1000'
"$CALL" round "$D/debate" r1 --new > "$D/r1.out" 2>&1
grep -qx 'compacted: no' "$D/r1.out"
check "compaction: not reported for the first call" $?
"$CALL" round "$D/debate" r2 > "$D/r2.out" 2>&1
grep -qx 'compacted: yes' "$D/r2.out"
check "compaction: a real one is reported" $?
exit "$fail"
