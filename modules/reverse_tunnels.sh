#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Reverse, Relay & Iran-Kharej Tunnel Engines
#  Backhaul, Rathole, FRP, GOST, Chisel, Realm, WaterWall, Paqet, BackPack,
#  Azumi Rathole, Smite Panel, SSH Tunnel, Bore, Pinggy
# ==============================================================================

setup_backhaul() {
    install_deps
    log_step "Backhaul (Reverse: tcp / tcpmux / udp / ws / wsmux / wss / wssmux)"
    read -rp "Role: [1] Foreign / Server  [2] Iran / Client: " ROLE
    read -rp "Transport [tcp/tcpmux/ws/wsmux/wss/wssmux/udp] (default: tcp): " TRANSPORT
    TRANSPORT=${TRANSPORT:-tcp}
    read -rp "Tunnel control port (default: 3080): " TUNNEL_PORT
    TUNNEL_PORT=${TUNNEL_PORT:-3080}
    local def_tok; def_tok=$(gen_token)
    read -rp "Auth token (Enter for random): " TOKEN
    TOKEN=${TOKEN:-$def_tok}

    mkdir -p /opt/backhaul
    local url; url=$(fetch_github_asset "Musixal/Backhaul" "linux_${BIN_ARCH}\.tar\.gz")
    if [[ -z "$url" ]]; then
        log_err "Download URL not found. Place binary manually at /opt/backhaul/backhaul."
        return 1
    fi
    curl -fsSL "$url" -o /tmp/backhaul.tar.gz
    tar -xzf /tmp/backhaul.tar.gz -C /opt/backhaul
    chmod +x /opt/backhaul/backhaul
    rm -f /tmp/backhaul.tar.gz

    if [[ "$ROLE" == "1" ]]; then
        read -rp "Forwarded ports (comma-separated, e.g. 443,8080,2053): " PORTS
        local fp; fp=$(echo "$PORTS" | tr ',' '\n' | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -v '^$' | awk '{print "  \""$1"\","}')
        cat > /opt/backhaul/config.toml <<EOF
[server]
bind_addr = "0.0.0.0:${TUNNEL_PORT}"
transport = "${TRANSPORT}"
accept_udp = true
token = "${TOKEN}"
keepalive_period = 75
nodelay = true
heartbeat = 40
channel_size = 2048
mux_con = 8
ports = [
${fp}
]
EOF
        open_ufw_port "$TUNNEL_PORT" "tcp"
    else
        read -rp "Foreign server IP or domain: " REMOTE_IP
        cat > /opt/backhaul/config.toml <<EOF
[client]
remote_addr = "${REMOTE_IP}:${TUNNEL_PORT}"
transport = "${TRANSPORT}"
token = "${TOKEN}"
connection_pool = 8
aggressive_pool = false
keepalive_period = 75
nodelay = true
retry_interval = 3
dial_timeout = 10
EOF
    fi
    create_systemd_service "backhaul" "Backhaul Reverse Tunnel" "/opt/backhaul/backhaul -c /opt/backhaul/config.toml" "simple" "Restart=always
RestartSec=3
LimitNOFILE=1048576"
    log_ok "Backhaul deployed! Token: ${YELLOW}${TOKEN}${NC}"
}

setup_rathole() {
    install_deps
    log_step "Rathole (Rust Reverse Tunnel + Noise / TLS)"
    read -rp "Role: [1] Foreign / Server  [2] Iran / Client: " ROLE
    read -rp "Tunnel control port (default: 2333): " TUNNEL_PORT
    TUNNEL_PORT=${TUNNEL_PORT:-2333}
    read -rp "Service port (default: 443): " SVC_PORT
    SVC_PORT=${SVC_PORT:-443}
    local def_tok; def_tok=$(gen_token)
    read -rp "Auth token (Enter for random): " TOKEN
    TOKEN=${TOKEN:-$def_tok}

    mkdir -p /opt/rathole
    local url; url=$(fetch_github_asset "rathole-org/rathole" "${RUST_ARCH}\.zip")
    if [[ -z "$url" ]]; then
        log_err "Download URL not found."
        return 1
    fi
    curl -fsSL "$url" -o /tmp/rathole.zip
    unzip -o -q /tmp/rathole.zip -d /opt/rathole
    chmod +x /opt/rathole/rathole
    rm -f /tmp/rathole.zip

    if [[ "$ROLE" == "1" ]]; then
        cat > /opt/rathole/config.toml <<EOF
[server]
bind_addr = "0.0.0.0:${TUNNEL_PORT}"

[server.services.main]
token = "${TOKEN}"
bind_addr = "0.0.0.0:${SVC_PORT}"
EOF
        open_ufw_port "$TUNNEL_PORT" "tcp"
        open_ufw_port "$SVC_PORT" "tcp"
    else
        read -rp "Foreign server IP or domain: " REMOTE_IP
        cat > /opt/rathole/config.toml <<EOF
[client]
remote_addr = "${REMOTE_IP}:${TUNNEL_PORT}"

[client.services.main]
token = "${TOKEN}"
local_addr = "127.0.0.1:${SVC_PORT}"
EOF
    fi
    create_systemd_service "rathole" "Rathole Reverse Tunnel" "/opt/rathole/rathole /opt/rathole/config.toml" "simple" "Restart=always
RestartSec=3
LimitNOFILE=1048576"
    log_ok "Rathole deployed! Token: ${YELLOW}${TOKEN}${NC}"
}

