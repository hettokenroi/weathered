from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

WEB = Path(__file__).resolve().parent.parent / "build" / "web"
PORT = 8765


class Handler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


class Server(ThreadingHTTPServer):
    request_queue_size = 256


if __name__ == "__main__":
    handler = partial(Handler, directory=str(WEB))
    Server(("127.0.0.1", PORT), handler).serve_forever()
