#!/usr/bin/env bash
# ==============================================================================
#  OMNI-TUNNEL :: Web UI Dashboard Service Manager
# ==============================================================================

manage_web_ui() {
    log_step "Omni-Tunnel Web UI Dashboard (Dark Matte • Zero-Dependency)"
    if ! command -v python3 >/dev/null 2>&1; then
        log_info "Installing python3..."
        if command -v apt-get >/dev/null 2>&1; then
            apt-get update -qq && apt-get install -y -qq python3 >/dev/null
        elif command -v dnf >/dev/null 2>&1; then
            dnf install -y -q python3 >/dev/null
        fi
    fi

    echo "  1) Start / Enable Web UI Dashboard (systemd)"
    echo "  2) Stop & Disable Web UI Dashboard"
    echo "  3) Check Web UI Status"
    echo "  0) Back"
    read -rp "Select [0-3]: " WMODE

    case "$WMODE" in
        1)
            read -rp "Web UI port (default: 8090): " WPORT
            WPORT=${WPORT:-8090}
            open_ufw_port "$WPORT" "tcp"
            local script_path="${SCRIPT_DIR}/modules/web_ui.py"
            chmod +x "$script_path"
            read -rp "Optional Basic Auth username (Enter to disable auth): " WUSER
            local env_auth="OMNI_WEB_PORT=${WPORT}"
            if [[ -n "$WUSER" ]]; then
                read -rsp "Basic Auth password for '${WUSER}': " WPASS
                echo ""
                env_auth="${env_auth} OMNI_WEB_USER=${WUSER} OMNI_WEB_PASS=${WPASS}"
            fi
            create_systemd_service "omni-webui" "Omni-Tunnel Web Dashboard" "/usr/bin/env ${env_auth} python3 ${script_path}" "simple" "Restart=always
RestartSec=3"
            local pub_ip; pub_ip=$(get_public_ip)
            log_ok "Web UI Dashboard is LIVE!"
            echo -e "  ${BOLD}URL:${NC} ${GREEN}http://${pub_ip}:${WPORT}${NC}"
            echo -e "  ${DIM}Tip: Restrict access to your IP with UFW or run behind an SSH tunnel/reverse proxy.${NC}"
            ;;
        2)
            systemctl stop omni-webui.service 2>/dev/null || true
            systemctl disable omni-webui.service 2>/dev/null || true
            log_ok "Omni-Tunnel Web UI stopped and disabled."
            ;;
        3)
            echo -e "  omni-webui: $(get_svc_badge omni-webui)"
            ;;
        *) return 0 ;;
    esac
}
