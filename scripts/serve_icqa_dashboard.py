"""Local read-only ICQA dashboard server. Do not expose publicly without auth."""
import json
import os
from datetime import date, datetime
from decimal import Decimal
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

import psycopg
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parents[1]
HOME_PAGE = ROOT / "web" / "index.html"
PAGE = ROOT / "web" / "icqa" / "index.html"
OPERATIONS_PAGE = ROOT / "web" / "operations" / "index.html"
RECEIVING_PAGE = ROOT / "web" / "receiving" / "index.html"


def fetch_dashboard(connection_string):
    with psycopg.connect(connection_string, row_factory=dict_row) as conn:
        with conn.cursor() as cursor:
            cursor.execute("BEGIN READ ONLY")
            cursor.execute("SELECT * FROM ghost.icqa_dashboard_summary")
            summary = cursor.fetchone()
            cursor.execute("SELECT * FROM ghost.icqa_daily_metrics ORDER BY operating_date")
            daily = cursor.fetchall()
            cursor.execute("""SELECT * FROM ghost.icqa_open_investigations
                           ORDER BY counted_at DESC, cycle_count_id DESC LIMIT 250""")
            investigations = cursor.fetchall()
            return {"summary": summary, "daily": daily, "investigations": investigations}


def fetch_operations(connection_string):
    with psycopg.connect(connection_string, row_factory=dict_row) as conn:
        with conn.cursor() as cursor:
            cursor.execute("BEGIN READ ONLY")
            cursor.execute("SELECT * FROM ghost.operations_dashboard_summary")
            summary = cursor.fetchone()
            cursor.execute("SELECT * FROM ghost.operations_dashboard_daily ORDER BY operating_date")
            daily = cursor.fetchall()
            return {"summary": summary, "daily": daily}


def fetch_receiving(connection_string):
    with psycopg.connect(connection_string, row_factory=dict_row) as conn:
        with conn.cursor() as cursor:
            cursor.execute("BEGIN READ ONLY")
            cursor.execute("SELECT * FROM ghost.receiving_dashboard_summary")
            summary = cursor.fetchone()
            cursor.execute("SELECT * FROM ghost.receiving_daily_metrics ORDER BY operating_date")
            daily = cursor.fetchall()
            cursor.execute("SELECT * FROM ghost.receiving_po_status ORDER BY expected_delivery_on, purchase_order_id LIMIT 250")
            purchase_orders = cursor.fetchall()
            return {"summary": summary, "daily": daily, "purchase_orders": purchase_orders}


def json_default(value):
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    if isinstance(value, Decimal):
        return float(value)
    raise TypeError(f"Unsupported JSON type: {type(value).__name__}")


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/":
            content = HOME_PAGE.read_bytes()
            mime = "text/html; charset=utf-8"
        elif path in ("/icqa", "/icqa/"):
            content = PAGE.read_bytes()
            mime = "text/html; charset=utf-8"
        elif path in ("/operations", "/operations/"):
            content = OPERATIONS_PAGE.read_bytes()
            mime = "text/html; charset=utf-8"
        elif path in ("/receiving", "/receiving/"):
            content = RECEIVING_PAGE.read_bytes()
            mime = "text/html; charset=utf-8"
        elif path == "/api/receiving":
            try:
                content = json.dumps(fetch_receiving(os.environ["DATABASE_URL"]),
                                     default=json_default).encode()
                mime = "application/json"
            except (KeyError, psycopg.Error):
                self.send_error(503, "Receiving database or views unavailable")
                return
        elif path == "/api/operations":
            try:
                content = json.dumps(fetch_operations(os.environ["DATABASE_URL"]),
                                     default=json_default).encode()
                mime = "application/json"
            except (KeyError, psycopg.Error):
                self.send_error(503, "Operations database or views unavailable")
                return
        elif path == "/api/icqa":
            try:
                content = json.dumps(fetch_dashboard(os.environ["DATABASE_URL"]),
                                     default=json_default).encode()
                mime = "application/json"
            except (KeyError, psycopg.Error) as exc:
                self.send_error(503, "ICQA database or views unavailable")
                return
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)


if __name__ == "__main__":
    port = int(os.getenv("ICQA_PORT", "8765"))
    print(f"ICQA local dashboard: http://127.0.0.1:{port}")
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
