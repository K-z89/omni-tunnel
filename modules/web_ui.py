#!/usr/bin/env python3
# ==============================================================================
#  OMNI-TUNNEL :: Zero-Dependency Dark Matte Web Dashboard
#  Theme: Pure Matte Black & Warm Cream | Flat Cards | Poppins Typography
# ==============================================================================
import base64
import json
import os
import subprocess
import urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer

SERVICES = [
    ("backhaul", "Backhaul", "Reverse TCP/WS/Mux"),
    ("rathole", "Rathole", "Rust Reverse + Noise"),
    ("frps", "FRP Server", "Fast Reverse Proxy"),
    ("frpc", "FRP Client", "Fast Reverse Proxy"),
    ("gost", "GOST", "Multi-Hop / Relay"),
    ("chisel", "Chisel", "HTTP/WebSocket Tunnel"),
    ("realm", "Realm", "Rust Port Forwarder"),
    ("bore", "Bore", "Minimal TCP Reverse"),
    ("omni-ssh", "SSH Tunnel", "Persistent SSH"),
    ("omni-socat", "Socat Relay", "TCP4 Forwarder"),
    ("gre1", "GRE Tunnel", "Kernel L3 + NAT"),
    ("ipip1", "IPIP Tunnel", "Kernel IP-in-IP"),
    ("sit1", "SIT (6in4)", "IPv6 over IPv4"),
    ("vxlan0", "VXLAN", "L2 UDP Overlay"),
    ("wg-quick@wg0", "WireGuard", "Kernel UDP VPN"),
    ("tailscaled", "Tailscale", "Mesh VPN"),
    ("zerotier-one", "ZeroTier", "Virtual LAN"),
    ("hysteria-server", "Hysteria2", "QUIC/UDP High-Loss"),
    ("xray", "Xray-core", "VLESS + Reality"),
    ("sing-box", "Sing-box", "Universal Core"),
    ("ss-rust", "Shadowsocks", "AEAD-2022"),
    ("cloudflared", "Cloudflared", "Zero-Trust Tunnel"),
]

def run_cmd(cmd, timeout=8):
    try:
        res = subprocess.run(cmd, shell=False, capture_output=True, text=True, timeout=timeout)
        return res.stdout.strip() or res.stderr.strip()
    except Exception as e:
        return str(e)

def get_service_status(svc):
    out = run_cmd(["systemctl", "is-active", f"{svc}.service"])
    if out == "active":
        return "ACTIVE"
    exists = run_cmd(["systemctl", "list-unit-files", f"{svc}.service"])
    if f"{svc}.service" in exists:
        return "STOPPED"
    return "OFF"

def get_bench_log():
    path = "/var/log/omni-tunnel/benchmark.log"
    if not os.path.exists(path):
        return "No benchmark history yet. Run Option 35 or click Benchmark."
    try:
        with open(path, "r", encoding="utf-8") as f:
            lines = f.readlines()[-12:]
        return "".join(lines).strip()
    except Exception as e:
        return str(e)

def get_system_stats():
    cc = run_cmd(["sysctl", "-n", "net.ipv4.tcp_congestion_control"])
    uptime = run_cmd(["uptime", "-p"])
    load = os.getloadavg() if hasattr(os, "getloadavg") else (0, 0, 0)
    return {
        "congestion": cc or "unknown",
        "uptime": uptime or "-",
        "load": f"{load[0]:.2f} / {load[1]:.2f} / {load[2]:.2f}",
    }

