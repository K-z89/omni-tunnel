#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Universal Multi-Protocol Tunnel Orchestrator
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${SCRIPT_DIR}/core/ui.sh"
source "${SCRIPT_DIR}/modules/reverse_tunnels.sh"
source "${SCRIPT_DIR}/modules/kernel_tunnels.sh"
source "${SCRIPT_DIR}/modules/proxy_tunnels.sh"
source "${SCRIPT_DIR}/modules/ops_tools.sh"
source "${SCRIPT_DIR}/modules/benchmark.sh"
source "${SCRIPT_DIR}/modules/pair_sync.sh"
source "${SCRIPT_DIR}/modules/speedtest_sni.sh"
source "${SCRIPT_DIR}/modules/presets.sh"
source "${SCRIPT_DIR}/modules/web_ui.sh"

show_help() {
    cat <<EOF
Omni-Tunnel :: Universal Multi-Protocol Tunnel Orchestrator

Usage:
  sudo ./omni-tunnel.sh                      Launch interactive TUI menu
  sudo ./omni-tunnel.sh --status             Show live status of all tunnel services
  sudo ./omni-tunnel.sh --tune               Apply BBR + FQ + 64MB kernel tuning
  sudo ./omni-tunnel.sh --mtu [IP]           Find optimal Path MTU (default: 1.1.1.1)
  sudo ./omni-tunnel.sh --bench              Launch Smart Tunnel Benchmark & Winner Finder
  sudo ./omni-tunnel.sh --speedtest          Run iPerf3 throughput speed test
  sudo ./omni-tunnel.sh --sni                Run SNI / TLS 1.3 handshake scanner
  sudo ./omni-tunnel.sh --presets            Apply one-click Gaming/Throughput/Stealth presets
  sudo ./omni-tunnel.sh --webui              Start/manage the Dark Matte Web UI Dashboard
  sudo ./omni-tunnel.sh --pair <proto> --host <ip> --port <p> --token <t> [options]
      Supported <proto>: backhaul | rathole | frp
      Options:
        --transport <tcp|tcpmux|ws|wsmux|wss|wssmux|udp>   (default: tcp)
        --svc-port <port>                                  (default: 443)
  sudo ./omni-tunnel.sh --help               Show this help message
EOF
}

show_quick_status() {
    local services=(
        "backhaul" "rathole" "frps" "frpc" "gost" "chisel" "realm" "bore"
        "omni-ssh" "omni-socat" "gre1" "ipip1" "sit1" "vxlan0" "wg-quick@wg0"
        "hysteria-server" "xray" "sing-box" "ss-rust" "cloudflared" "tailscaled"
    )
    echo -e "\n${CYAN}${BOLD}━━━ Omni-Tunnel Live Service Status ━━━${NC}"
    for svc in "${services[@]}"; do
        printf "  %-18s %b\n" "$svc" "$(get_svc_badge "$svc")"
    done
    echo ""
}

# ----------------------- CLI Flag Dispatcher (Mode 4) -------------------------
if [[ $# -gt 0 ]]; then
    case "$1" in
        --help|-h)
            show_help
            exit 0
            ;;
        --status)
            detect_arch
            show_quick_status
            exit 0
            ;;
        --tune)
            check_root
            detect_arch
            auto_bootstrap_deps
            optimize_network
            exit 0
            ;;
        --mtu)
            check_root
            detect_arch
            auto_bootstrap_deps
            TARGET_ARG="${2:-1.1.1.1}"
            find_optimal_mtu "$TARGET_ARG"
            exit 0
            ;;
        --bench)
            check_root
            detect_arch
            auto_bootstrap_deps
            run_tunnel_benchmark
            exit 0
            ;;
        --speedtest)
            check_root
            detect_arch
            auto_bootstrap_deps
            run_iperf3_suite
            exit 0
            ;;
        --sni)
            check_root
            detect_arch
            auto_bootstrap_deps
            run_sni_scanner
            exit 0
            ;;
        --presets)
            check_root
            detect_arch
            auto_bootstrap_deps
            apply_tunnel_preset
            exit 0
            ;;
        --webui)
            check_root
            detect_arch
            auto_bootstrap_deps
            manage_web_ui
            exit 0
            ;;
        --pair)
            check_root
            detect_arch
            PAIR_PROTO="${2:-}"
            shift 2 || true
            PAIR_HOST=""
            PAIR_PORT=""
            PAIR_TOKEN=""
            PAIR_TRANS="tcp"
            PAIR_SVC_PORT="443"
            while [[ $# -gt 0 ]]; do
                case "$1" in
                    --host)      PAIR_HOST="${2:-}"; shift 2 ;;
                    --port)      PAIR_PORT="${2:-}"; shift 2 ;;
                    --token)     PAIR_TOKEN="${2:-}"; shift 2 ;;
                    --transport) PAIR_TRANS="${2:-tcp}"; shift 2 ;;
                    --svc-port)  PAIR_SVC_PORT="${2:-443}"; shift 2 ;;
                    *) log_err "Unknown flag: $1"; show_help; exit 1 ;;
                esac
            done
            apply_pair_client "$PAIR_PROTO" "$PAIR_HOST" "$PAIR_PORT" "$PAIR_TOKEN" "$PAIR_TRANS" "$PAIR_SVC_PORT"
            exit 0
            ;;
        *)
            log_err "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
