"""Mở bản web trong build/web tại http://localhost:8765."""

from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

WEB = Path(__file__).resolve().parent.parent / 'build' / 'web'


class Handler(SimpleHTTPRequestHandler):
    def end_headers(self):
        # Tên tệp không đổi giữa các lần build, nên trình duyệt phải hỏi lại.
        self.send_header('Cache-Control', 'no-cache')
        super().end_headers()


class Server(ThreadingHTTPServer):
    # Mặc định chỉ cho 5 kết nối chờ. Trình duyệt hỏi nhiều tệp cùng lúc là
    # có tệp bị từ chối, mất tệp font thì trang trống trơn.
    request_queue_size = 256


if __name__ == '__main__':
    Server(
        ('127.0.0.1', 8765), partial(Handler, directory=str(WEB))
    ).serve_forever()
