#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Smart Tunnel Benchmark & Best-Tunnel Recommender
#  Tests active/remote endpoints for Latency (RTT), Jitter, Packet Loss,
#  TCP Handshake Speed, and HTTP/TLS TTFB — then ranks and picks the WINNER!
# ==============================================================================

calc_score() {
    # Inputs: rtt_ms jitter_ms loss_pct tcp_ms
    # Lower RTT, jitter, loss, and TCP handshake => Higher Score (0..100)
    local rtt="$1" jitter="$2" loss="$3" tcp="$4"
    awk -v r="$rtt" -v j="$jitter" -v l="$loss" -v t="$tcp" 'BEGIN {
        score = 100
        score -= (r * 0.22)
        score -= (j * 0.8)
        score -= (l * 1.5)
        score -= (t * 0.08)
        if (score < 0) score = 0
        if (score > 100) score = 100
        printf "%.1f", score
    }'
}

probe_endpoint() {
    local label="$1"
    local host="$2"
    local port="$3"

    # ICMP Ping: RTT, Jitter (mdev), Packet Loss
    local ping_out rtt="999" jitter="99" loss="100"
    ping_out=$(ping -c 5 -W 1 -q "$host" 2>/dev/null || true)
    if [[ -n "$ping_out" ]]; then
        loss=$(echo "$ping_out" | awk -F',' '/packet loss/ {gsub(/[^0-9.]/,"",$3); print $3}')
        local stats
        stats=$(echo "$ping_out" | awk -F'=' '/rtt|round-trip/ {print $2}' | tr -d ' ms')
        if [[ -n "$stats" ]]; then
            rtt=$(echo "$stats" | cut -d'/' -f2)
            jitter=$(echo "$stats" | cut -d'/' -f4)
        fi
    fi

    # TCP Connect Time (via curl to raw TCP/HTTP or bash /dev/tcp timing)
    local tcp_ms="999"
    if [[ -n "$port" && "$port" =~ ^[0-9]+$ ]]; then
        local t_res
        t_res=$(curl -o /dev/null -s -w "%{time_connect}" --connect-timeout 3 "http://${host}:${port}" 2>/dev/null || echo "0")
        if [[ "$t_res" != "0" && -n "$t_res" ]]; then
            tcp_ms=$(awk -v t="$t_res" 'BEGIN { printf "%.1f", t * 1000 }')
        else
            tcp_ms="999"
        fi
    else
        tcp_ms="$rtt"
    fi

    [[ -z "$loss" ]] && loss="100"
    [[ -z "$rtt" ]] && rtt="999"
    [[ -z "$jitter" ]] && jitter="99"

    local score
    score=$(calc_score "$rtt" "$jitter" "$loss" "$tcp_ms")
    echo "${score}|${label}|${host}:${port:-ICMP}|${rtt}|${jitter}|${loss}|${tcp_ms}"
}

