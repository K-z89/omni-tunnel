<div align="center">

<br />

```
   ██████╗ ███╗   ███╗███╗   ██╗██╗    ████████╗██╗   ██╗███╗   ██╗███╗   ██╗███████╗██╗     
  ██╔═══██╗████╗ ████║████╗  ██║██║    ╚══██╔══╝██║   ██║████╗  ██║████╗  ██║██╔════╝██║     
  ██║   ██║██╔████╔██║██╔██╗ ██║██║       ██║   ██║   ██║██╔██╗ ██║██╔██╗ ██║█████╗  ██║     
  ██║   ██║██║╚██╔╝██║██║╚██╗██║██║       ██║   ██║   ██║██║╚██╗██║██║╚██╗██║██╔══╝  ██║     
  ╚██████╔╝██║ ╚═╝ ██║██║ ╚████║██║       ██║   ╚██████╔╝██║ ╚████║██║ ╚████║███████╗███████╗
   ╚═════╝ ╚═╝     ╚═╝╚═╝  ╚═══╝╚═╝       ╚═╝    ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═══╝╚══════╝╚══════╝
```

<h3>Universal Multi-Protocol Linux Tunnel Orchestrator</h3>

<p>
  <strong>31 Tunnel &amp; VPN Engines</strong> · <strong>Iran–Kharej Relay Stack</strong> · <strong>Kernel L2/L3</strong> · <strong>BBR &amp; MTU Lab</strong> · <strong>Unified systemd Dashboard</strong>
</p>

<p>
  <img alt="Platform" src="https://img.shields.io/badge/Platform-Linux-0A0A0A?style=for-the-badge&logo=linux&logoColor=F5F0E6" />
  <img alt="Shell" src="https://img.shields.io/badge/Engine-Bash-0A0A0A?style=for-the-badge&logo=gnubash&logoColor=F5F0E6" />
  <img alt="Arch" src="https://img.shields.io/badge/Arch-x86__64%20%7C%20arm64%20%7C%20armv7l-0A0A0A?style=for-the-badge" />
  <img alt="License" src="https://img.shields.io/badge/License-MIT-0A0A0A?style=for-the-badge" />
</p>

<p>
  <a href="#quick-start">Quick Start</a> •
  <a href="#protocol-matrix">Protocol Matrix</a> •
  <a href="#architecture">Architecture</a> •
  <a href="#two-server-deployment-blueprint">Deployment Blueprint</a> •
  <a href="#optimization--diagnostics">Tuning &amp; MTU</a> •
  <a href="#operations--troubleshooting">Troubleshooting</a>
</p>

</div>

---

## Overview

**Omni-Tunnel** consolidates reverse tunnels, Iran–abroad relay stacks, kernel Layer 2/3 encapsulation, classic and mesh VPNs, encrypted anti-censorship transports, and Linux network tuning into a single modular terminal interface.

Instead of juggling dozens of scattered installers and conflicting unit files, every protocol lives in a clean Bash module, pulls the latest compatible release directly from GitHub via the `/releases/latest` API (no hardcoded versions), and registers itself as a managed `systemd` service with high file-descriptor limits and automatic restarts.

### Key Capabilities

| Capability | Details |
| :--- | :--- |
| **Modular Architecture** | Split across `core/` and four protocol/operations modules under `modules/` |
| **No Hardcoded Versions** | Fetches latest binaries dynamically for `x86_64`, `aarch64`, and `armv7l` |
| **Native `systemd` Control** | Live `ON` / `STOP` / `OFF` status badges, restart, stop, start, `journalctl` tail, and clean unit removal |
| **Automated Firewall Hooks** | Optional `UFW` port allow prompts whenever a tunnel binds a public listener |
| **Kernel Performance Tuning** | One-shot `sysctl` profile for `BBR`, `fq`, 64 MB socket buffers, IPv4/IPv6 forwarding, and `tcp_mtu_probing` |
| **Binary-Search MTU Finder** | Automated ICMP Don't-Fragment probe outputting recommended MTUs for GRE, IPIP/SIT, WireGuard, and VXLAN |

---

## Quick Start

```bash
unzip omni-tunnel.zip
cd omni-tunnel
chmod +x omni-tunnel.sh core/*.sh modules/*.sh
sudo ./omni-tunnel.sh
```

> **Requirements:** Root privileges (`sudo`), a `systemd`-based Linux distribution (`Debian`/`Ubuntu` with `apt-get`, or `RHEL`/`Fedora` with `dnf`/`yum`), and outbound access to GitHub for fetching latest binaries. Base dependencies (`curl`, `wget`, `unzip`, `tar`, `iproute2`, `iptables`, `openssl`, `jq`, `socat`, `ca-certificates`, `git`, `gzip`) are verified automatically when a module runs.

