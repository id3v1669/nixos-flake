#!/usr/bin/env python3

import ipaddress
import json
import os
import re
import sys
import tempfile
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

STATE = os.environ.get("LANREG_DIR", "/var/lib/lanreg")
PEERS = json.loads(os.environ.get("LANREG_PEERS", "{}"))
NAME_RE = re.compile(r"^[a-z0-9-]{1,32}$")
MAX_BODY = 64


def valid_value(value):
    if value == "none":
        return True
    try:
        net = ipaddress.ip_interface(value)
    except ValueError:
        return False
    return net.version == 4 and "/" in value


class Handler(BaseHTTPRequestHandler):
    server_version = "lanreg/1"

    def _name(self):
        name = self.path.strip("/")
        return name if NAME_RE.match(name) else None

    def _reply(self, code, text=""):
        data = text.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        name = self._name()
        if name is None:
            return self._reply(400, "bad name\n")
        try:
            with open(os.path.join(STATE, name), encoding="utf-8") as fh:
                return self._reply(200, fh.read())
        except FileNotFoundError:
            return self._reply(404, "unknown\n")

    def do_PUT(self):
        name = self._name()
        if name is None or name not in PEERS:
            return self._reply(404, "unknown name\n")
        if self.client_address[0] != PEERS[name]:
            return self._reply(403, "only the owner may update its entry\n")
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            length = -1
        if not 0 < length <= MAX_BODY:
            return self._reply(400, "bad length\n")
        value = self.rfile.read(length).decode("ascii", "replace").strip()
        if not valid_value(value):
            return self._reply(400, "expected a.b.c.d/len or none\n")
        line = f"{value} {int(time.time())}\n"
        fd, tmp = tempfile.mkstemp(dir=STATE, prefix=f".{name}.")
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(line)
        os.chmod(tmp, 0o644)
        os.replace(tmp, os.path.join(STATE, name))
        return self._reply(200, line)

    do_POST = do_PUT

    def log_message(self, fmt, *args):
        sys.stderr.write(f"{self.client_address[0]} {fmt % args}\n")


def main():
    port = int(os.environ.get("LANREG_PORT", "8473"))
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()


if __name__ == "__main__":
    main()
