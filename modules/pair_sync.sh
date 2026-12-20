#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: One-Click Two-Server Pair Sync (Iran <-> Foreign)
#  Generates a ready-to-paste single command on the Foreign/Server node
#  and applies it non-interactively on the Entry/Client node.
# ==============================================================================

print_pair_command() {
    local proto="$1"
    local ip="$2"
    local port="$3"
    local token="$4"
    local transport="${5:-tcp}"
    local svc_port="${6:-443}"

    echo -e "\n${CYAN}  ┌──────────────── ONE-CLICK PAIR COMMAND (COPY TO CLIENT NODE) ───────────────┐${NC}"
    echo -e "  ${GREEN}${BOLD}sudo ./omni-tunnel.sh --pair ${proto} --host ${ip} --port ${port} --token ${token} --transport ${transport} --svc-port ${svc_port}${NC}"
    echo -e "${CYAN}  └─────────────────────────────────────────────────────────────────────────────┘${NC}"
    echo -e "  ${DIM}Paste the command above on your Entry / Iran server to connect instantly.${NC}\n"
}

generate_pair_wizard() {
    log_step "One-Click Pair Command Generator"
    read -rp "Protocol [backhaul/rathole/frp] (default: backhaul): " PROTO
    PROTO=${PROTO:-backhaul}
    local def_ip; def_ip=$(get_public_ip)
    read -rp "Foreign / Server Public IP (default: ${def_ip}): " SRV_IP
    SRV_IP=${SRV_IP:-$def_ip}
    read -rp "Tunnel Control Port (default: 3080): " T_PORT
    T_PORT=${T_PORT:-3080}
    local def_tok; def_tok=$(gen_token)
    read -rp "Auth Token (Enter for random): " TOKEN
    TOKEN=${TOKEN:-$def_tok}
    read -rp "Transport (for backhaul, default: tcp): " TRANS
    TRANS=${TRANS:-tcp}
    read -rp "Forwarded Service Port (for rathole/frp, default: 443): " S_PORT
    S_PORT=${S_PORT:-443}

    print_pair_command "$PROTO" "$SRV_IP" "$T_PORT" "$TOKEN" "$TRANS" "$S_PORT"
}

apply_pair_client() {
    local proto="$1"
    local host="$2"
    local port="$3"
    local token="$4"
    local transport="${5:-tcp}"
    local svc_port="${6:-443}"

    if [[ -z "$proto" || -z "$host" || -z "$port" || -z "$token" ]]; then
        log_err "Missing required --pair arguments. Need: --pair <proto> --host <ip> --port <p> --token <t>"
        exit 1
    fi

    install_deps
    log_step "Auto-Pairing Client: ${proto^^} -> ${host}:${port}"

    case "${proto,,}" in
        backhaul)
            mkdir -p /opt/backhaul
            if [[ ! -x /opt/backhaul/backhaul ]]; then
                local url; url=$(fetch_github_asset "Musixal/Backhaul" "linux_${BIN_ARCH}\.tar\.gz")
                if [[ -z "$url" ]]; then log_err "Backhaul binary download URL not found."; exit 1; fi
                curl -fsSL "$url" -o /tmp/backhaul.tar.gz
                tar -xzf /tmp/backhaul.tar.gz -C /opt/backhaul
                chmod +x /opt/backhaul/backhaul
                rm -f /tmp/backhaul.tar.gz
            fi
            cat > /opt/backhaul/config.toml <<EOF
[client]
remote_addr = "${host}:${port}"
transport = "${transport}"
token = "${token}"
connection_pool = 8
aggressive_pool = false
keepalive_period = 75
nodelay = true
retry_interval = 3
dial_timeout = 10
EOF
            create_systemd_service "backhaul" "Backhaul Reverse Tunnel" "/opt/backhaul/backhaul -c /opt/backhaul/config.toml" "simple" "Restart=always
RestartSec=3
LimitNOFILE=1048576"
            log_ok "Backhaul client paired and started -> ${host}:${port} (${transport})"
            ;;

        rathole)
            mkdir -p /opt/rathole
            if [[ ! -x /opt/rathole/rathole ]]; then
                local url; url=$(fetch_github_asset "rathole-org/rathole" "${RUST_ARCH}\.zip")
                if [[ -z "$url" ]]; then log_err "Rathole binary download URL not found."; exit 1; fi
                curl -fsSL "$url" -o /tmp/rathole.zip
                unzip -o -q /tmp/rathole.zip -d /opt/rathole
                chmod +x /opt/rathole/rathole
                rm -f /tmp/rathole.zip
            fi
            cat > /opt/rathole/config.toml <<EOF
[client]
remote_addr = "${host}:${port}"

[client.services.main]
token = "${token}"
local_addr = "127.0.0.1:${svc_port}"
EOF
            create_systemd_service "rathole" "Rathole Reverse Tunnel" "/opt/rathole/rathole /opt/rathole/config.toml" "simple" "Restart=always
RestartSec=3
LimitNOFILE=1048576"
            log_ok "Rathole client paired and started -> ${host}:${port} (local :${svc_port})"
            ;;

        frp)
            mkdir -p /opt/frp
            if [[ ! -x /opt/frp/frpc ]]; then
                local url; url=$(fetch_github_asset "fatedier/frp" "linux_${BIN_ARCH}\.tar\.gz")
                if [[ -z "$url" ]]; then log_err "FRP binary download URL not found."; exit 1; fi
                curl -fsSL "$url" -o /tmp/frp.tar.gz
                tar -xzf /tmp/frp.tar.gz -C /opt/frp --strip-components=1
                rm -f /tmp/frp.tar.gz
            fi
            cat > /opt/frp/frpc.toml <<EOF
serverAddr = "${host}"
serverPort = ${port}
auth.method = "token"
auth.token = "${token}"
transport.tcpMux = true

[[proxies]]
name = "omni_proxy"
type = "tcp"
localIP = "127.0.0.1"
localPort = ${svc_port}
remotePort = ${svc_port}
EOF
            create_systemd_service "frpc" "FRP Client" "/opt/frp/frpc -c /opt/frp/frpc.toml" "simple" "Restart=always
RestartSec=3"
            log_ok "FRP client paired and started -> ${host}:${port} (service :${svc_port})"
            ;;

        *)
            log_err "Unsupported pair protocol: ${proto}. Supported: backhaul, rathole, frp."
            exit 1
            ;;
    esac
}
