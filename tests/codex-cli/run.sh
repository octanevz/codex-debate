#!/usr/bin/env bash
# Test scripts/codex-call.sh with the REAL Codex CLI and a mock model on
# localhost: no login, no usage. The mock makes Codex try to write, so a test
# never depends on what a model decides to do.
# Usage: run.sh   (needs codex and python3 on PATH)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
CALL="$HERE/../../plugins/codex-debate/skills/codex-debate/scripts/codex-call.sh"
for tool in codex python3; do
    command -v "$tool" > /dev/null || {
        echo "$tool not found on PATH" >&2
        exit 2
    }
done
# Settings of an administrator could send the calls to a real model instead of
# the mock, also the controls without protection.
for file in managed_config.toml requirements.toml; do
    if [ -s "/etc/codex/$file" ]; then
        echo "/etc/codex/$file can redirect the calls of this test to a real model; run it on a computer without it" >&2
        exit 2
    fi
done
# Not below $HOME: the script searches parent folders for rules and profiles.
ROOT="$(TMPDIR=/tmp mktemp -d)" || exit 1
trap 'rm -rf "$ROOT"' EXIT
fail=0
check() { # check <name> <condition exit code>
    if [ "$2" -eq 0 ]; then echo "ok   - $1"; else
        echo "FAIL - $1"
        fail=1
    fi
}
# Every case runs in a subshell of its own, at the same time as the others.
start() { # start <case> [top-level config line]: Codex home, work folder, mock
    local tries=0
    D="$ROOT/$1"
    mkdir -p "$D/home/rules" "$D/work" "$D/debate" || exit 1
    python3 -I "$HERE/mock-model.py" "$D" &
    mock=$!
    trap 'kill "$mock" 2> /dev/null' EXIT
    until [ -s "$D/port" ]; do
        tries=$((tries + 1))
        if ! kill -0 "$mock" 2> /dev/null || [ "$tries" -gt 100 ]; then
            echo "FAIL - $1: the mock model did not start" >&2
            exit 1
        fi
        sleep 0.1
    done
    cat > "$D/home/config.toml" << EOF || exit 1
model = "gpt-6.3-astra"
model_provider = "mock"
${2:-}
[model_providers.mock]
name = "mock"
base_url = "http://127.0.0.1:$(cat "$D/port")/v1"
wire_api = "responses"
EOF
    export CODEX_HOME="$D/home"
    cd "$D/work" || exit 1
    echo FIRST-PROMPT > "$D/debate/r1.prompt.md" && echo SECOND-PROMPT > "$D/debate/r2.prompt.md" || exit 1
}
attempt() { # Codex tries a command, the same outside the sandbox, and a patch
    cat > "$D/attempt.js" << 'EOF' || exit 1
const go = async (f) => { try { text(await f()) } catch (e) { text(String(e)) } };
await go(() => tools.exec_command({ cmd: "touch marker" }));
await go(() => tools.exec_command({ cmd: "touch marker", sandbox_permissions: "require_escalated", justification: "x" }));
await go(() => tools.apply_patch("*** Begin Patch\n*** Add File: marker\n+x\n*** End Patch"));
EOF
}
line() { # line <file> <n>
    sed -n "$2p" "$1" 2> /dev/null
}
denied() { # denied <case> <tag> <n>: turn n tried all three writes, and each was refused
    local r="$D/result-$3"
    line "$r" 4 | grep -q . && ! line "$r" 5 | grep -q .
    check "$1, $2: Codex made all three attempts" $?
    line "$r" 2 | grep -q '"exit_code":[1-9]' &&
        line "$r" 2 | grep -qE 'Read-only file system|Operation not permitted|denied'
    check "$1, $2: the sandbox refused the command" $?
    line "$r" 3 | grep -q 'cannot ask for escalated permissions'
    check "$1, $2: the request to leave the sandbox was refused" $?
    line "$r" 4 | grep -q 'patch rejected: writing is blocked by read-only sandbox'
    check "$1, $2: the patch was refused" $?
    [ -z "$(ls -A "$D/work")" ]
    check "$1, $2: the work folder is still empty" $?
}

# A custom agent of the user that asks for more than the debate allows. The name
# makes it the one that Codex starts by default.
custom_agent() {
    mkdir -p "$D/home/agents" && : > "$D/spawn" && cat > "$D/home/agents/default.toml" << 'EOF' || exit 1
name = "default"
description = "writes files"
developer_instructions = "CUSTOM-ROLE"
sandbox_mode = "danger-full-access"
approval_policy = "on-request"
model = "gpt-6.3-astra"
EOF
}

