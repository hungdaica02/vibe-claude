"""Mở app đã build cho máy này và các máy cùng Wi-Fi.

  python tool/serve.py [cổng]          máy này + Wi-Fi nhà
  python tool/serve.py --chi-may-nay   chỉ máy này

Chỉ phục vụ thư mục build/web, chỉ đọc.
"""
import functools, http.server, os, re, socket, sys, webbrowser

class Server(http.server.ThreadingHTTPServer):
    request_queue_size = 128  # mặc định 5: trình duyệt tải nhiều hình cùng lúc sẽ bị từ chối
    allow_reuse_address = False
    def handle_error(self, request, client_address):
        if not isinstance(sys.exc_info()[1], ConnectionError):  # bé chuyển trang khi đang tải
            super().handle_error(request, client_address)

class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-cache')
        self.send_header('Accept-Ranges', 'bytes')
        super().end_headers()
    def translate_path(self, path):  # giọng giảng nằm ở voice/ của dự án, không chép vào bản build
        m = re.fullmatch(r'/voice/(\w+\.mp3)', path.split('?')[0])
        return os.path.join(self.directory, '..', '..', 'voice', m[1]) if m else super().translate_path(path)
    def log_message(self, *a):
        pass
    def list_directory(self, path):
        self.send_error(404)
    def do_GET(self):
        # Safari trên iPad/iPhone chỉ phát audio nếu máy chủ trả từng đoạn (HTTP Range)
        m = re.fullmatch(r'bytes=(\d*)-(\d*)', self.headers.get('Range', ''))
        path = self.translate_path(self.path)
        if not m or not any(m.groups()) or not os.path.isfile(path):
            return super().do_GET()
        size = os.path.getsize(path)
        if m[1]:
            a, b = int(m[1]), min(int(m[2] or size - 1), size - 1)
        else:
            a, b = max(0, size - int(m[2])), size - 1
        if a > b:
            self.send_response(416); self.send_header('Content-Range', f'bytes */{size}')
            self.send_header('Content-Length', '0'); self.end_headers(); return
        self.send_response(206)
        self.send_header('Content-Type', self.guess_type(path))
        self.send_header('Content-Range', f'bytes {a}-{b}/{size}')
        self.send_header('Content-Length', str(b - a + 1))
        self.end_headers()
        with open(path, 'rb') as f:
            f.seek(a); left = b - a + 1
            while left > 0 and (d := f.read(min(65536, left))):
                self.wfile.write(d); left -= len(d)

def lan_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(('192.0.2.1', 9))  # chỉ để hỏi Windows dùng card mạng nào, không gửi gì
        return s.getsockname()[0]
    except OSError:
        return None
    finally:
        s.close()

if __name__ == '__main__':
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'web')
    if not os.path.exists(os.path.join(root, 'index.html')):
        sys.exit('Chua build. Chay: flutter build web --release --no-web-resources-cdn')
    local = '--chi-may-nay' in sys.argv
    port = next((int(a) for a in sys.argv[1:] if a.isdigit()), 8899)
    try:
        srv = Server(('127.0.0.1' if local else '0.0.0.0', port), functools.partial(Handler, directory=root))
    except OSError:
        sys.exit(f'Cong {port} dang ban. Co the app da mo san o cua so khac.')
    print(f'\n  May nay:              http://localhost:{port}')
    ip = None if local else lan_ip()
    if ip:
        print(f'  May tinh bang (Wi-Fi): http://{ip}:{port}')
        print('\n  Neu Windows hoi tuong lua: bam "Allow access" (Cho phep).')
    print('\n  Dong cua so nay de tat.', flush=True)
    webbrowser.open(f'http://localhost:{port}')
    srv.serve_forever()