setup_frp() {
    install_deps
    log_step "FRP (Fast Reverse Proxy: frps / frpc)"
    read -rp "Role: [1] Foreign / Server (frps)  [2] Iran / Client (frpc): " ROLE
    read -rp "Bind port (default: 7000): " TUNNEL_PORT; TUNNEL_PORT=${TUNNEL_PORT:-7000}
    local def_tok; def_tok=$(gen_token)
    read -rp "Auth token (Enter for random): " TOKEN; TOKEN=${TOKEN:-$def_tok}

    mkdir -p /opt/frp
    local url; url=$(fetch_github_asset "fatedier/frp" "linux_${BIN_ARCH}\.tar\.gz")
    if [[ -z "$url" ]]; then log_err "FRP asset not found."; return 1; fi
    curl -fsSL "$url" -o /tmp/frp.tar.gz
    tar -xzf /tmp/frp.tar.gz -C /opt/frp --strip-components=1
    rm -f /tmp/frp.tar.gz

    if [[ "$ROLE" == "1" ]]; then
        cat > /opt/frp/frps.toml <<EOF
bindPort = ${TUNNEL_PORT}
auth.method = "token"
auth.token = "${TOKEN}"
transport.tcpMux = true
EOF
        open_ufw_port "$TUNNEL_PORT" "tcp"
        create_systemd_service "frps" "FRP Server" "/opt/frp/frps -c /opt/frp/frps.toml" "simple" "Restart=always
RestartSec=3"
    else
        read -rp "Foreign server IP: " REMOTE_IP
        read -rp "Protocol [tcp/udp] (default: tcp): " PROTO; PROTO=${PROTO:-tcp}
        read -rp "Service port (default: 443): " SVC_PORT; SVC_PORT=${SVC_PORT:-443}
        cat > /opt/frp/frpc.toml <<EOF
serverAddr = "${REMOTE_IP}"
serverPort = ${TUNNEL_PORT}
auth.method = "token"
auth.token = "${TOKEN}"
transport.tcpMux = true

[[proxies]]
name = "omni_proxy"
type = "${PROTO}"
localIP = "127.0.0.1"
localPort = ${SVC_PORT}
remotePort = ${SVC_PORT}
EOF
        create_systemd_service "frpc" "FRP Client" "/opt/frp/frpc -c /opt/frp/frpc.toml" "simple" "Restart=always
RestartSec=3"
    fi
    log_ok "FRP deployed! Token: ${YELLOW}${TOKEN}${NC}"
}

