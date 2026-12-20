#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: System Operations, Kernel Tuning & Diagnostics
# ==============================================================================

optimize_network() {
    log_step "Kernel Network Tuning (BBR + FQ + 64MB Buffers + Forwarding)"
    cat > /etc/sysctl.d/99-omni-tunnel.conf <<EOF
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
EOF
    sysctl --system >/dev/null
    log_ok "Applied BBR, MTU probing & 64MB buffers."
    echo -e "  Congestion control: ${GREEN}$(sysctl -n net.ipv4.tcp_congestion_control)${NC}"
}

find_optimal_mtu() {
    log_step "Optimal MTU Path Finder (ICMP DF Binary Search)"
    local TARGET_IP="${1:-}"
    if [[ -z "$TARGET_IP" ]]; then
        read -rp "Target IP to probe (default: 1.1.1.1): " TARGET_IP
        TARGET_IP=${TARGET_IP:-1.1.1.1}
    fi
    local low=1200 high=1472 best=1200 mid
    while (( low <= high )); do
        mid=$(( (low + high) / 2 ))
        if ping -c 1 -W 1 -M do -s "$mid" "$TARGET_IP" >/dev/null 2>&1; then
            best=$mid; low=$(( mid + 1 ))
        else
            high=$(( mid - 1 ))
        fi
    done
    local path_mtu=$(( best + 28 ))
    log_ok "Max ICMP payload: ${best} bytes | Path MTU: ${GREEN}${path_mtu}${NC}"
    echo -e "  Recommended GRE MTU:       ${YELLOW}$(( path_mtu - 24 ))${NC}"
    echo -e "  Recommended IPIP/SIT MTU:  ${YELLOW}$(( path_mtu - 20 ))${NC}"
    echo -e "  Recommended WireGuard MTU: ${YELLOW}$(( path_mtu - 60 ))${NC}"
    echo -e "  Recommended VXLAN MTU:     ${YELLOW}$(( path_mtu - 50 ))${NC}"
}

manage_services() {
    local services=(
        "backhaul" "rathole" "frps" "frpc" "gost" "chisel" "realm" "bore"
        "omni-ssh" "omni-socat" "gre1" "ipip1" "sit1" "vxlan0" "wg-quick@wg0"
        "hysteria-server" "xray" "sing-box" "ss-rust" "cloudflared" "tailscaled"
    )
    log_step "Unified Service Dashboard"
    local idx=1
    for svc in "${services[@]}"; do
        printf "  %2d) %-18s %b\n" "$idx" "$svc" "$(get_svc_badge "$svc")"
        ((idx++))
    done
    echo "   0) Back"
    read -rp "Select service number: " choice
    [[ "$choice" == "0" || -z "$choice" ]] && return 0

    local selected="${services[$((choice-1))]:-}"
    [[ -z "$selected" ]] && { log_err "Invalid selection."; return 1; }

    echo -e "\nActions for ${BOLD}${selected}${NC}:"
    echo "  1) Restart   2) Stop   3) Start   4) Logs (last 40)   5) Remove unit"
    read -rp "Action: " act
    case "$act" in
        1) systemctl restart "${selected}.service" && log_ok "Restarted ${selected}." ;;
        2) systemctl stop "${selected}.service" && log_ok "Stopped ${selected}." ;;
        3) systemctl start "${selected}.service" && log_ok "Started ${selected}." ;;
        4) journalctl -u "${selected}.service" -n 40 --no-pager ;;
        5)
            systemctl stop "${selected}.service" 2>/dev/null || true
            systemctl disable "${selected}.service" 2>/dev/null || true
            rm -f "/etc/systemd/system/${selected}.service"
            systemctl daemon-reload
            log_ok "Removed ${selected} unit."
            ;;
        *) log_err "Invalid action." ;;
    esac
}
