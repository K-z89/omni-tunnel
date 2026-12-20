#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: One-Click Tunnel Presets (Gaming / High-Throughput / Stealth)
# ==============================================================================

apply_tunnel_preset() {
    log_step "One-Click Tunnel Presets"
    echo -e "  ${BOLD}1)${NC} ${CYAN}Gaming / Low-Latency Preset${NC}"
    echo -e "     ${DIM}• Enables BBR + FQ + low-latency sysctl • Probes MTU • Recommends/Launches UDP-ready Backhaul or WireGuard${NC}"
    echo -e "  ${BOLD}2)${NC} ${GREEN}High-Throughput Preset${NC}"
    echo -e "     ${DIM}• Applies 64MB TCP/UDP buffers + tcp_fastopen=3 • Launches Backhaul (tcpmux + pool) or Rathole${NC}"
    echo -e "  ${BOLD}3)${NC} ${MAGENTA}Stealth / DPI-Resistant Preset${NC}"
    echo -e "     ${DIM}• Runs SNI TLS 1.3 scan first • Guides Xray VLESS-Reality or Hysteria2 setup with best SNI${NC}"
    echo -e "  ${BOLD}0)${NC} Back"
    read -rp "Select a preset [0-3]: " PCHOICE

    case "$PCHOICE" in
        1)
            log_step "Applying Gaming / Low-Latency Preset"
            optimize_network
            find_optimal_mtu
            echo -e "\n${CYAN}Recommended tunnel for lowest jitter & UDP support:${NC}"
            echo "  [1] Backhaul (UDP enabled)"
            echo "  [2] WireGuard (Kernel UDP)"
            echo "  [0] Done (tuning only)"
            read -rp "Launch now? [0-2]: " GCH
            [[ "$GCH" == "1" ]] && setup_backhaul
            [[ "$GCH" == "2" ]] && setup_wireguard
            ;;
        2)
            log_step "Applying High-Throughput Preset"
            optimize_network
            echo -e "\n${CYAN}Recommended tunnel for maximum parallel throughput:${NC}"
            echo "  [1] Backhaul (tcpmux / multi-pool)"
            echo "  [2] Rathole (Rust zero-overhead)"
            echo "  [3] FRP (tcpMux enabled)"
            echo "  [0] Done (tuning only)"
            read -rp "Launch now? [0-3]: " HCH
            [[ "$HCH" == "1" ]] && setup_backhaul
            [[ "$HCH" == "2" ]] && setup_rathole
            [[ "$HCH" == "3" ]] && setup_frp
            ;;
        3)
            log_step "Applying Stealth / DPI-Resistant Preset"
            optimize_network
            run_sni_scanner
            echo -e "\n${CYAN}Recommended obfuscated protocol:${NC}"
            echo "  [1] Xray-core (VLESS + XTLS-Reality)"
            echo "  [2] Hysteria2 (QUIC/UDP + TLS Masquerade)"
            echo "  [0] Done"
            read -rp "Launch now? [0-2]: " SCH
            [[ "$SCH" == "1" ]] && setup_xray_reality
            [[ "$SCH" == "2" ]] && setup_hysteria2
            ;;
        *) return 0 ;;
    esac
}