fi

# ----------------------- Interactive TUI Menu ---------------------------------
check_root
detect_arch
auto_bootstrap_deps

while true; do
    print_banner
    echo -e "${CYAN}  ┌───────────────── REVERSE, RELAY & IRAN-KHAREJ TUNNELS ──────────────────┐${NC}"
    echo -e "  │  ${BOLD} 1)${NC} Backhaul       $(get_svc_badge backhaul)   ${BOLD} 2)${NC} Rathole        $(get_svc_badge rathole)"
    echo -e "  │  ${BOLD} 3)${NC} FRP (frps/c)   $(get_svc_badge frps)   ${BOLD} 4)${NC} GOST           $(get_svc_badge gost)"
    echo -e "  │  ${BOLD} 5)${NC} Chisel (WS)    $(get_svc_badge chisel)   ${BOLD} 6)${NC} Realm (Rust)   $(get_svc_badge realm)"
    echo -e "  │  ${BOLD} 7)${NC} WaterWall      ${DIM}core${NC}    ${BOLD} 8)${NC} Paqet Tunnel   ${DIM}KCP${NC}"
    echo -e "  │  ${BOLD} 9)${NC} Azumi Rathole  ${DIM}multi${NC}   ${BOLD}10)${NC} Smite WebUI    ${DIM}panel${NC}"
    echo -e "  │  ${BOLD}11)${NC} Bore (Rust)    $(get_svc_badge bore)   ${BOLD}12)${NC} SSH Tunnel     $(get_svc_badge omni-ssh)"
    echo -e "  │  ${BOLD}13)${NC} Socat Relay    $(get_svc_badge omni-socat)"
    echo -e "${CYAN}  ├────────────────── KERNEL L2/L3, CLASSIC & MESH VPNs ────────────────────┤${NC}"
    echo -e "  │  ${BOLD}14)${NC} GRE (+NAT)     $(get_svc_badge gre1)   ${BOLD}15)${NC} IPIP Tunnel    $(get_svc_badge ipip1)"
    echo -e "  │  ${BOLD}16)${NC} SIT (6in4)     $(get_svc_badge sit1)   ${BOLD}17)${NC} VXLAN (L2)     $(get_svc_badge vxlan0)"
    echo -e "  │  ${BOLD}18)${NC} WireGuard      $(get_svc_badge wg-quick@wg0)   ${BOLD}19)${NC} OpenVPN        ${DIM}setup${NC}"
    echo -e "  │  ${BOLD}20)${NC} StrongSwan     ${DIM}IKEv2${NC}   ${BOLD}21)${NC} SoftEther      ${DIM}multi${NC}"
    echo -e "  │  ${BOLD}22)${NC} Tailscale      $(get_svc_badge tailscaled)   ${BOLD}23)${NC} ZeroTier       $(get_svc_badge zerotier-one)"
    echo -e "  │  ${BOLD}24)${NC} Tinc Mesh      ${DIM}mesh${NC}"
    echo -e "${CYAN}  ├────────────── ENCRYPTED, ANTI-CENSORSHIP & ZERO-TRUST ──────────────────┤${NC}"
    echo -e "  │  ${BOLD}25)${NC} Hysteria2      $(get_svc_badge hysteria-server)   ${BOLD}26)${NC} Xray Reality   $(get_svc_badge xray)"
    echo -e "  │  ${BOLD}27)${NC} Sing-box       $(get_svc_badge sing-box)   ${BOLD}28)${NC} Shadowsocks    $(get_svc_badge ss-rust)"
    echo -e "  │  ${BOLD}29)${NC} TUIC (QUIC)    ${DIM}proxy${NC}   ${BOLD}30)${NC} Cloudflared    $(get_svc_badge cloudflared)"
    echo -e "  │  ${BOLD}31)${NC} Pinggy (SSH)   ${DIM}instant${NC}"
    echo -e "${CYAN}  ├───────────────────── OPTIMIZATION & OPERATIONS ─────────────────────────┤${NC}"
    echo -e "  │  ${BOLD}32)${NC} Kernel Tuning (BBR + FQ + 64MB Buffers + MTU Probing)"
    echo -e "  │  ${BOLD}33)${NC} Optimal MTU Path Finder (ICMP DF Binary Search)"
    echo -e "  │  ${BOLD}34)${NC} Unified Service Dashboard (Status / Restart / Logs / Uninstall)"
    echo -e "  │  ${BOLD}35)${NC} ${GREEN}Smart Tunnel Benchmark & Best-Tunnel Winner Finder${NC}"
    echo -e "  │  ${BOLD}36)${NC} ${CYAN}One-Click Pair Command Generator (Two-Server Sync)${NC}"
    echo -e "  │  ${BOLD}37)${NC} ${YELLOW}iPerf3 Throughput Speed Test (TCP / UDP Upload & Download)${NC}"
    echo -e "  │  ${BOLD}38)${NC} ${MAGENTA}SNI / TLS 1.3 Handshake Scanner & Clean Domain Tester${NC}"
    echo -e "  │  ${BOLD}39)${NC} ${GREEN}One-Click Tunnel Presets (Gaming / Throughput / Stealth)${NC}"
    echo -e "  │  ${BOLD}40)${NC} ${CYAN}Web UI Dashboard (Dark Matte Browser Control Panel)${NC}"
    echo -e "  │  ${BOLD} 0)${NC} Exit"
    echo -e "${CYAN}  └─────────────────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    read -rp "$(echo -e "${BOLD}Select an option [0-40]: ${NC}")" CHOICE

    case "$CHOICE" in
        1)  setup_backhaul; pause ;;
        2)  setup_rathole; pause ;;
        3)  setup_frp; pause ;;
        4)  setup_gost; pause ;;
        5)  setup_chisel; pause ;;
        6)  setup_realm; pause ;;
        7)  setup_waterwall; pause ;;
        8)  setup_paqet_tunnel; pause ;;
        9)  setup_azumi_rathole; pause ;;
        10) setup_smite_webui; pause ;;
        11) setup_bore; pause ;;
        12) setup_ssh_tunnel; pause ;;
        13) setup_socat_relay; pause ;;
        14) setup_gre; pause ;;
        15) setup_ipip; pause ;;
        16) setup_sit; pause ;;
        17) setup_vxlan; pause ;;
        18) setup_wireguard; pause ;;
        19) setup_openvpn; pause ;;
        20) setup_strongswan; pause ;;
        21) setup_softether; pause ;;
        22) setup_tailscale; pause ;;
        23) setup_zerotier; pause ;;
        24) setup_tinc; pause ;;
        25) setup_hysteria2; pause ;;
        26) setup_xray_reality; pause ;;
        27) setup_singbox; pause ;;
        28) setup_shadowsocks_rust; pause ;;
        29) setup_tuic; pause ;;
        30) setup_cloudflared; pause ;;
        31) setup_pinggy; pause ;;
        32) optimize_network; pause ;;
        33) find_optimal_mtu; pause ;;
        34) manage_services; pause ;;
        35) run_tunnel_benchmark; pause ;;
        36) generate_pair_wizard; pause ;;
        37) run_iperf3_suite; pause ;;
        38) run_sni_scanner; pause ;;
        39) apply_tunnel_preset; pause ;;
        40) manage_web_ui; pause ;;
        0)  echo -e "${GREEN}Goodbye!${NC}"; exit 0 ;;
        *)  log_err "Invalid option."; sleep 1 ;;
    esac
done
