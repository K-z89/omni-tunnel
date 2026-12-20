#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Kernel Layer 2/3, Classic VPN & Mesh Overlay Tunnels
#  GRE, IPIP, SIT (6in4), VXLAN, WireGuard, AmneziaWG, OpenVPN, SoftEther,
#  StrongSwan (IKEv2/IPsec), Tailscale, ZeroTier, Nebula, Tinc, Slipstream
# ==============================================================================

setup_generic_ip_tunnel() {
    local mode="$1"
    local iface="$2"
    local def_mtu="$3"
    install_deps
    log_step "${mode^^} Kernel Tunnel (+ Optional iptables NAT)"
    read -rp "Public IP of THIS server: " LOCAL_IP
    read -rp "Public IP of PEER server: " REMOTE_IP
    read -rp "Internal tunnel CIDR (e.g. 10.10.10.1/30): " TUNNEL_CIDR
    read -rp "Interface name (default: ${iface}): " IF_NAME; IF_NAME=${IF_NAME:-$iface}
    read -rp "MTU (default: ${def_mtu}): " MTU_VAL; MTU_VAL=${MTU_VAL:-$def_mtu}

    read -rp "Enable iptables NAT port-forwarding through ${IF_NAME}? [y/N]: " DO_NAT
    local nat_cmds=""
    if [[ "${DO_NAT,,}" == "y" ]]; then
        read -rp "Peer INTERNAL tunnel IP (e.g. 10.10.10.2): " PEER_INT_IP
        read -rp "Ports to forward (comma-separated, e.g. 443,8080): " NAT_PORTS
        local pub_if; pub_if=$(get_default_iface)
        nat_cmds="sysctl -w net.ipv4.ip_forward=1 >/dev/null
iptables -t nat -A POSTROUTING -o ${pub_if} -j MASQUERADE
iptables -t nat -A POSTROUTING -o ${IF_NAME} -j MASQUERADE"
        for p in $(echo "$NAT_PORTS" | tr ',' ' '); do
            nat_cmds+="\niptables -t nat -A PREROUTING -p tcp --dport ${p} -j DNAT --to-destination ${PEER_INT_IP}:${p}"
            nat_cmds+="\niptables -t nat -A PREROUTING -p udp --dport ${p} -j DNAT --to-destination ${PEER_INT_IP}:${p}"
        done
    fi

    cat > "/usr/local/bin/start-${IF_NAME}.sh" <<EOF
#!/usr/bin/env bash
ip tunnel del ${IF_NAME} 2>/dev/null || true
ip tunnel add ${IF_NAME} mode ${mode} remote ${REMOTE_IP} local ${LOCAL_IP} ttl 255
ip addr add ${TUNNEL_CIDR} dev ${IF_NAME}
ip link set ${IF_NAME} mtu ${MTU_VAL} up
$(echo -e "$nat_cmds")
EOF
    chmod +x "/usr/local/bin/start-${IF_NAME}.sh"
    create_systemd_service "${IF_NAME}" "${mode^^} Kernel Tunnel (${IF_NAME})" "/usr/local/bin/start-${IF_NAME}.sh" "oneshot" "RemainAfterExit=yes"
    log_ok "${mode^^} tunnel '${IF_NAME}' is UP!"
}

setup_gre()  { setup_generic_ip_tunnel "gre"  "gre1"  "1420"; }
setup_ipip() { setup_generic_ip_tunnel "ipip" "ipip1" "1440"; }
setup_sit()  { setup_generic_ip_tunnel "sit"  "sit1"  "1440"; }

setup_vxlan() {
    install_deps
    log_step "VXLAN Layer-2 Overlay Tunnel"
    read -rp "VNI ID (default: 42): " VNI; VNI=${VNI:-42}
    read -rp "Peer public IP: " REMOTE_IP
    read -rp "UDP port (default: 4789): " VXLAN_PORT; VXLAN_PORT=${VXLAN_PORT:-4789}
    read -rp "Internal CIDR (e.g. 10.20.20.1/24): " VXLAN_CIDR
    local pub_if; pub_if=$(get_default_iface)
    cat > /usr/local/bin/start-vxlan0.sh <<EOF
#!/usr/bin/env bash
ip link del vxlan0 2>/dev/null || true
ip link add vxlan0 type vxlan id ${VNI} dev ${pub_if} remote ${REMOTE_IP} dstport ${VXLAN_PORT}
ip addr add ${VXLAN_CIDR} dev vxlan0
ip link set vxlan0 mtu 1400 up
EOF
    chmod +x /usr/local/bin/start-vxlan0.sh
    open_ufw_port "$VXLAN_PORT" "udp"
    create_systemd_service "vxlan0" "VXLAN Overlay Tunnel" "/usr/local/bin/start-vxlan0.sh" "oneshot" "RemainAfterExit=yes"
    log_ok "VXLAN tunnel (vxlan0) is UP!"
}

