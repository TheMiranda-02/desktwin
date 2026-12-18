"""Agente de SecondPanel: conexión cifrada (HTTPS), vinculación por QR y recepción de archivos."""
import datetime
import hashlib
import json
import re
import secrets
import shutil
import socket
import ssl
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

import psutil
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import NameOID

import media

PORT = 8765
HOME = Path.home()
CONFIG = HOME / ".secondpanel"
CERT_FILE, KEY_FILE = CONFIG / "cert.pem", CONFIG / "key.pem"
TOKEN_FILE = HOME / ".secondpanel_token"
DEST = HOME / "Downloads" / "SecondPanel"
code = f"{secrets.randbelow(10**6):06d}"
attempts = 0


def same(a, b):
    return secrets.compare_digest(a.encode(), b.encode())


def load_certificate():
    """Crea (una sola vez) el certificado propio de esta PC y devuelve su huella."""
    if not (CERT_FILE.exists() and KEY_FILE.exists()):
        CONFIG.mkdir(exist_ok=True)
        key = ec.generate_private_key(ec.SECP256R1())
        name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "SecondPanel")])
        now = datetime.datetime.now(datetime.timezone.utc)
        cert = (
            x509.CertificateBuilder()
            .subject_name(name)
            .issuer_name(name)
            .public_key(key.public_key())
            .serial_number(x509.random_serial_number())
            .not_valid_before(now - datetime.timedelta(days=1))
            .not_valid_after(now + datetime.timedelta(days=3650))
            .sign(key, hashes.SHA256())
        )
        KEY_FILE.write_bytes(key.private_bytes(
            serialization.Encoding.PEM,
            serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption(),
        ))
        CERT_FILE.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    der = x509.load_pem_x509_certificate(CERT_FILE.read_bytes()).public_bytes(
        serialization.Encoding.DER)
    return hashlib.sha256(der).hexdigest()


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
        if self.path == "/media/cover":
            data, content_type = media.get_cover()
            if not data:
                return self.reply(404)
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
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


class Server(ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, request, client_address):
        # Conexiones que no hablan TLS o se cortan: ruido normal, no se muestra.
        if not isinstance(sys.exc_info()[1], (OSError, ValueError)):
            super().handle_error(request, client_address)


def local_ip():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.connect(("10.255.255.255", 1))
            return s.getsockname()[0]
        except OSError:
            return "127.0.0.1"


if __name__ == "__main__":
    fingerprint = load_certificate()
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    context.load_cert_chain(CERT_FILE, KEY_FILE)

    server = Server(("0.0.0.0", PORT), Handler)
    # El saludo TLS se hace en el hilo de cada conexión, no en el principal.
    server.socket = context.wrap_socket(
        server.socket, server_side=True, do_handshake_on_connect=False)

    ip = local_ip()
    print(f"IP: {ip}   Código: {code}")
    print(f"Huella: {fingerprint}")
    try:
        import qrcode

        qr = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_L)
        qr.add_data(f"secondpanel://pair?ip={ip}&port={PORT}&code={code}&fp={fingerprint}")
        qr.print_ascii(invert=True)
    except ImportError:
        print("Para ver el QR: pip install qrcode")
    server.serve_forever()