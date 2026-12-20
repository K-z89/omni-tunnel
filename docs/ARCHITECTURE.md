# Omni-Tunnel Architecture

- `omni-tunnel.sh`: Main interactive launcher and two-column live status dashboard.
- `core/ui.sh`: Shared logging, colors, architecture detection, GitHub latest-release fetcher, UFW helper, and `systemd` unit generator.
- `modules/reverse_tunnels.sh`: Reverse, relay, and Iran-Kharej tunnel engines.
- `modules/kernel_tunnels.sh`: Kernel Layer 2/3, classic VPN, and mesh overlay protocols.
- `modules/proxy_tunnels.sh`: Encrypted, anti-censorship, and zero-trust proxy protocols.
- `modules/ops_tools.sh`: BBR kernel tuning, MTU binary-search prober, and unified service manager.