setup_wireguard() {
    install_deps
    log_step "WireGuard VPN (Auto Keys, Config & Terminal QR)"
    if command -v apt-get >/dev/null 2>&1; then
        apt-get install -y -qq wireguard qrencode >/dev/null
    fi
    read -rp "UDP port (default: 51820): " WG_PORT; WG_PORT=${WG_PORT:-51820}
    read -rp "Server subnet (default: 10.66.66.1/24): " WG_ADDR; WG_ADDR=${WG_ADDR:-10.66.66.1/24}
    local srv_ip; srv_ip=$(get_public_ip)
    read -rp "Endpoint IP/domain (default: ${srv_ip}): " EP_IP; EP_IP=${EP_IP:-$srv_ip}
    local pub_if; pub_if=$(get_default_iface)

    umask 077
    mkdir -p /etc/wireguard
    wg genkey | tee /etc/wireguard/server_private.key | wg pubkey > /etc/wireguard/server_public.key
    wg genkey | tee /etc/wireguard/client_private.key | wg pubkey > /etc/wireguard/client_public.key
    local s_priv s_pub c_priv c_pub
    s_priv=$(cat /etc/wireguard/server_private.key)
    s_pub=$(cat /etc/wireguard/server_public.key)
    c_priv=$(cat /etc/wireguard/client_private.key)
    c_pub=$(cat /etc/wireguard/client_public.key)

    cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = ${WG_ADDR}
ListenPort = ${WG_PORT}
PrivateKey = ${s_priv}
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -t nat -A POSTROUTING -o ${pub_if} -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -t nat -D POSTROUTING -o ${pub_if} -j MASQUERADE

[Peer]
PublicKey = ${c_pub}
AllowedIPs = 10.66.66.2/32
EOF
    cat > /etc/wireguard/client.conf <<EOF
[Interface]
PrivateKey = ${c_priv}
Address = 10.66.66.2/32
DNS = 1.1.1.1, 8.8.8.8
MTU = 1420

[Peer]
PublicKey = ${s_pub}
Endpoint = ${EP_IP}:${WG_PORT}
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF
    open_ufw_port "$WG_PORT" "udp"
    sysctl -w net.ipv4.ip_forward=1 >/dev/null
    systemctl enable --now wg-quick@wg0
    log_ok "WireGuard wg0 is UP! Client file: /etc/wireguard/client.conf"
    command -v qrencode >/dev/null 2>&1 && qrencode -t ansiutf8 < /etc/wireguard/client.conf
}

setup_openvpn() {
    install_deps
    log_step "OpenVPN Server Installer"
    if command -v apt-get >/dev/null 2>&1; then
        apt-get install -y -qq openvpn easy-rsa >/dev/null
    fi
    log_ok "OpenVPN & Easy-RSA installed. Configure PKI under /etc/openvpn/."
}

setup_strongswan() {
    install_deps
    log_step "StrongSwan (IKEv2 / IPsec VPN)"
    if command -v apt-get >/dev/null 2>&1; then
        apt-get install -y -qq strongswan strongswan-pki libcharon-extra-plugins >/dev/null
    fi
    log_ok "StrongSwan installed. Config path: /etc/ipsec.conf"
}

setup_softether() {
    install_deps
    log_step "SoftEther VPN (SSL-VPN / L2TP / SSTP / OpenVPN)"
    git clone --depth 1 https://github.com/SoftEtherVPN/SoftEtherVPN_Stable.git /opt/softether 2>/dev/null || true
    log_ok "SoftEther source cloned to /opt/softether."
}

setup_tailscale() {
    log_step "Tailscale Mesh VPN"
    curl -fsSL https://tailscale.com/install.sh | sh
    log_ok "Tailscale installed. Run 'tailscale up' to connect."
}

setup_zerotier() {
    log_step "ZeroTier Virtual LAN"
    curl -fsSL https://install.zerotier.com | bash
    read -rp "ZeroTier Network ID (Enter to skip): " ZT_ID
    [[ -n "$ZT_ID" ]] && zerotier-cli join "$ZT_ID"
    log_ok "ZeroTier installed."
}

setup_tinc() {
    install_deps
    log_step "Tinc Mesh VPN"
    if command -v apt-get >/dev/null 2>&1; then
        apt-get install -y -qq tinc >/dev/null
    fi
    log_ok "Tinc installed. Configure under /etc/tinc/."
}
