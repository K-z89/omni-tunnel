#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Real Throughput Test (iPerf3) & SNI / TLS Handshake Scanner
# ==============================================================================

run_iperf3_suite() {
    log_step "Real Throughput Speed Test (iPerf3 Server / Client)"
    if ! command -v iperf3 >/dev/null 2>&1; then
        log_info "Installing iperf3..."
        if command -v apt-get >/dev/null 2>&1; then
            apt-get update -qq && apt-get install -y -qq iperf3 >/dev/null
        elif command -v dnf >/dev/null 2>&1; then
            dnf install -y -q iperf3 >/dev/null
        elif command -v yum >/dev/null 2>&1; then
            yum install -y -q iperf3 >/dev/null
        fi
    fi

    echo "  1) Start iPerf3 Server (Run on Foreign / Exit Node)"
    echo "  2) Run iPerf3 Client Test (Run on Entry / Local Node)"
    echo "  3) Stop Background iPerf3 Server"
    echo "  0) Back"
    read -rp "Select mode [0-3]: " IMODE

    case "$IMODE" in
        1)
            read -rp "Listen port (default: 5201): " IPORT
            IPORT=${IPORT:-5201}
            open_ufw_port "$IPORT" "tcp"
            open_ufw_port "$IPORT" "udp"
            pkill -f "iperf3 -s" 2>/dev/null || true
            nohup iperf3 -s -p "$IPORT" -D >/dev/null 2>&1
            log_ok "iPerf3 server running in background on port ${IPORT} (TCP & UDP)."
            echo -e "  ${DIM}On the peer server, run Option 37 -> Client and enter $(get_public_ip):${IPORT}${NC}"
            ;;
        2)
            read -rp "iPerf3 Server IP (Foreign node or tunnel internal IP): " IHOST
            read -rp "Port (default: 5201): " IPORT; IPORT=${IPORT:-5201}
            read -rp "Duration in seconds (default: 10): " IDUR; IDUR=${IDUR:-10}
            read -rp "Parallel streams (default: 4): " IPAR; IPAR=${IPAR:-4}
            read -rp "Test UDP instead of TCP? [y/N]: " IUDP

            if [[ "${IUDP,,}" == "y" ]]; then
                read -rp "Target UDP bandwidth (e.g. 50M, 100M): " IBW; IBW=${IBW:-50M}
                log_info "Running UDP iPerf3 test -> ${IHOST}:${IPORT} (${IDUR}s, ${IBW})..."
                iperf3 -c "$IHOST" -p "$IPORT" -u -b "$IBW" -t "$IDUR"
            else
                log_info "Running TCP Download (-R) + Upload test -> ${IHOST}:${IPORT} (${IDUR}s, ${IPAR} streams)..."
                echo -e "\n${CYAN}${BOLD}--- UPLOAD TEST ---${NC}"
                iperf3 -c "$IHOST" -p "$IPORT" -t "$IDUR" -P "$IPAR"
                echo -e "\n${CYAN}${BOLD}--- DOWNLOAD TEST (-R) ---${NC}"
                iperf3 -c "$IHOST" -p "$IPORT" -t "$IDUR" -P "$IPAR" -R
            fi
            ;;
        3)
            pkill -f "iperf3 -s" 2>/dev/null || true
            log_ok "Stopped background iPerf3 server."
            ;;
        *) return 0 ;;
    esac
}

