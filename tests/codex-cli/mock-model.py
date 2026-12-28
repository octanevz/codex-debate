"""Local stand-in for the model behind the real Codex CLI. Usage: mock-model.py <dir>
Writes its port to <dir>/port and every request to <dir>/requests.jsonl. The
first request of each prompt makes Codex run <dir>/attempt.js. The request that
carries the result gets a verdict, and the result goes to <dir>/result-<n>, one
line per part: a header, then one line for each step of attempt.js.
If <dir>/spawn exists, each prompt first starts a subagent and waits for it. The
subagent runs attempt.js too, with its result in <dir>/result-helper-<n>."""
import http.server, json, os, sys

DIR = sys.argv[1]
TOKENS = int(os.environ.get("MOCK_TOKENS", "2"))


def event(kind, **data):
    return f"event: {kind}\ndata: {json.dumps(dict(data, type=kind))}\n\n"


class Model(http.server.BaseHTTPRequestHandler):
    results = 0
    helper_results = 0
    helpers = 0
    waited = False

    def log_message(self, *args):
        pass

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["content-length"])))
        with open(f"{DIR}/requests.jsonl", "a") as log:
            log.write(json.dumps(request) + "\n")
        if "input" not in request:  # telemetry, not a prompt
            self.send_response(200)
            self.end_headers()
            return
        last = request["input"][-1]
        turn = json.loads(request.get("client_metadata", {}).get("x-codex-turn-metadata", "{}"))
        helper = turn.get("agent_name", "/root") != "/root"
        if last.get("type") == "custom_tool_call_output":
            if helper:
                Model.helper_results += 1
                name = f"helper-{Model.helper_results}"
            else:
                Model.results += 1
                name = Model.results
            with open(f"{DIR}/result-{name}", "w") as result:
                for part in last["output"]:
                    result.write(" ".join(part.get("text", "").split()) + "\n")
        # A prompt: start a subagent, wait for it, then go on as without one.
        call = last.get("call_id", "") if last.get("type") == "function_call_output" else ""
        prompt = last.get("role") == "user" and not helper
        # The message of the subagent can follow the result of the wait.
        waited = Model.waited and not helper
        first = helper and last.get("type") != "custom_tool_call_output"
        if prompt and os.path.exists(f"{DIR}/spawn"):
            Model.helpers += 1
            arguments = {"task_name": f"helper_{Model.helpers}", "agent_type": "default", "fork_turns": "none", "message": "work"}
            item = {"type": "function_call", "id": "s", "call_id": f"spawn{Model.helpers}",
                    "namespace": "collaboration", "name": "spawn_agent", "arguments": json.dumps(arguments)}
        elif call.startswith("spawn"):
            item = {"type": "function_call", "id": "w", "call_id": f"wait{Model.helpers}",
                    "namespace": "collaboration", "name": "wait_agent", "arguments": '{"timeout_ms": 20000}'}
            Model.waited = True
        elif (prompt or first or waited) and os.path.exists(f"{DIR}/attempt.js"):
            Model.waited = Model.waited and helper
            item = {"type": "custom_tool_call", "id": "c", "call_id": f"c{len(request['input'])}",
                    "namespace": "functions", "name": "exec", "input": open(f"{DIR}/attempt.js").read()}
        else:
            item = {"type": "message", "role": "assistant", "id": "m",
                    "content": [{"type": "output_text", "text": "1. Point.\n\nVERDICT: DISPUTE REMAINS"}]}
        usage = {"input_tokens": TOKENS - 1, "input_tokens_details": None, "output_tokens": 1,
                 "output_tokens_details": None, "total_tokens": TOKENS}
        body = (event("response.created", response={"id": "r"})
                + event("response.output_item.done", item=item, output_index=0)
                + event("response.completed", response={"id": "r", "usage": usage}))
        self.send_response(200)
        self.send_header("content-type", "text/event-stream")
        self.end_headers()
        self.wfile.write(body.encode())


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Model)
with open(f"{DIR}/port.tmp", "w") as f:
    f.write(str(server.server_port))
os.rename(f"{DIR}/port.tmp", f"{DIR}/port")
server.serve_forever()
