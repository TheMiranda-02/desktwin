"""Agente de SecondPanel: vincula, envía datos, controla multimedia y recibe archivos."""
import json
import re
import secrets
import shutil
import socket
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

import psutil

import media

PORT = 8765
TOKEN_FILE = Path.home() / ".secondpanel_token"
DEST = Path.home() / "Downloads" / "SecondPanel"
code = f"{secrets.randbelow(10**6):06d}"
attempts = 0


def same(a, b):
    return secrets.compare_digest(a.encode(), b.encode())


def free_path(name):
    """Nombre seguro y que no pise un archivo existente."""
    name = re.sub(r'[<>:"|?*\x00-\x1f]', "_", Path(name.replace("\\", "/")).name)
    name = name.strip(" .") or "archivo"
    DEST.mkdir(parents=True, exist_ok=True)
    base = Path(name)
    target, n = DEST / name, 1
    while target.exists():
        target = DEST / f"{base.stem} ({n}){base.suffix}"
        n += 1
    return target


class Handler(BaseHTTPRequestHandler):
    timeout = 5

    def log_message(self, *args):
        pass

    def reply(self, status, data=None):
        body = json.dumps(data or {}).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def authorized(self):
        token = TOKEN_FILE.read_text() if TOKEN_FILE.exists() else ""
        sent = self.headers.get("Authorization", "")
        return bool(token) and same(sent, f"Bearer {token}")

    def upload(self):
        query = parse_qs(urlparse(self.path).query)
        name = unquote(query.get("name", [""])[0])
        try:
            size = int(self.headers.get("Content-Length", -1))
        except ValueError:
            size = -1
        if size < 0:
            return self.reply(400)
        target = free_path(name)
        part = target.with_name(target.name + ".part")
        received = 0
        try:
            with open(part, "wb") as out:
                while received < size:
                    chunk = self.rfile.read(min(65536, size - received))
                    if not chunk:
                        raise ConnectionError("envío interrumpido")
                    out.write(chunk)
                    received += len(chunk)
            part.replace(target)
        except OSError:
            part.unlink(missing_ok=True)
            self.close_connection = True
            return
        print(f"Recibido: {target.name}")
        self.reply(200, {"saved": target.name})

    def do_GET(self):
        if not self.authorized():
            return self.reply(401)
        if self.path == "/ping":
            return self.reply(200, {"name": socket.gethostname()})
        if self.path == "/media":
            return self.reply(200, media.now_playing())
        if self.path == "/stats":
            ram = psutil.virtual_memory()
            disk = shutil.disk_usage(Path.home().anchor)
            gb = 1024**3
            return self.reply(200, {
                "ram_used": (ram.total - ram.available) / gb,
                "ram_total": ram.total / gb,
                "disk_used": disk.used / gb,
                "disk_total": disk.total / gb,
            })
        self.reply(404)

    def do_POST(self):
        global code, attempts
        if self.path.startswith("/upload"):
            if not self.authorized():
                return self.reply(401)
            return self.upload()
        if self.path.startswith("/media/"):
            if not self.authorized():
                return self.reply(401)
            key = media.KEYS.get(self.path.removeprefix("/media/"))
            if key is None:
                return self.reply(404)
            media.press(key)
            return self.reply(200)
        if self.path != "/pair":
            return self.reply(404)
        if attempts >= 5:
            return self.reply(429)
        try:
            size = int(self.headers.get("Content-Length", 0))
            if not 0 < size <= 1024:
                raise ValueError
            sent = str(json.loads(self.rfile.read(size))["code"])
        except (ValueError, KeyError, TypeError):
            return self.reply(400)
        if not code or not same(sent, code):
            attempts += 1
            return self.reply(401)
        token = secrets.token_urlsafe(32)
        TOKEN_FILE.write_text(token)
        code = ""
        print("Teléfono vinculado.")
        self.reply(200, {"token": token, "name": socket.gethostname()})


def local_ip():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.connect(("10.255.255.255", 1))
            return s.getsockname()[0]
        except OSError:
            return "127.0.0.1"


if __name__ == "__main__":
    ip = local_ip()
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    server.daemon_threads = True
    print(f"IP: {ip}   Código: {code}")
    try:
        import qrcode

        qr = qrcode.QRCode()
        qr.add_data(f"secondpanel://pair?ip={ip}&port={PORT}&code={code}")
        qr.print_ascii(invert=True)
    except ImportError:
        print("Para ver el QR: pip install qrcode")
    server.serve_forever()