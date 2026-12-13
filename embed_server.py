#!/usr/bin/env python3
"""Tiny OpenAI-compatible /embeddings proxy backed by sentence-transformers."""
import json
import os
import sys
import threading
import traceback
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler

# Force local model cache
os.environ.setdefault("SENTENCE_TRANSFORMERS_HOME", r"C:\Users\yuni\.cache\torch\sentence_transformers")

MODEL_NAME = os.environ.get("EMBED_MODEL", "all-MiniLM-L6-v2")
_model = None
_model_lock = threading.Lock()


def get_model():
    global _model
    if _model is None:
        # shortcut: lock held during load serializes first requests; the load
        # is one-time (~40s cold). Upgrade path: load in main before bind (already done).
        with _model_lock:
            if _model is None:
                from sentence_transformers import SentenceTransformer
                print(f"Loading embedding model: {MODEL_NAME}", flush=True)
                _model = SentenceTransformer(MODEL_NAME)
                print(f"Model loaded", flush=True)
    return _model


class Handler(BaseHTTPRequestHandler):
    # Bare TCP probes (connect, send nothing) park a thread in readline()
    # forever; a timeout reaps them. Protocol is HTTP/1.1 keep-alive capable.
    timeout = 10
    def _json(self, obj, status=200):
        out = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    def do_POST(self):
        try:
            if self.path != "/v1/embeddings":
                self.send_error(404)
                return
            length = int(self.headers.get("Content-Length", 0))
            body = json.loads(self.rfile.read(length))
            inp = body.get("input", "")
            if isinstance(inp, str):
                inp = [inp]
            embeddings = get_model().encode(inp, show_progress_bar=False)
            resp = {
                "object": "list",
                "data": [
                    {"object": "embedding", "index": i, "embedding": emb.tolist()}
                    for i, emb in enumerate(embeddings)
                ],
                "model": MODEL_NAME,
                "usage": {"prompt_tokens": 0, "total_tokens": 0},
            }
            self._json(resp)
        except Exception as exc:
            sys.stderr.write(f"[embed] request error: {exc}\n")
            sys.stderr.write(traceback.format_exc() + "\n")
            sys.stderr.flush()
            try:
                self._json({"error": str(exc)}, status=500)
            except Exception:
                pass

    def do_GET(self):
        if self.path == "/v1/models":
            self._json({
                "object": "list",
                "data": [{
                    "id": MODEL_NAME,
                    "object": "model",
                    "created": 0,
                    "owned_by": "local",
                }]
            })
        elif self.path == "/health":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"OK")
        else:
            self.send_error(404)

    def log_message(self, fmt, *args):
        sys.stderr.write("[embed] " + (fmt % args) + "\n")


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8001
    get_model()  # load once at startup, never in a request thread
    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    server.daemon_threads = True
    server.block_on_close = False  # shortcut: threads are daemons; don't join parked probes on shutdown
    print(f"Embedding server listening on :{port}", flush=True)
    server.serve_forever()
