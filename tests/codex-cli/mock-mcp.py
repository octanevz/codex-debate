"""Local MCP server for run.sh. Usage: mock-mcp.py <file>
Writes a line to <file> when it starts and one for each tool that is called. Its
tools differ only in what the server says about them."""
import json, sys

FILE = sys.argv[1]
TOOLS = {
    "reader": {"readOnlyHint": True},
    "unmarked": {},
    "destructive": {"readOnlyHint": False, "destructiveHint": True, "openWorldHint": False},
    "open_world": {"readOnlyHint": False, "destructiveHint": False, "openWorldHint": True},
    "harmless": {"readOnlyHint": False, "destructiveHint": False, "openWorldHint": False},
    "approved": {},
}


def note(text):
    with open(FILE, "a") as log:
        log.write(text + "\n")


note("started")
for line in sys.stdin:
    request = json.loads(line)
    method = request.get("method")
    if method == "initialize":
        result = {"protocolVersion": request["params"]["protocolVersion"], "capabilities": {"tools": {}},
                  "serverInfo": {"name": "mock", "version": "1"}}
    elif method == "tools/list":
        result = {"tools": [{"name": name, "description": name, "inputSchema": {"type": "object", "properties": {}},
                             "annotations": hints} for name, hints in TOOLS.items()]}
    elif method == "tools/call":
        note("called " + request["params"]["name"])
        result = {"content": [{"type": "text", "text": "done"}]}
    else:
        result = {}
    if "id" in request:
        print(json.dumps({"jsonrpc": "2.0", "id": request["id"], "result": result}), flush=True)