HTML_PAGE = '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>OMNI-TUNNEL :: Dashboard</title>
<link rel="preconnect" href="https://fonts.googleapis.com" />
<link href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700&display=swap" rel="stylesheet" />
<style>
  :root {
    --bg: #0A0A0A;
    --surface: #141414;
    --surface-hover: #1C1C1C;
    --border: #262626;
    --cream: #F5F0E6;
    --cream-dim: #A69F91;
    --green: #38C172;
    --amber: #E5A93B;
    --red: #E05252;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    background: var(--bg);
    color: var(--cream);
    font-family: 'Poppins', -apple-system, BlinkMacSystemFont, sans-serif;
    min-height: 100vh;
    padding: 24px;
    line-height: 1.5;
  }
  .container { max-width: 1200px; margin: 0 auto; }
  header {
    display: flex; flex-wrap: wrap; justify-content: space-between; align-items: center;
    border-bottom: 1px solid var(--border); padding-bottom: 18px; margin-bottom: 24px; gap: 12px;
  }
  .brand h1 { font-size: 22px; font-weight: 700; letter-spacing: 2px; color: var(--cream); }
  .brand p { font-size: 12px; color: var(--cream-dim); }
  .actions { display: flex; gap: 10px; flex-wrap: wrap; }
  button {
    background: var(--surface); color: var(--cream); border: 1px solid var(--border);
    padding: 8px 14px; border-radius: 6px; font-family: inherit; font-size: 12px;
    font-weight: 500; cursor: pointer; transition: background 0.15s, border-color 0.15s;
  }
  button:hover { background: var(--surface-hover); border-color: var(--cream-dim); }
  button.primary { background: var(--cream); color: #0A0A0A; border-color: var(--cream); font-weight: 600; }
  button.primary:hover { opacity: 0.9; }
  button.danger:hover { border-color: var(--red); color: var(--red); }

  .stats-row {
    display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
    gap: 14px; margin-bottom: 24px;
  }
  .stat-card {
    background: var(--surface); border: 1px solid var(--border); border-radius: 8px;
    padding: 16px;
  }
  .stat-label { font-size: 11px; text-transform: uppercase; letter-spacing: 1px; color: var(--cream-dim); }
  .stat-value { font-size: 18px; font-weight: 600; margin-top: 4px; color: var(--cream); }

  .section-title {
    font-size: 13px; text-transform: uppercase; letter-spacing: 1.5px;
    color: var(--cream-dim); margin: 22px 0 12px;
  }
  .grid {
    display: grid; grid-template-columns: repeat(auto-fill, minmax(270px, 1fr));
    gap: 14px;
  }
  .card {
    background: var(--surface); border: 1px solid var(--border); border-radius: 8px;
    padding: 16px; display: flex; flex-direction: column; justify-content: space-between; gap: 14px;
  }
  .card-head { display: flex; justify-content: space-between; align-items: flex-start; gap: 8px; }
  .card-title { font-size: 15px; font-weight: 600; color: var(--cream); }
  .card-desc { font-size: 12px; color: var(--cream-dim); margin-top: 2px; }
  .badge {
    font-size: 10px; font-weight: 600; padding: 3px 8px; border-radius: 4px;
    letter-spacing: 0.6px; border: 1px solid var(--border); white-space: nowrap;
  }
  .badge.ACTIVE { color: var(--green); border-color: rgba(56, 193, 114, 0.35); background: rgba(56, 193, 114, 0.08); }
  .badge.STOPPED { color: var(--amber); border-color: rgba(229, 169, 59, 0.35); background: rgba(229, 169, 59, 0.08); }
  .badge.OFF { color: var(--cream-dim); background: #101010; }
  .card-btns { display: flex; gap: 6px; flex-wrap: wrap; }
  .card-btns button { padding: 5px 10px; font-size: 11px; flex: 1; }

  .log-box {
    background: #0F0F0F; border: 1px solid var(--border); border-radius: 8px;
    padding: 16px; font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 12px; color: var(--cream-dim); white-space: pre-wrap; max-height: 280px; overflow-y: auto;
  }
  .modal-bg {
    position: fixed; inset: 0; background: rgba(0, 0, 0, 0.8);
    display: none; align-items: center; justify-content: center; padding: 20px; z-index: 50;
  }
  .modal-bg.open { display: flex; }
  .modal {
    background: var(--surface); border: 1px solid var(--border); border-radius: 8px;
    width: 100%; max-width: 760px; padding: 20px;
  }
  .modal-head { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; }
</style>
</head>
<body>
<div class="container">
  <header>
    <div class="brand">
      <h1>OMNI-TUNNEL</h1>
      <p>Universal Multi-Protocol Tunnel Orchestrator · Live Control Plane</p>
    </div>
    <div class="actions">
      <button onclick="applyTune()">Apply BBR Tuning</button>
      <button class="primary" onclick="refreshData()">Refresh Status</button>
    </div>
  </header>

  <div class="stats-row">
    <div class="stat-card"><div class="stat-label">Active Services</div><div class="stat-value" id="stat-active">-</div></div>
    <div class="stat-card"><div class="stat-label">Congestion Control</div><div class="stat-value" id="stat-cc">-</div></div>
    <div class="stat-card"><div class="stat-label">System Load</div><div class="stat-value" id="stat-load">-</div></div>
    <div class="stat-card"><div class="stat-label">Uptime</div><div class="stat-value" id="stat-up" style="font-size:14px;">-</div></div>
  </div>

  <div class="section-title">Managed Tunnel Services</div>
  <div class="grid" id="svc-grid"></div>

  <div class="section-title">Recent Benchmark Winners</div>
  <div class="log-box" id="bench-log">Loading...</div>
</div>

<div class="modal-bg" id="log-modal">
  <div class="modal">
    <div class="modal-head">
      <strong id="modal-title">Service Logs</strong>
      <button onclick="closeModal()">Close</button>
    </div>
    <div class="log-box" id="modal-body" style="max-height:420px;"></div>
  </div>
</div>

<script>
async function refreshData() {
  const res = await fetch('/api/status');
  const data = await res.json();
  document.getElementById('stat-active').textContent = data.active_count + ' / ' + data.services.length;
  document.getElementById('stat-cc').textContent = data.system.congestion.toUpperCase();
  document.getElementById('stat-load').textContent = data.system.load;
  document.getElementById('stat-up').textContent = data.system.uptime;
  document.getElementById('bench-log').textContent = data.benchmark_log;

  const grid = document.getElementById('svc-grid');
  grid.innerHTML = '';
  data.services.forEach(s => {
    const el = document.createElement('div');
    el.className = 'card';
    el.innerHTML = `
      <div class="card-head">
        <div>
          <div class="card-title">${s.label}</div>
          <div class="card-desc">${s.desc} · <code>${s.id}</code></div>
        </div>
        <span class="badge ${s.status}">${s.status}</span>
      </div>
      <div class="card-btns">
        <button onclick="svcAction('${s.id}', 'start')">Start</button>
        <button onclick="svcAction('${s.id}', 'restart')">Restart</button>
        <button class="danger" onclick="svcAction('${s.id}', 'stop')">Stop</button>
        <button onclick="viewLogs('${s.id}')">Logs</button>
      </div>
    `;
    grid.appendChild(el);
  });
}

async function svcAction(svc, act) {
  await fetch(`/api/action?svc=${encodeURIComponent(svc)}&act=${encodeURIComponent(act)}`, { method: 'POST' });
  setTimeout(refreshData, 400);
}

async function viewLogs(svc) {
  document.getElementById('modal-title').textContent = `Logs: ${svc}`;
  document.getElementById('modal-body').textContent = 'Loading...';
  document.getElementById('log-modal').classList.add('open');
  const res = await fetch(`/api/logs?svc=${encodeURIComponent(svc)}`);
  document.getElementById('modal-body').textContent = await res.text();
}

async function applyTune() {
  const res = await fetch('/api/tune', { method: 'POST' });
  alert(await res.text());
  refreshData();
}

function closeModal() { document.getElementById('log-modal').classList.remove('open'); }
refreshData();
setInterval(refreshData, 10000);
</script>
</body>
</html>
'''

class OmniHandler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        return

    def _send(self, code, body, content_type="text/html; charset=utf-8"):
        data = body.encode("utf-8") if isinstance(body, str) else body
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _check_auth(self):
        user = os.environ.get("OMNI_WEB_USER", "").strip()
        pwd = os.environ.get("OMNI_WEB_PASS", "").strip()
        if not user or not pwd:
            return True
        auth_header = self.headers.get("Authorization", "")
        if not auth_header.startswith("Basic "):
            self._send_auth_required()
            return False
        try:
            decoded = base64.b64decode(auth_header[6:]).decode("utf-8")
            u, p = decoded.split(":", 1)
            if u == user and p == pwd:
                return True
        except Exception:
            pass
        self._send_auth_required()
        return False

    def _send_auth_required(self):
        self.send_response(401)
        self.send_header("WWW-Authenticate", 'Basic realm="Omni-Tunnel Dashboard"')
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        body = b"Authentication required."
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self._check_auth():
            return
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/":
            return self._send(200, HTML_PAGE)
        if parsed.path == "/api/status":
            svc_list = []
            active_count = 0
            for sid, label, desc in SERVICES:
                st = get_service_status(sid)
                if st == "ACTIVE":
                    active_count += 1
                svc_list.append({"id": sid, "label": label, "desc": desc, "status": st})
            payload = {
                "active_count": active_count,
                "services": svc_list,
                "system": get_system_stats(),
                "benchmark_log": get_bench_log(),
            }
            return self._send(200, json.dumps(payload), "application/json")
        if parsed.path == "/api/logs":
            qs = urllib.parse.parse_qs(parsed.query)
            svc = qs.get("svc", [""])[0]
            allowed = {s[0] for s in SERVICES}
            if svc not in allowed:
                return self._send(400, "Invalid service", "text/plain")
            out = run_cmd(["journalctl", "-u", f"{svc}.service", "-n", "50", "--no-pager"])
            return self._send(200, out or "No logs found.", "text/plain; charset=utf-8")
        return self._send(404, "Not found", "text/plain")

    def do_POST(self):
        if not self._check_auth():
            return
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/api/action":
            qs = urllib.parse.parse_qs(parsed.query)
            svc = qs.get("svc", [""])[0]
            act = qs.get("act", [""])[0]
            allowed_svc = {s[0] for s in SERVICES}
            if svc not in allowed_svc or act not in {"start", "stop", "restart"}:
                return self._send(400, "Invalid request", "text/plain")
            out = run_cmd(["systemctl", act, f"{svc}.service"])
            return self._send(200, out or "OK", "text/plain")
        if parsed.path == "/api/tune":
            script_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
            out = run_cmd(["bash", os.path.join(script_dir, "omni-tunnel.sh"), "--tune"], timeout=15)
            return self._send(200, out or "BBR tuning applied.", "text/plain")
        return self._send(404, "Not found", "text/plain")

def main():
    port = int(os.environ.get("OMNI_WEB_PORT", "8090"))
    host = os.environ.get("OMNI_WEB_HOST", "0.0.0.0")
    server = HTTPServer((host, port), OmniHandler)
    print(f"Omni-Tunnel Web UI running at http://{host}:{port}")
    server.serve_forever()

if __name__ == "__main__":
    main()