run_tunnel_benchmark() {
    install_deps
    log_step "Smart Tunnel Benchmark & Best-Tunnel Recommender"
    echo -e "${DIM}Compare multiple tunnels, IPs, or local/remote tunnel endpoints.${NC}"
    echo -e "${DIM}Metrics: Avg RTT (ms) • Jitter (ms) • Packet Loss (%) • TCP Connect (ms) • Score (0–100)${NC}\n"

    echo "  1) Auto-Detect & Benchmark Active Omni-Tunnel / Localhost Services"
    echo "  2) Manual Comparison (Enter custom tunnel names, IPs & ports)"
    echo "  3) Smart Protocol Advisor (Answer 3 questions -> Best Tunnel Match)"
    echo "  0) Back"
    read -rp "Select mode [0-3]: " BMODE

    local results_file="/tmp/omni_bench_results.txt"
    : > "$results_file"

    case "$BMODE" in
        1)
            log_info "Scanning active tunnel services and listening ports..."
            local targets=()
            # Detect common local tunnel ports if listening
            for entry in "Backhaul:3080" "Rathole:2333" "FRP:7000" "GOST:8443" "Chisel:8080" "Xray-Reality:443" "Shadowsocks:8388"; do
                local name="${entry%%:*}"
                local port="${entry##*:}"
                if ss -tuln 2>/dev/null | grep -q ":${port} "; then
                    targets+=("${name}|127.0.0.1|${port}")
                fi
            done
            # Also allow adding a peer/foreign IP to benchmark against
            read -rp "Enter your Foreign / Peer Server IP to include (or Enter to skip): " PEER_IP
            if [[ -n "$PEER_IP" ]]; then
                read -rp "Peer Tunnel Port to test (default: 443): " PEER_PORT
                PEER_PORT=${PEER_PORT:-443}
                targets+=("Peer-Direct|${PEER_IP}|${PEER_PORT}")
                targets+=("Cloudflare-Ref|1.1.1.1|443")
            fi

            if [[ ${#targets[@]} -eq 0 ]]; then
                log_warn "No active tunnel ports detected locally. Testing reference baselines (1.1.1.1, 8.8.8.8)..."
                targets+=("Cloudflare-1.1.1.1|1.1.1.1|443")
                targets+=("Google-8.8.8.8|8.8.8.8|443")
            fi

            for t in "${targets[@]}"; do
                IFS='|' read -r lbl hst prt <<< "$t"
                log_info "Testing ${BOLD}${lbl}${NC} (${hst}:${prt})..."
                probe_endpoint "$lbl" "$hst" "$prt" >> "$results_file"
            done
            ;;
        2)
            read -rp "How many tunnel endpoints do you want to compare? (2-10): " COUNT
            COUNT=${COUNT:-2}
            for (( i=1; i<=COUNT; i++ )); do
                echo ""
                read -rp "  [${i}] Label (e.g. Backhaul-WS, Rathole-DE, GRE-TR): " LBL
                read -rp "  [${i}] IP or Hostname: " HST
                read -rp "  [${i}] Port (e.g. 443, 3080 — Enter for ICMP only): " PRT
                LBL=${LBL:-"Tunnel-${i}"}
                [[ -z "$HST" ]] && continue
                log_info "Testing ${BOLD}${LBL}${NC} (${HST}:${PRT:-ICMP})..."
                probe_endpoint "$LBL" "$HST" "$PRT" >> "$results_file"
            done
            ;;
        3)
            log_step "Smart Protocol Advisor"
            read -rp "What is your primary goal? [1] Iran <-> Foreign Relay  [2] Personal VPN  [3] Unstable/High-Loss Line: " G1
            read -rp "Can the Foreign server directly reach the Entry server? [y/N]: " G2
            read -rp "Do you need UDP (gaming/VoIP/QUIC) support? [y/N]: " G3
            echo ""
            if [[ "$G1" == "3" ]]; then
                echo -e "  ${GREEN}${BOLD}★ WINNER: Hysteria2 / Paqet Tunnel (KCP/QUIC)${NC}"
                echo -e "  ${DIM}Best congestion control for packet loss and throttling. Run Option 25 or 8.${NC}"
            elif [[ "$G1" == "1" && "${G2,,}" != "y" ]]; then
                if [[ "${G3,,}" == "y" ]]; then
                    echo -e "  ${GREEN}${BOLD}★ WINNER: Backhaul (tcpmux / udp / wssmux)${NC}"
                    echo -e "  ${DIM}Handles reverse NAT traversal with native UDP & multiplex pools. Run Option 1.${NC}"
                else
                    echo -e "  ${GREEN}${BOLD}★ WINNER: Rathole (Rust + Noise/TLS)${NC}"
                    echo -e "  ${DIM}Ultra-low latency & CPU footprint for reverse TCP peering. Run Option 2.${NC}"
                fi
            elif [[ "$G1" == "1" && "${G2,,}" == "y" ]]; then
                echo -e "  ${GREEN}${BOLD}★ WINNER: GRE / IPIP Kernel Tunnel (+ Option 33 MTU Finder)${NC}"
                echo -e "  ${DIM}Lowest encapsulation overhead at kernel speed. Run Option 14 or 15.${NC}"
            else
                echo -e "  ${GREEN}${BOLD}★ WINNER: Xray-core (VLESS + XTLS-Reality) or WireGuard${NC}"
                echo -e "  ${DIM}Use Option 26 for censorship-resistant TLS mimicry, or Option 18 for raw VPN speed.${NC}"
            fi
            return 0
            ;;
        *) return 0 ;;
    esac

    # Sort descending by score and display leaderboard
    if [[ ! -s "$results_file" ]]; then
        log_err "No benchmark data collected."
        return 1
    fi

    echo -e "\n${CYAN}  ┌──────┬────────────────────┬────────────────────┬──────────┬──────────┬─────────┬──────────┐${NC}"
    echo -e "${CYAN}  │${NC} ${BOLD}RANK${NC} ${CYAN}│${NC} ${BOLD}TUNNEL / ENDPOINT ${NC} ${CYAN}│${NC} ${BOLD}HOST:PORT         ${NC} ${CYAN}│${NC} ${BOLD}RTT (ms)${NC} ${CYAN}│${NC} ${BOLD}JITTER  ${NC} ${CYAN}│${NC} ${BOLD}LOSS % ${NC} ${CYAN}│${NC} ${BOLD}SCORE   ${NC} ${CYAN}│${NC}"
    echo -e "${CYAN}  ├──────┼────────────────────┼────────────────────┼──────────┼──────────┼─────────┼──────────┤${NC}"

    local rank=1
    local winner_line=""
    while IFS='|' read -r score lbl hp rtt jitter loss tcp; do
        if [[ $rank -eq 1 ]]; then
            winner_line="${lbl}|${hp}|${rtt}|${jitter}|${loss}|${tcp}|${score}"
            printf "${CYAN}  │${NC} ${GREEN}${BOLD} #%d  ${NC} ${CYAN}│${NC} ${GREEN}${BOLD}%-18s${NC} ${CYAN}│${NC} %-18s ${CYAN}│${NC} %8s ${CYAN}│${NC} %8s ${CYAN}│${NC} %6s%% ${CYAN}│${NC} ${GREEN}${BOLD}%7s${NC} ${CYAN}│${NC}\n" \
                "$rank" "$lbl" "$hp" "$rtt" "$jitter" "$loss" "$score"
        else
            printf "${CYAN}  │${NC}  #%d   ${CYAN}│${NC} %-18s ${CYAN}│${NC} %-18s ${CYAN}│${NC} %8s ${CYAN}│${NC} %8s ${CYAN}│${NC} %6s%% ${CYAN}│${NC} %7s ${CYAN}│${NC}\n" \
                "$rank" "$lbl" "$hp" "$rtt" "$jitter" "$loss" "$score"
        fi
        ((rank++))
    done < <(sort -t'|' -k1,1nr "$results_file")

    echo -e "${CYAN}  └──────┴────────────────────┴────────────────────┴──────────┴──────────┴─────────┴──────────┘${NC}"

    if [[ -n "$winner_line" ]]; then
        IFS='|' read -r w_lbl w_hp w_rtt w_jit w_loss w_tcp w_score <<< "$winner_line"
        echo -e "\n  ${GREEN}${BOLD}🏆 BEST TUNNEL IN THIS TEST: ${w_lbl} (${w_hp})${NC}"
        echo -e "     ${DIM}Score: ${w_score}/100  •  Avg RTT: ${w_rtt} ms  •  Jitter: ${w_jit} ms  •  Packet Loss: ${w_loss}%  •  TCP Connect: ${w_tcp} ms${NC}"
        mkdir -p /var/log/omni-tunnel
        echo "[$(date -Iseconds)] WINNER=${w_lbl} (${w_hp}) score=${w_score} rtt=${w_rtt}ms jitter=${w_jit}ms loss=${w_loss}%" >> /var/log/omni-tunnel/benchmark.log
        log_ok "Result saved to /var/log/omni-tunnel/benchmark.log"
    fi
}