setup_gost() {
    install_deps
    log_step "GOST (Multi-Hop, Relay+TLS, WSS, KCP, TCP/UDP Forward)"
    mkdir -p /opt/gost
    local url; url=$(fetch_github_asset "go-gost/gost" "linux_${BIN_ARCH}\.tar\.gz")
    if [[ -z "$url" ]]; then log_err "GOST asset not found."; return 1; fi
    curl -fsSL "$url" -o /tmp/gost.tar.gz
    tar -xzf /tmp/gost.tar.gz -C /opt/gost
    chmod +x /opt/gost/gost
    rm -f /tmp/gost.tar.gz

    read -rp "Mode: [1] TCP/UDP Forward  [2] Relay+TLS Server  [3] Relay+WSS Server: " MODE
    if [[ "$MODE" == "1" ]]; then
        read -rp "Local listen port: " LPORT
        read -rp "Remote target IP:PORT: " TARGET
        EXEC="/opt/gost/gost -L=tcp://:${LPORT}/${TARGET} -L=udp://:${LPORT}/${TARGET}"
        open_ufw_port "$LPORT" "tcp"; open_ufw_port "$LPORT" "udp"
    elif [[ "$MODE" == "2" ]]; then
        read -rp "Relay TLS port (default: 8443): " RPORT; RPORT=${RPORT:-8443}
        EXEC="/opt/gost/gost -L=relay+tls://:${RPORT}"
        open_ufw_port "$RPORT" "tcp"
    else
        read -rp "Relay WSS port (default: 8443): " RPORT; RPORT=${RPORT:-8443}
        EXEC="/opt/gost/gost -L=relay+wss://:${RPORT}"
        open_ufw_port "$RPORT" "tcp"
    fi
    create_systemd_service "gost" "GOST Tunnel" "$EXEC" "simple" "Restart=always
RestartSec=3
LimitNOFILE=1048576"
    log_ok "GOST is active!"
}

setup_chisel() {
    install_deps
    log_step "Chisel (TCP/UDP over HTTP WebSocket)"
    read -rp "Role: [1] Server  [2] Client: " ROLE
    read -rp "Control port (default: 8080): " CPORT; CPORT=${CPORT:-8080}
    local def_auth="omni:$(gen_token | cut -c1-12)"
    read -rp "Auth user:pass (Enter for random): " AUTH; AUTH=${AUTH:-$def_auth}

    mkdir -p /opt/chisel
    local url; url=$(fetch_github_asset "jpillora/chisel" "linux_${BIN_ARCH}\.gz")
    if [[ -z "$url" ]]; then log_err "Chisel asset not found."; return 1; fi
    curl -fsSL "$url" | gunzip > /opt/chisel/chisel
    chmod +x /opt/chisel/chisel

    if [[ "$ROLE" == "1" ]]; then
        EXEC="/opt/chisel/chisel server --port ${CPORT} --reverse --auth ${AUTH}"
        open_ufw_port "$CPORT" "tcp"
    else
        read -rp "Server IP/domain: " SIP
        read -rp "Reverse spec (e.g. R:443:127.0.0.1:443): " MAP
        EXEC="/opt/chisel/chisel client --auth ${AUTH} http://${SIP}:${CPORT} ${MAP}"
    fi
    create_systemd_service "chisel" "Chisel WS Tunnel" "$EXEC" "simple" "Restart=always
RestartSec=3"
    log_ok "Chisel deployed! Auth: ${YELLOW}${AUTH}${NC}"
}

setup_realm() {
    install_deps
    log_step "Realm (Rust Zero-Copy TCP/UDP Port Forwarder)"
    mkdir -p /opt/realm
    local url; url=$(fetch_github_asset "zhboner/realm" "${RUST_ARCH}\.tar\.gz")
    if [[ -z "$url" ]]; then log_err "Realm asset not found."; return 1; fi
    curl -fsSL "$url" -o /tmp/realm.tar.gz
    tar -xzf /tmp/realm.tar.gz -C /opt/realm
    chmod +x /opt/realm/realm
    rm -f /tmp/realm.tar.gz

    read -rp "Local listen port: " LPORT
    read -rp "Remote IP:PORT: " REMOTE
    cat > /opt/realm/config.toml <<EOF
[network]
no_tcp = false
use_udp = true

[[endpoints]]
listen = "0.0.0.0:${LPORT}"
remote = "${REMOTE}"
EOF
    open_ufw_port "$LPORT" "tcp"; open_ufw_port "$LPORT" "udp"
    create_systemd_service "realm" "Realm Forwarder" "/opt/realm/realm -c /opt/realm/config.toml" "simple" "Restart=always
RestartSec=3
LimitNOFILE=1048576"
    log_ok "Realm forwarding ${LPORT} -> ${REMOTE}"
}

setup_waterwall() {
    install_deps
    log_step "WaterWall (Modular C Networking Core: Reality/Mux/KCP/QUIC/Reverse)"
    mkdir -p /opt/waterwall
    local url; url=$(fetch_github_asset "radkesvat/WaterWall" "linux-${BIN_ARCH}|WaterWall-linux")
    if [[ -n "$url" ]]; then
        curl -fsSL "$url" -o /tmp/ww.zip || true
        unzip -o -q /tmp/ww.zip -d /opt/waterwall 2>/dev/null || true
        rm -f /tmp/ww.zip
        chmod +x /opt/waterwall/WaterWall 2>/dev/null || true
        log_ok "WaterWall downloaded to /opt/waterwall"
    else
        log_warn "Check https://github.com/radkesvat/WaterWall/releases for manual binary placement."
    fi
}

