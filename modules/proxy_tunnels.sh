#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Encrypted, Anti-Censorship & Zero-Trust Proxy Tunnels
#  Hysteria2, Xray (VLESS-Reality), Sing-box, Shadowsocks-Rust, Trojan-Go,
#  TUIC, NaïveProxy, Cloudflared, Ngrok, Pinggy
# ==============================================================================

setup_hysteria2() {
    install_deps
    log_step "Hysteria2 (QUIC/UDP High-Loss Optimized)"
    read -rp "UDP port (default: 443): " HY_PORT; HY_PORT=${HY_PORT:-443}
    local def_pwd; def_pwd=$(gen_token)
    read -rp "Password (Enter for random): " HY_PWD; HY_PWD=${HY_PWD:-$def_pwd}
    read -rp "TLS SNI domain (default: www.bing.com): " HY_SNI; HY_SNI=${HY_SNI:-www.bing.com}

    bash <(curl -fsSL https://get.hy2.sh/) >/dev/null
    mkdir -p /etc/hysteria
    openssl req -x509 -nodes -newkey ec:<(openssl ecparam -name prime256v1) \
        -keyout /etc/hysteria/server.key \
        -out /etc/hysteria/server.crt \
        -subj "/CN=${HY_SNI}" -days 3650 2>/dev/null

    cat > /etc/hysteria/config.yaml <<EOF
listen: :${HY_PORT}

tls:
  cert: /etc/hysteria/server.crt
  key: /etc/hysteria/server.key

auth:
  type: password
  password: ${HY_PWD}

masquerade:
  type: proxy
  proxy:
    url: https://${HY_SNI}
    rewriteHost: true
EOF
    open_ufw_port "$HY_PORT" "udp"
    systemctl enable --now hysteria-server.service
    log_ok "Hysteria2 active!"
    echo -e "  ${BOLD}URI:${NC} ${GREEN}hy2://${HY_PWD}@$(get_public_ip):${HY_PORT}/?insecure=1&sni=${HY_SNI}#OmniTunnel-HY2${NC}"
}

setup_xray_reality() {
    install_deps
    log_step "Xray-core (VLESS + TCP + XTLS-Reality)"
    bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install >/dev/null
    read -rp "Port (default: 443): " X_PORT; X_PORT=${X_PORT:-443}
    read -rp "Target SNI (default: www.cloudflare.com): " X_SNI; X_SNI=${X_SNI:-www.cloudflare.com}

    local uuid keys priv pub sid
    uuid=$(/usr/local/bin/xray uuid)
    keys=$(/usr/local/bin/xray x25519)
    priv=$(echo "$keys" | awk '/Private/ {print $3}')
    pub=$(echo "$keys" | awk '/Public/ {print $3}')
    sid=$(openssl rand -hex 8)

    cat > /usr/local/etc/xray/config.json <<EOF
{
  "inbounds": [
    {
      "port": ${X_PORT},
      "protocol": "vless",
      "settings": {
        "clients": [{ "id": "${uuid}", "flow": "xtls-rprx-vision" }],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "dest": "${X_SNI}:443",
          "serverNames": ["${X_SNI}"],
          "privateKey": "${priv}",
          "shortIds": ["${sid}"]
        }
      }
    }
  ],
  "outbounds": [{ "protocol": "freedom" }]
}
EOF
    open_ufw_port "$X_PORT" "tcp"
    systemctl enable --now xray.service
    systemctl restart xray.service
    log_ok "Xray VLESS-Reality active!"
    echo -e "  ${BOLD}URI:${NC} ${GREEN}vless://${uuid}@$(get_public_ip):${X_PORT}?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${X_SNI}&fp=chrome&pbk=${pub}&sid=${sid}&type=tcp#OmniTunnel-Reality${NC}"
}

setup_singbox() {
    install_deps
    log_step "Sing-box (Universal Proxy Platform)"
    bash <(curl -fsSL https://sing-box.app/deb-install.sh) || curl -fsSL https://sing-box.app/install.sh | sh
    log_ok "Sing-box installed! Config: /etc/sing-box/config.json"
}

setup_shadowsocks_rust() {
    install_deps
    log_step "Shadowsocks-Rust (AEAD-2022)"
    mkdir -p /opt/ss-rust
    local url; url=$(fetch_github_asset "shadowsocks/shadowsocks-rust" "${RUST_ARCH}\.tar\.xz")
    if [[ -z "$url" ]]; then log_err "SS-Rust asset not found."; return 1; fi
    curl -fsSL "$url" -o /tmp/ss.tar.xz
    tar -xJf /tmp/ss.tar.xz -C /opt/ss-rust
    rm -f /tmp/ss.tar.xz
    read -rp "Listen port (default: 8388): " SS_PORT; SS_PORT=${SS_PORT:-8388}
    local ss_key; ss_key=$(openssl rand -base64 32)
    cat > /opt/ss-rust/config.json <<EOF
{
  "server": "0.0.0.0",
  "server_port": ${SS_PORT},
  "password": "${ss_key}",
  "method": "2022-blake3-aes-256-gcm",
  "mode": "tcp_and_udp"
}
EOF
    open_ufw_port "$SS_PORT" "tcp"; open_ufw_port "$SS_PORT" "udp"
    create_systemd_service "ss-rust" "Shadowsocks-Rust Server" "/opt/ss-rust/ssserver -c /opt/ss-rust/config.json" "simple" "Restart=always
RestartSec=3"
    log_ok "Shadowsocks-Rust deployed! Key: ${YELLOW}${ss_key}${NC}"
}

setup_tuic() {
    install_deps
    log_step "TUIC (QUIC-Based High-Throughput Proxy)"
    mkdir -p /opt/tuic
    local url; url=$(fetch_github_asset "EAimTY/tuic" "${RUST_ARCH}")
    if [[ -n "$url" ]]; then
        curl -fsSL "$url" -o /opt/tuic/tuic-server
        chmod +x /opt/tuic/tuic-server
        log_ok "TUIC server downloaded to /opt/tuic/tuic-server"
    else
        log_warn "Fetch TUIC manually from https://github.com/EAimTY/tuic/releases"
    fi
}

setup_cloudflared() {
    install_deps
    log_step "Cloudflare Tunnel (cloudflared)"
    local url; url=$(fetch_github_asset "cloudflare/cloudflared" "cloudflared-linux-${BIN_ARCH}$")
    if [[ -z "$url" ]]; then log_err "cloudflared asset not found."; return 1; fi
    curl -fsSL "$url" -o /usr/local/bin/cloudflared
    chmod +x /usr/local/bin/cloudflared
    read -rp "Cloudflare Tunnel Token (Enter to install binary only): " CF_TOKEN
    if [[ -n "$CF_TOKEN" ]]; then
        cloudflared service install "$CF_TOKEN"
        log_ok "Cloudflare Tunnel service started!"
    else
        log_ok "cloudflared installed at /usr/local/bin/cloudflared"
    fi
}

setup_pinggy() {
    install_deps
    log_step "Pinggy (Instant Zero-Install SSH Tunnel)"
    read -rp "Local port to expose (e.g. 8080): " LPORT
    log_info "Starting Pinggy tunnel (Ctrl+C to stop)..."
    ssh -p 443 -R0:localhost:"${LPORT}" a.pinggy.io
}