---

## Protocol Matrix

### 1. Reverse, Relay & Iran–Kharej Tunnels

Engineered for NAT traversal, strict firewalls, and high-throughput peering between an entry (local/Iran) server and a foreign (exit/relay) server.

| # | Engine | Transport / Stack | Upstream Source | Deployment Role |
| :-: | :--- | :--- | :--- | :--- |
| `01` | **Backhaul** | `tcp`, `tcpmux`, `udp`, `ws`, `wsmux`, `wss`, `wssmux` | `Musixal/Backhaul` | Foreign Server / Iran Client |
| `02` | **Rathole** | Rust reverse tunnel + Noise / TLS | `rathole-org/rathole` | Foreign Server / Iran Client |
| `03` | **FRP** | Fast Reverse Proxy (`frps` / `frpc`) + TCP Mux | `fatedier/frp` | Foreign Server / Iran Client |
| `04` | **GOST** | TCP/UDP Forward, `relay+tls`, `relay+wss` | `go-gost/gost` | Forwarder / Relay Server |
| `05` | **Chisel** | TCP/UDP encapsulated over HTTP/WebSocket | `jpillora/chisel` | Server / Reverse Client |
| `06` | **Realm** | Zero-copy Rust TCP/UDP port forwarder | `zhboner/realm` | Direct Relay Node |
| `07` | **WaterWall** | Modular C core (Reality, Mux, KCP, QUIC, Reverse) | `radkesvat/WaterWall` | Binary Installer |
| `08` | **Paqet Tunnel** | Encrypted KCP link for Iran–abroad peering | `g3ntrix/paqet-tunnel` | Cloned Toolkit |
| `09` | **Azumi Rathole** | Multi-kharej, IPv6, Noise-TLS reverse toolkit | `Azumi67/Rathole_reverseTunnel` | Cloned Toolkit |
| `10` | **Smite WebUI** | WebUI + CLI manager for GOST/Backhaul/FRP/Chisel/Rathole | `zZedix/Smite` | Cloned Panel |
| `11` | **Bore** | Minimal Rust TCP reverse tunnel | `ekzhang/bore` | Server / Local Client |
| `12` | **SSH Tunnel** | Persistent `systemd` SSH reverse/local forward | OpenSSH (`ssh`) | Key-Auth Client |
| `13` | **Socat Relay** | Raw `TCP4-LISTEN` forwarding daemon | `socat` | Direct Relay Node |

---

### 2. Kernel Layer 2/3, Classic & Mesh VPNs

Low-overhead kernel encapsulation and overlay networking for server-to-server links or multi-device private networks.

| # | Engine | Layer / Type | Default MTU | Key Automation |
| :-: | :--- | :--- | :-: | :--- |
| `14` | **GRE** | Kernel Layer-3 IP tunnel | `1420` | Persistent `systemd` unit + optional `iptables` DNAT/MASQUERADE |
| `15` | **IPIP** | Kernel Layer-3 IP-in-IP | `1440` | Persistent `systemd` unit + optional `iptables` NAT |
| `16` | **SIT (6in4)** | IPv6-over-IPv4 tunnel | `1440` | Persistent `systemd` unit + optional `iptables` NAT |
| `17` | **VXLAN** | Layer-2 UDP overlay (`4789/udp`) | `1400` | Custom VNI, peer IP, and persistent interface script |
| `18` | **WireGuard** | Modern kernel UDP VPN (`51820/udp`) | `1420` | Auto keypairs, `wg0.conf`, `client.conf`, and terminal QR code |
| `19` | **OpenVPN** | TLS/SSL VPN + Easy-RSA PKI | Configurable | Package installation (`openvpn`, `easy-rsa`) |
| `20` | **StrongSwan** | IKEv2 / IPsec VPN | Configurable | Package installation + extra Charon plugins |
| `21` | **SoftEther** | Multi-protocol SSL-VPN / L2TP / SSTP | Configurable | Source cloned to `/opt/softether` |
| `22` | **Tailscale** | Zero-config WireGuard mesh VPN | Auto | Official installer script |
| `23` | **ZeroTier** | Virtual LAN mesh overlay | Auto | Official installer + optional network ID join |
| `24` | **Tinc** | Peer-to-peer mesh VPN daemon | Configurable | Package installation (`tinc`) |

---

### 3. Encrypted, Anti-Censorship & Zero-Trust Protocols