setup_paqet_tunnel() {
    install_deps
    log_step "Paqet Tunnel (Encrypted KCP Raw-Packet Iran <-> Abroad Link)"
    log_info "Launching official paqet-tunnel installer..."
    git clone --depth 1 https://github.com/g3ntrix/paqet-tunnel.git /opt/paqet-tunnel 2>/dev/null || \
        (cd /opt/paqet-tunnel && git pull -q)
    log_ok "Repository cloned to /opt/paqet-tunnel. Run its interactive script to pair Server A & B."
}

setup_azumi_rathole() {
    install_deps
    log_step "Azumi Rathole (Multi-Kharej / IPv6 / Noise-TLS Reverse Tunnel)"
    git clone --depth 1 https://github.com/Azumi67/Rathole_reverseTunnel.git /opt/azumi-rathole 2>/dev/null || \
        (cd /opt/azumi-rathole && git pull -q)
    log_ok "Azumi Rathole toolkit placed in /opt/azumi-rathole."
}

setup_smite_webui() {
    install_deps
    log_step "Smite (WebUI + CLI Manager for GOST, Backhaul, FRP, Chisel, Rathole)"
    git clone --depth 1 https://github.com/zZedix/Smite.git /opt/smite 2>/dev/null || \
        (cd /opt/smite && git pull -q)
    log_ok "Smite cloned to /opt/smite. Follow its README to start the WebUI."
}

setup_bore() {
    install_deps
    log_step "Bore (Ultra-Minimal Rust TCP Reverse Tunnel)"
    mkdir -p /opt/bore
    local url; url=$(fetch_github_asset "ekzhang/bore" "${RUST_ARCH}\.tar\.gz")
    if [[ -z "$url" ]]; then log_err "Bore asset not found."; return 1; fi
    curl -fsSL "$url" -o /tmp/bore.tar.gz
    tar -xzf /tmp/bore.tar.gz -C /opt/bore
    chmod +x /opt/bore/bore
    rm -f /tmp/bore.tar.gz
    read -rp "Role: [1] Server  [2] Client: " ROLE
    if [[ "$ROLE" == "1" ]]; then
        create_systemd_service "bore" "Bore TCP Server" "/opt/bore/bore server" "simple" "Restart=always
RestartSec=3"
    else
        read -rp "Local port: " LPORT
        read -rp "Remote bore server IP: " RHOST
        create_systemd_service "bore" "Bore TCP Client" "/opt/bore/bore local ${LPORT} --to ${RHOST}" "simple" "Restart=always
RestartSec=3"
    fi
    log_ok "Bore deployed!"
}

setup_ssh_tunnel() {
    install_deps
    log_step "Persistent SSH Reverse / Local Tunnel"
    read -rp "Remote SSH IP: " SSH_HOST
    read -rp "Remote SSH Port (default: 22): " SSH_PORT; SSH_PORT=${SSH_PORT:-22}
    read -rp "Remote SSH User (default: root): " SSH_USER; SSH_USER=${SSH_USER:-root}
    read -rp "Forward spec (e.g. -R 0.0.0.0:8443:127.0.0.1:443): " FWD_SPEC
    local exec_cmd="/usr/bin/ssh -N -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=no -p ${SSH_PORT} ${FWD_SPEC} ${SSH_USER}@${SSH_HOST}"
    create_systemd_service "omni-ssh" "Persistent SSH Tunnel" "$exec_cmd" "simple" "Restart=always
RestartSec=5"
    log_ok "SSH tunnel service (omni-ssh) created!"
}

setup_socat_relay() {
    install_deps
    log_step "Socat Raw TCP/UDP Relay"
    read -rp "Local listen port: " LPORT
    read -rp "Remote target IP:PORT: " TARGET
    open_ufw_port "$LPORT" "tcp"
    create_systemd_service "omni-socat" "Socat TCP Relay" "/usr/bin/socat TCP4-LISTEN:${LPORT},fork,reuseaddr TCP4:${TARGET}" "simple" "Restart=always
RestartSec=3"
    log_ok "Socat relaying ${LPORT} -> ${TARGET}"
}