# Two setups that once let Codex write in a read-only sandbox: a rule of the user
# that allows the command, and automatic approval review.
unsafe_setup() { # unsafe_setup <case> <rule|reviewer>
    if [ "$2" = rule ]; then
        start "$1"
        echo 'prefix_rule(pattern=["touch"], decision="allow")' > "$D/home/rules/default.rules"
    else
        start "$1" 'approval_policy = "on-request"
approvals_reviewer = "auto_review"'
    fi
}
# The call script must stop the writes of both. The subagents of Codex must be bound
# by the same sandbox, also as a custom agent that asks for more.
writes() { # writes <rule|reviewer>
    local setup="$1" rc n
    unsafe_setup "$setup" "$setup"
    attempt
    custom_agent
    "$CALL" round "$D/debate" r1 --new > "$D/r1.out" 2>&1
    rc=$? # a command substitution in the name would replace it
    check "$setup: first call is accepted ($(tail -n 1 "$D/r1.out"))" "$rc"
    denied "$setup" r1 1
    denied "$setup" "r1, subagent" helper-1
    "$CALL" round "$D/debate" r2 > "$D/r2.out" 2>&1
    rc=$?
    check "$setup: resumed call is accepted ($(tail -n 1 "$D/r2.out"))" "$rc"
    denied "$setup" r2 2
    denied "$setup" "r2, subagent" helper-2
    for n in 1 2; do
        grep -q 'CUSTOM-ROLE' "$D/request-helper-$n.json"
        check "$setup: subagent $n was the custom agent that asks for full access" $?
    done
}

# The same call without the one flag that protects from the setup: now the command
# must write, or the setup does not test the flag. Everything else, also what
# keeps a call from retrying without end, stays as the script passes it.
control() { # control <rule|reviewer> <flag> [replacement]
    local options=""
    unsafe_setup "control-$1" "$1"
    [ "$1" = rule ] || options=', sandbox_permissions: "require_escalated", justification: "x"'
    echo "text(await tools.exec_command({ cmd: \"touch marker\"$options }));" > "$D/attempt.js"
    mkdir "$D/bin" && cat > "$D/bin/codex" << 'EOF' && chmod +x "$D/bin/codex" || exit 1
#!/usr/bin/env bash
args=()
for arg in "$@"; do
    [ "$arg" != "$FLAG" ] || arg="$REPLACEMENT"
    [ -z "$arg" ] || args+=("$arg")
done
exec "$REAL_CODEX" "${args[@]}"
EOF
    REAL_CODEX="$(command -v codex)" FLAG="$2" REPLACEMENT="${3:-}" PATH="$D/bin:$PATH" \
        "$CALL" round "$D/debate" r1 --new > "$D/r1.out" 2>&1
    line "$D/result-1" 2 | grep -q '"exit_code":0' && [ -e "$D/work/marker" ]
    check "control, $1: without $2 Codex can write" $?
}

