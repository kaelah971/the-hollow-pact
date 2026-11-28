# Serves build/web with the headers Godot web builds like (COOP/COEP harmless with threads off).
import http.server, socketserver, sys, os
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8060
os.chdir(os.path.join(os.path.dirname(__file__), "..", "build", sys.argv[2] if len(sys.argv) > 2 else "web"))
class H(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()
H.extensions_map.update({".wasm": "application/wasm", ".pck": "application/octet-stream"})
socketserver.ThreadingTCPServer.allow_reuse_address = True
with socketserver.ThreadingTCPServer(("127.0.0.1", PORT), H) as s:
    print("serving on http://127.0.0.1:%d" % PORT); s.serve_forever()
