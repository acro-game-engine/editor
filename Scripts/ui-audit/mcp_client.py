"""Minimal MCP-over-HTTP client for the Acro editor (UI audit driver)."""
import base64, json, os, sys, time, urllib.request

class Editor:
    def __init__(self, config):
        self.config = config
        self.session = None
        self.next_id = 1
        self._load()

    def _load(self):
        c = json.load(open(self.config))
        self.url = c.get("url") or c.get("endpoint")
        self.token = c.get("token")
        if not self.url:
            raise SystemExit(f"no url in {self.config}: {c}")

    def _post(self, payload):
        headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream",
                   "Authorization": f"Bearer {self.token}"}
        if self.session:
            headers["Mcp-Session-Id"] = self.session
        req = urllib.request.Request(self.url, json.dumps(payload).encode(), headers)
        with urllib.request.urlopen(req, timeout=900) as r:
            sid = r.headers.get("Mcp-Session-Id")
            if sid:
                self.session = sid
            body = r.read().decode()
            ctype = r.headers.get("Content-Type", "")
        if not body.strip():
            return None
        if "event-stream" in ctype:
            data = [l[5:].strip() for l in body.splitlines() if l.startswith("data:")]
            return json.loads(data[-1]) if data else None
        return json.loads(body)

    def initialize(self):
        r = self._post({"jsonrpc": "2.0", "id": self._id(), "method": "initialize",
                        "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                                   "clientInfo": {"name": "ui-audit", "version": "1"}}})
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized"})
        return r

    def _id(self):
        self.next_id += 1
        return self.next_id

    def call(self, name, args=None, quiet=False):
        r = self._post({"jsonrpc": "2.0", "id": self._id(), "method": "tools/call",
                        "params": {"name": name, "arguments": args or {}}})
        if r is None:
            return None
        if "error" in r:
            if not quiet: print(f"  ! {name}: {r['error'].get('message')}", file=sys.stderr)
            return {"error": r["error"].get("message")}
        res = r.get("result", {})
        if res.get("isError"):
            text = " ".join(c.get("text", "") for c in res.get("content", []))
            if not quiet: print(f"  ! {name}: {text[:300]}", file=sys.stderr)
            return {"error": text}
        return res

    def result(self, name, args=None, quiet=False):
        """Structured result (or parsed text)."""
        res = self.call(name, args, quiet)
        if not res or "error" in res:
            return res
        if "structuredContent" in res:
            return res["structuredContent"]
        for c in res.get("content", []):
            if c.get("type") == "text":
                try: return json.loads(c["text"])
                except Exception: return {"text": c["text"]}
        return res

    def shot(self, path, source="window", **kw):
        res = self.call("view.screenshot", dict(source=source, **kw))
        if not res or "error" in res:
            return False
        for c in res.get("content", []):
            if c.get("type") == "image":
                open(path, "wb").write(base64.b64decode(c["data"]))
                return True
        print(f"  ! no image for {path}", file=sys.stderr)
        return False

def wait_for(path, seconds=600):
    end = time.time() + seconds
    while time.time() < end:
        if os.path.exists(path):
            try:
                json.load(open(path)); return
            except Exception: pass
        time.sleep(1)
    raise SystemExit(f"timed out waiting for {path}")
