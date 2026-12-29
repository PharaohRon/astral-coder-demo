"""Start `ty server` the way an editor does and report its peak memory.

Usage: ty_server_memory.py REPO FILE

Opens one file, then sends one workspace symbol search ("Go to Symbol in
Workspace" in VS Code). Standard library only. Linux only (reads /proc).
"""

import json
import subprocess
import sys
import threading
import time
from pathlib import Path

root = Path(sys.argv[1]).resolve()
file = root / sys.argv[2]
server = subprocess.Popen(
    ["ty", "server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
)
answered = threading.Event()


def send(**message):
    body = json.dumps({"jsonrpc": "2.0", **message}).encode()
    server.stdin.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
    server.stdin.flush()


def receive():
    length = 0
    while line := server.stdout.readline().strip():
        name, value = line.split(b":", 1)
        if name.lower() == b"content-length":
            length = int(value)
    return json.loads(server.stdout.read(length)) if length else None


def listen():
    while message := receive():
        if "method" in message and "id" in message:  # the server asks us something
            items = message.get("params", {}).get("items", [])
            is_config = message["method"] == "workspace/configuration"
            send(id=message["id"], result=[{} for _ in items] if is_config else None)
        elif message.get("id") == 2:
            answered.set()


folder = {"uri": root.as_uri(), "name": root.name}
abilities = {"workspace": {"configuration": True, "workspaceFolders": True}}
send(
    id=1,
    method="initialize",
    params={
        "processId": None,
        "rootUri": root.as_uri(),
        "workspaceFolders": [folder],
        "capabilities": abilities,
    },
)
receive()
threading.Thread(target=listen, daemon=True).start()
send(method="initialized", params={})
document = {"uri": file.as_uri(), "languageId": "python", "version": 1, "text": file.read_text()}
send(method="textDocument/didOpen", params={"textDocument": document})

start = time.time()
send(id=2, method="workspace/symbol", params={"query": "add"})
finished = answered.wait(timeout=60)
status = Path(f"/proc/{server.pid}/status").read_text()
peak = next(int(line.split()[1]) for line in status.splitlines() if line.startswith("VmHWM"))
server.kill()
print(f"peak {peak // 1024} MB in {time.time() - start:.1f}s" + ("" if finished else " (no answer)"))
sys.exit(0 if finished else 1)