run_sni_scanner() {
    install_deps
    log_step "SNI / TLS 1.3 Handshake & Latency Tester (Reality / CDN / Clean Domains)"
    echo -e "${DIM}Checks TLS 1.3 support, ALPN h2, certificate validity, and handshake time (ms).${NC}\n"

    echo "  1) Test Built-in Popular Clean SNI List (Cloudflare, Microsoft, Apple, etc.)"
    echo "  2) Test Custom SNI Domain(s) (comma-separated)"
    echo "  3) Test SNI List from File (one domain per line)"
    echo "  0) Back"
    read -rp "Select mode [0-3]: " SMODE

    local domains=()
    case "$SMODE" in
        1)
            domains=(
                "www.cloudflare.com"
                "www.microsoft.com"
                "www.apple.com"
                "www.bing.com"
                "www.samsung.com"
                "aws.amazon.com"
                "www.google.com"
                "www.wikipedia.org"
                "www.nvidia.com"
                "www.intel.com"
            )
            ;;
        2)
            read -rp "Enter domain(s) (comma-separated, e.g. www.bing.com,www.cloudflare.com): " RAW_DOMAINS
            IFS=',' read -ra domains <<< "$(echo "$RAW_DOMAINS" | tr -d ' ')"
            ;;
        3)
            read -rp "Enter file path: " DFILE
            if [[ ! -f "$DFILE" ]]; then log_err "File not found: ${DFILE}"; return 1; fi
            mapfile -t domains < <(grep -vE '^\s*(#|$)' "$DFILE")
            ;;
        *) return 0 ;;
    esac

    local results="/tmp/omni_sni_results.txt"
    : > "$results"

    for d in "${domains[@]}"; do
        [[ -z "$d" ]] && continue
        local tls_out hs_ms status tls_ver alpn
        tls_out=$(curl -sS -o /dev/null --max-time 4 \
            -w "%{http_code}|%{time_appconnect}|%{ssl_verify_result}" \
            "https://${d}" 2>/dev/null || echo "000|0|1")

        local code app_t verify
        IFS='|' read -r code app_t verify <<< "$tls_out"

        if [[ "$app_t" == "0" || -z "$app_t" ]]; then
            status="FAIL"
            hs_ms="9999.0"
            tls_ver="-"
            alpn="-"
        else
            hs_ms=$(awk -v t="$app_t" 'BEGIN { printf "%.1f", t * 1000 }')
            local s_info
            s_info=$(echo | timeout 3 openssl s_client -connect "${d}:443" -servername "$d" -alpn h2 2>/dev/null || true)
            tls_ver=$(echo "$s_info" | awk '/Protocol[ ]*:/ {print $3; exit}')
            alpn=$(echo "$s_info" | awk '/ALPN protocol:/ {print $3; exit}')
            [[ -z "$tls_ver" ]] && tls_ver="TLS?"
            [[ -z "$alpn" ]] && alpn="none"
            if [[ "$tls_ver" == "TLSv1.3" && "$verify" == "0" ]]; then
                status="BEST"
            elif [[ "$verify" == "0" ]]; then
                status="OK"
            else
                status="WARN"
            fi
        fi

        echo "${hs_ms}|${d}|${status}|${tls_ver}|${alpn}|${code}" >> "$results"
    done

    echo -e "\n${CYAN}  ┌──────┬────────────────────────┬────────┬──────────┬──────┬────────────┐${NC}"
    echo -e "${CYAN}  │${NC} ${BOLD}RANK${NC} ${CYAN}│${NC} ${BOLD}SNI DOMAIN            ${NC} ${CYAN}│${NC} ${BOLD}STATUS${NC} ${CYAN}│${NC} ${BOLD}TLS VER ${NC} ${CYAN}│${NC} ${BOLD}ALPN${NC} ${CYAN}│${NC} ${BOLD}TLS (ms)  ${NC} ${CYAN}│${NC}"
    echo -e "${CYAN}  ├──────┼────────────────────────┼────────┼──────────┼──────┼────────────┤${NC}"

    local rank=1
    local best_sni=""
    while IFS='|' read -r hs d st ver alpn code; do
        local st_color="$YELLOW"
        [[ "$st" == "BEST" ]] && st_color="$GREEN"
        [[ "$st" == "FAIL" ]] && st_color="$RED"
        if [[ $rank -eq 1 && "$st" != "FAIL" ]]; then
            best_sni="${d} (${hs} ms, ${ver}, ALPN: ${alpn})"
        fi
        printf "${CYAN}  │${NC}  #%d  ${CYAN}│${NC} %-22s ${CYAN}│${NC} ${st_color}${BOLD}%-6s${NC} ${CYAN}│${NC} %-8s ${CYAN}│${NC} %-4s ${CYAN}│${NC} %10s ${CYAN}│${NC}\n" \
            "$rank" "$d" "$st" "$ver" "$alpn" "$hs"
        ((rank++))
    done < <(sort -t'|' -k1,1n "$results")

    echo -e "${CYAN}  └──────┴────────────────────────┴────────┴──────────┴──────┴────────────┘${NC}"
    if [[ -n "$best_sni" ]]; then
        echo -e "\n  ${GREEN}${BOLD}★ RECOMMENDED SNI FOR REALITY / HYSTERIA2: ${best_sni}${NC}"
    fi
}