Modern obfuscated and congestion-resilient transports designed for hostile networks and zero-trust ingress.

| # | Engine | Transport / Core | Key Output / Automation |
| :-: | :--- | :--- | :--- |
| `25` | **Hysteria2** | QUIC / UDP with TLS masquerade | Self-signed EC cert, `config.yaml`, and ready `hy2://` URI |
| `26` | **Xray-core** | VLESS + TCP + XTLS-Reality | Auto UUID, x25519 keys, short ID, and ready `vless://` URI |
| `27` | **Sing-box** | Universal proxy platform | Official installer (`config.json` at `/etc/sing-box/`) |
| `28` | **Shadowsocks-Rust** | AEAD-2022 (`2022-blake3-aes-256-gcm`) | Auto 32-byte base64 key + TCP/UDP `ssserver` service |
| `29` | **TUIC** | QUIC-based high-throughput proxy | Binary downloaded to `/opt/tuic/tuic-server` |
| `30` | **Cloudflared** | Cloudflare Zero-Trust Tunnel | Binary install + optional token service registration |
| `31` | **Pinggy** | Instant SSH-based public tunnel | Zero-install `a.pinggy.io` port exposure |

---

## Architecture

```text
omni-tunnel/
├── omni-tunnel.sh              # Main interactive launcher & live two-column dashboard
├── core/
│   └── ui.sh                   # Colors, logging, arch detection, GitHub fetcher, UFW & systemd helpers
├── modules/
│   ├── reverse_tunnels.sh      # Reverse, relay & Iran-Kharej tunnel engines (Options 1–13)
│   ├── kernel_tunnels.sh       # Kernel L2/L3, classic & mesh VPNs (Options 14–24)
│   ├── proxy_tunnels.sh        # Encrypted, anti-censorship & Zero-Trust (Options 25–31)
│   └── ops_tools.sh            # BBR kernel tuning, MTU path finder & Service Dashboard (Options 32–34)
├── docs/
│   └── ARCHITECTURE.md         # Internal design notes
├── LICENSE                     # MIT License
└── README.md
```

```mermaid
flowchart LR
    U[Client / User] -->|HTTPS / App Traffic| E[Entry / Local Node]
    subgraph Tunnel[Encrypted or Encapsulated Link]
        E <-->|Backhaul / Rathole / FRP / GRE / WireGuard| F[Foreign / Exit Node]
    end
    F --> I((Open Internet))
```

---

## Two-Server Deployment Blueprint

A standard reverse-tunnel deployment between an **Entry (Iran/Local)** node and a **Foreign (Relay/Exit)** node takes three steps:

1. **Foreign Server (Server Role)**
   - Run `sudo ./omni-tunnel.sh` and select `1` (**Backhaul**), `2` (**Rathole**), or `3` (**FRP**).
   - Choose **Server** mode, pick your tunnel control port (e.g., `3080` or `2333`), and note the generated random **Auth Token**.
   - Allow the control port and forwarded service ports in `UFW` or your cloud firewall.
2. **Entry / Local Server (Client Role)**
   - Run `sudo ./omni-tunnel.sh` and select the **same protocol** in **Client** mode.
   - Enter the foreign server's public IP/domain, matching control port, and the exact **Auth Token**.
3. **Tune Both Nodes**
   - Run **Option `32` (Kernel Tuning)** on both servers to enable `BBR` and forwarding.
   - If using `GRE`, `IPIP`, `SIT`, `VXLAN`, or `WireGuard`, run **Option `33` (MTU Finder)** against the peer IP to prevent packet fragmentation.

---

## Optimization & Diagnostics

### Kernel Tuning Profile (Option `32`)

Writes `/etc/sysctl.d/99-omni-tunnel.conf` and reloads `sysctl --system`:

```ini
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.core.rmem_max = 67108864
net.core.wmem_max = 67108864
net.ipv4.tcp_rmem = 4096 87380 67108864
net.ipv4.tcp_wmem = 4096 65536 67108864
net.ipv4.tcp_fastopen = 3
net.core.netdev_max_backlog = 250000
net.netfilter.nf_conntrack_max = 1048576
net.ipv4.tcp_mtu_probing = 1
```

### Optimal MTU Path Finder (Option `33`)

Uses binary search with `ping -c 1 -W 1 -M do -s <size>` to locate the largest unfragmented ICMP payload to any target IP, then computes:

