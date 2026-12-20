#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Core UI, Logging, GitHub Fetcher & Systemd Helpers
# ==============================================================================

export RED='\033[0;31m'
export GREEN='\033[0;32m'
export YELLOW='\033[1;33m'
export BLUE='\033[0;34m'
export CYAN='\033[0;36m'
export MAGENTA='\033[0;35m'
export WHITE='\033[1;37m'
export BOLD='\033[1m'
export DIM='\033[2m'
export NC='\033[0m'

log_info()  { echo -e "${CYAN}[INFO]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC}   $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_err()   { echo -e "${RED}[ERR]${NC}  $1"; }
log_step()  { echo -e "\n${MAGENTA}${BOLD}━━━ $1 ━━━${NC}"; }

pause() {
    echo ""
    read -rp "$(echo -e "${DIM}Press [Enter] to continue...${NC}")" _
}

check_root() {
    if [[ ${EUID} -ne 0 ]]; then
        log_err "Run as root: sudo bash omni-tunnel.sh"
        exit 1
    fi
}

detect_arch() {
    ARCH=$(uname -m)
    case "${ARCH}" in
        x86_64)  BIN_ARCH="amd64"; RUST_ARCH="x86_64-unknown-linux-gnu"; GO_ARCH="amd64" ;;
        aarch64) BIN_ARCH="arm64"; RUST_ARCH="aarch64-unknown-linux-gnu"; GO_ARCH="arm64" ;;
        armv7l)  BIN_ARCH="arm";   RUST_ARCH="armv7-unknown-linux-gnueabihf"; GO_ARCH="armv7" ;;
        *) log_err "Unsupported CPU architecture: ${ARCH}"; exit 1 ;;
    esac
    export ARCH BIN_ARCH RUST_ARCH GO_ARCH
}

gen_token() {
    if command -v openssl >/dev/null 2>&1; then
        openssl rand -hex 16
    else
        head -c 32 /dev/urandom | sha256sum | cut -c1-32
    fi
}

get_public_ip() {
    curl -fsSL --max-time 3 https://api.ipify.org 2>/dev/null || \
    curl -fsSL --max-time 3 https://ifconfig.me 2>/dev/null || \
    echo "YOUR_SERVER_IP"
}

get_default_iface() {
    ip route show default 2>/dev/null | awk '/default/ {print $5}' | head -n 1 || echo "eth0"
}

install_deps() {
    auto_bootstrap_deps
}

auto_bootstrap_deps() {
    local required_cmds=(curl wget unzip tar ip iptables openssl jq socat git gzip bc ping python3 iperf3)
    local missing=()
    for cmd in "${required_cmds[@]}"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing+=("$cmd")
        fi
    done

    if [[ ${#missing[@]} -eq 0 ]]; then
        return 0
    fi

    log_info "Auto-installing missing requirements: ${missing[*]}..."
    if command -v apt-get >/dev/null 2>&1; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq >/dev/null 2>&1 || true
        apt-get install -y -qq curl wget unzip tar iproute2 iptables openssl jq socat ca-certificates git gzip bc iputils-ping python3 iperf3 >/dev/null 2>&1 || true
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q curl wget unzip tar iproute iptables openssl jq socat ca-certificates git gzip bc iputils python3 iperf3 >/dev/null 2>&1 || true
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q curl wget unzip tar iproute iptables openssl jq socat ca-certificates git gzip bc iputils python3 iperf3 >/dev/null 2>&1 || true
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache curl wget unzip tar iproute2 iptables openssl jq socat ca-certificates git gzip bc iputils python3 iperf3 bash >/dev/null 2>&1 || true
    else
        log_warn "Unknown package manager. Missing commands: ${missing[*]}"
        return 1
    fi
    log_ok "All required dependencies are installed and ready!"
}

open_ufw_port() {
    local port="$1"
    local proto="${2:-tcp}"
    if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
        read -rp "UFW is active. Allow ${port}/${proto}? [y/N]: " ans
        if [[ "${ans,,}" == "y" ]]; then
            ufw allow "${port}/${proto}" >/dev/null
            log_ok "Allowed ${port}/${proto} in UFW."
        fi
    fi
}

get_svc_badge() {
    local svc="$1"
    if systemctl is-active --quiet "${svc}.service" 2>/dev/null; then
        echo -e "${GREEN}● ON${NC}"
    elif systemctl list-unit-files --type=service 2>/dev/null | grep -q "^${svc}.service"; then
        echo -e "${YELLOW}● STOP${NC}"
    else
        echo -e "${DIM}○ OFF${NC}"
    fi
}

fetch_github_asset() {
    local repo="$1"
    local pattern="$2"
    local api_url="https://api.github.com/repos/${repo}/releases/latest"
    curl -fsSL "$api_url" 2>/dev/null \
        | grep -oE '"browser_download_url":[[:space:]]*"[^"]+"' \
        | cut -d'"' -f4 \
        | grep -E "$pattern" \
        | head -n 1 || true
}

create_systemd_service() {
    local name="$1"
    local desc="$2"
    local exec_cmd="$3"
    local svc_type="${4:-simple}"
    local extra_opts="${5:-}"

    cat > "/etc/systemd/system/${name}.service" <<EOF
[Unit]
Description=${desc}
After=network-online.target
Wants=network-online.target

[Service]
Type=${svc_type}
ExecStart=${exec_cmd}
${extra_opts}

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable --now "${name}.service"
}

print_banner() {
    clear 2>/dev/null || true
    echo -e "${MAGENTA}${BOLD}"
    echo "   ██████╗ ███╗   ███╗███╗   ██╗██╗    ████████╗██╗   ██╗███╗   ██╗███╗   ██╗███████╗██╗     "
    echo "  ██╔═══██╗████╗ ████║████╗  ██║██║    ╚══██╔══╝██║   ██║████╗  ██║████╗  ██║██╔════╝██║     "
    echo "  ██║   ██║██╔████╔██║██╔██╗ ██║██║       ██║   ██║   ██║██╔██╗ ██║██╔██╗ ██║█████╗  ██║     "
    echo "  ██║   ██║██║╚██╔╝██║██║╚██╗██║██║       ██║   ██║   ██║██║╚██╗██║██║╚██╗██║██╔══╝  ██║     "
    echo "  ╚██████╔╝██║ ╚═╝ ██║██║ ╚████║██║       ██║   ╚██████╔╝██║ ╚████║██║ ╚████║███████╗███████╗"
    echo "   ╚═════╝ ╚═╝     ╚═╝╚═╝  ╚═══╝╚═╝       ╚═╝    ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═══╝╚══════╝╚══════╝"
    echo -e "${NC}${DIM}        Universal Multi-Protocol Tunnel Orchestrator  |  Arch: ${ARCH}  |  IP: $(get_public_ip)${NC}\n"
}
