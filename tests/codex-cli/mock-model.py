"""Local stand-in for the model behind the real Codex CLI. Usage: mock-model.py <dir>
Writes its port to <dir>/port and every request to <dir>/requests.jsonl. The
first request of each prompt makes Codex run <dir>/attempt.js. The request that
carries the result gets a verdict, and the result goes to <dir>/result-<n>, one
line per part: a header, then one line for each step of attempt.js."""
import http.server, json, os, sys

DIR = sys.argv[1]
TOKENS = int(os.environ.get("MOCK_TOKENS", "2"))


def event(kind, **data):
    return f"event: {kind}\ndata: {json.dumps(dict(data, type=kind))}\n\n"


class Model(http.server.BaseHTTPRequestHandler):
    results = 0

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
        if last.get("type") == "custom_tool_call_output":
            Model.results += 1
            with open(f"{DIR}/result-{Model.results}", "w") as result:
                for part in last["output"]:
                    result.write(" ".join(part.get("text", "").split()) + "\n")
        if last.get("role") == "user" and os.path.exists(f"{DIR}/attempt.js"):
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