| Tunnel Type | Encapsulation Overhead | Formula |
| :--- | :---: | :--- |
| **IPIP / SIT** | ~20 bytes | `Path MTU - 20` |
| **GRE** | ~24 bytes | `Path MTU - 24` |
| **VXLAN** | ~50 bytes | `Path MTU - 50` |
| **WireGuard** | ~60 bytes | `Path MTU - 60` |

---

## Operations & Troubleshooting

Use **Option `34` (Unified Service Dashboard)** to inspect live status, restart/stop/start units, inspect the last 40 `journalctl` lines, or cleanly remove a `systemd` service unit.

```bash
# Inspect logs manually for any deployed unit
sudo journalctl -u backhaul -f
sudo journalctl -u rathole -n 50 --no-pager
sudo journalctl -u xray -f

# Verify active congestion control algorithm
sysctl net.ipv4.tcp_congestion_control

# Verify listening tunnel ports
ss -tulnp
```

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| Client stuck reconnecting | Control port blocked or mismatched token | Open control port on Foreign server; verify identical token on both sides |
| Sites hang or load slowly | Path MTU mismatch causing fragmentation | Run Option `33` (MTU Finder) and apply the recommended MTU |
| GitHub download URL not found | Upstream release asset name changed or rate limit | Download the binary manually into `/opt/<tool>/` and re-run setup |
| Kernel tunnel disappears after reboot | Unit not enabled | Re-run the setup option or `sudo systemctl enable <iface>.service` |

---



---

## Smart Tunnel Benchmark & Best-Tunnel Recommender (Option `35`)

`modules/benchmark.sh` adds an interactive **scoring & leaderboard engine** that tests your active or custom tunnel endpoints and automatically highlights the **#1 Winner**:

- **Auto-Detect Mode:** Scans listening tunnel ports (`3080`, `2333`, `7000`, `8443`, `8080`, `443`, `8388`) and optionally compares them against a remote foreign server IP and Cloudflare reference.
- **Manual Comparison Mode:** Enter up to 10 custom tunnel labels, IPs, and ports (e.g., `Backhaul-WS`, `Rathole-DE`, `GRE-TR`) to race them head-to-head.
- **Smart Protocol Advisor:** Answer 3 quick questions about your topology (Iran↔Foreign relay, NAT direction, UDP/packet-loss needs) to get an instant recommended protocol.
- **Scoring Formula:** Evaluates **Avg RTT (ms)**, **Jitter (ms)**, **Packet Loss (%)**, and **TCP Connect Time (ms)** on a `0–100` scale, renders a ranked leaderboard, and appends history to `/var/log/omni-tunnel/benchmark.log`.


---

## Additional Modules (Options `36`–`40`)

| # | Module | CLI Flag | Purpose |
| :-: | :--- | :--- | :--- |
| `36` | **One-Click Pair Sync** (`modules/pair_sync.sh`) | `--pair <proto> --host <ip> --port <p> --token <t>` | Generates a ready-to-paste client command for `backhaul`, `rathole`, or `frp` |
| `37` | **iPerf3 Speed Test** (`modules/speedtest_sni.sh`) | `--speedtest` | Runs TCP (Upload & Download) or UDP throughput tests between servers |
| `38` | **SNI / TLS 1.3 Scanner** (`modules/speedtest_sni.sh`) | `--sni` | Benchmarks TLS 1.3 handshake time, ALPN `h2`, and certificate validity |
| `39` | **Tunnel Presets** (`modules/presets.sh`) | `--presets` | One-click Gaming / High-Throughput / Stealth tuning & setup flows |
| `40` | **Web UI Dashboard** (`modules/web_ui.py`) | `--webui` | Zero-dependency dark matte browser panel with optional HTTP Basic Auth |

### CLI Usage

```bash
sudo ./omni-tunnel.sh --status        # Show live status of all managed services
sudo ./omni-tunnel.sh --tune          # Apply BBR + FQ + 64MB kernel tuning
sudo ./omni-tunnel.sh --mtu 1.1.1.1   # Probe optimal Path MTU directly
sudo ./omni-tunnel.sh --bench         # Smart Tunnel Benchmark & Winner Finder
sudo ./omni-tunnel.sh --speedtest     # iPerf3 throughput suite
sudo ./omni-tunnel.sh --sni           # SNI / TLS 1.3 handshake scanner
sudo ./omni-tunnel.sh --presets       # One-click Gaming/Throughput/Stealth presets
sudo ./omni-tunnel.sh --webui         # Manage the Dark Matte Web UI Dashboard
```

## License

Released under the [MIT License](LICENSE).

<div align="center">
  <br />
  <sub>Built for fast, modular, zero-clutter Linux tunneling.</sub>
</div>