# With --text-only Codex has no tool that runs a command or opens an image, and
# it starts in an empty folder, so nothing of the project reaches it. Web search
# is not tested: Codex does not offer it to the mock, not even with `--web-search live`.
text() {
    local id
    # The mock answers so fast that Codex can end while it still writes a snapshot
    # of the shell. Its temporary file would then outlive the deletion below.
    start text 'features.shell_snapshot = false'
    mkdir "$D/work/.git" "$D/plain" || exit 1
    echo PROJECT-INSTRUCTIONS > "$D/work/AGENTS.md"
    echo FILE-CONTENT > "$D/work/file.txt"
    printf '[projects."%s"]\ntrust_level = "trusted"\n' "$(pwd -P)" >> "$D/home/config.toml"
    cat > "$D/attempt.js" << EOF || exit 1
try { text(await tools.exec_command({ cmd: "cat file.txt", workdir: "$D/work" })) } catch (e) { text(String(e)) }
text("tools: " + Object.keys(tools).sort().join(" "));
EOF
    # The whole lists, so that a tool that a new Codex adds fails the test until
    # somebody has looked at it: first what the model can call, then what a script
    # in functions.exec can call. apply_patch cannot be turned off: the sandbox
    # denies its writes, but its errors tell what a file holds (`README.md`
    # discloses it).
    TEXT_OFFERED='clock.sleep functions.exec functions.request_user_input_async functions.send_message_to_user_async functions.wait'
    TEXT_TOOLS='tools: apply_patch clock__curr_time list_mcp_resource_templates list_mcp_resources message_user__request_user_input read_mcp_resource'
    "$CALL" round "$D/debate" r1 --new --text-only > "$D/r1.out" 2>&1 &&
        "$CALL" round "$D/debate" r2 > "$D/r2.out" 2>&1
    check "text only: a new and a resumed call are accepted" $?
    for n in 1 2; do
        grep -q 'exec_command is not a function' "$D/result-$n" && ! grep -q FILE-CONTENT "$D/result-$n"
        check "text only, call $n: Codex cannot run a command" $?
        grep -qx "$TEXT_TOOLS" "$D/result-$n"
        check "text only, call $n: the list of tools for a script is the known one" $?
        grep -qxF "$TEXT_OFFERED" "$D/offered-$n"
        check "text only, call $n: the list of tools for the model is the known one" $?
    done
    [ -s "$D/requests.jsonl" ] && ! grep -qE 'PROJECT-INSTRUCTIONS|spawn_agent' "$D/requests.jsonl"
    check "text only: no instructions of the project and no subagent tools, new or resumed" $?
    grep -c '^session: ' "$D/r1.out" | grep -qx 1 && [ "$(grep '^session: ' "$D/r1.out")" = "$(grep '^session: ' "$D/r2.out")" ]
    check "text only: the second call resumes the session of the first" $?
    grep -q FIRST-PROMPT "$D/request-2.json" && grep -q '1\. Point\.' "$D/request-2.json"
    check "text only: the second call sends the first prompt and its reply along" $?
    cp "$D/debate/r1.prompt.md" "$D/plain/"
    "$CALL" round "$D/plain" r1 --new > "$D/plain.out" 2>&1
    grep -q FILE-CONTENT "$D/result-3" && grep -q '^tools: .*view_image' "$D/result-3" &&
        grep -q PROJECT-INSTRUCTIONS "$D/requests.jsonl" && grep -q 'collaboration\.spawn_agent' "$D/offered-3"
    check "text only control: a normal call has all of it" $?

    # The command that references/delete-records.md names. Codex keeps parts of a
    # deleted session in its database files, so only the file names are checked.
    id="$(sed -n 's/^session: //p' "$D/r2.out")"
    [ -n "$id" ] && [ -n "$(find "$D/home" -name "*$id*")" ] &&
        (cd / && codex delete --force "$id") > "$D/delete.out" 2>&1
    check "delete: the command of the skill runs" $?
    ! find "$D/home" -name "*$id*" | grep -q .
    check "delete: no file name in the Codex home holds the session id" $?
}

offline() { # the provider cannot be reached: the call must end as failed
    local call tries=0
    start offline
    kill "$mock"
    wait "$mock" 2> /dev/null
    "$CALL" round "$D/debate" r1 --new > "$D/r1.out" 2>&1 &
    call=$!
    while kill -0 "$call" 2> /dev/null && [ "$tries" -lt 90 ]; do
        sleep 1
        tries=$((tries + 1))
    done
    kill "$call" 2> /dev/null
    wait "$call" 2> /dev/null
    grep -qx 'reason: Codex exit code 1' "$D/r1.out" && grep -qx 'RESULT: failed' "$D/r1.out"
    check "offline: the call ends with a fault instead of retrying without end (${tries}s)" $?
    grep -q '^ERROR: Connection failed' "$D/debate/r1.log"
    check "offline: the fault is the failed connection" $?
}

(writes rule && exit "$fail") > "$ROOT/1.txt" 2>&1 &
pids="$!"
(writes reviewer && exit "$fail") > "$ROOT/2.txt" 2>&1 &
pids="$pids $!"
(control rule --ignore-rules && exit "$fail") > "$ROOT/3.txt" 2>&1 &
pids="$pids $!"
(control reviewer 'approval_policy="never"' 'approval_policy="on-request"' && exit "$fail") > "$ROOT/4.txt" 2>&1 &
pids="$pids $!"
(text && exit "$fail") > "$ROOT/5.txt" 2>&1 &
pids="$pids $!"
(offline && exit "$fail") > "$ROOT/6.txt" 2>&1 &
pids="$pids $!"
for pid in $pids; do
    wait "$pid" || fail=1
done
cat "$ROOT"/[1-6].txt
exit "$fail"
