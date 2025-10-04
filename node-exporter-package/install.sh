#!/bin/bash

# Node Exporter Installation Script
# This script installs node_exporter as a systemd service on Linux

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
EXPORTER_USER="node_exporter"
EXPORTER_PORT=9100
INSTALL_DIR="/usr/local/bin"
SERVICE_FILE="/etc/systemd/system/node_exporter.service"

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Node Exporter Installation Script${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root (use sudo)${NC}"
    exit 1
fi

# Check if node_exporter binary exists
if [ ! -f "./node_exporter" ]; then
    echo -e "${RED}Error: node_exporter binary not found in current directory${NC}"
    exit 1
fi

echo -e "${YELLOW}[1/6] Creating system user for node_exporter...${NC}"
if ! id -u $EXPORTER_USER > /dev/null 2>&1; then
    useradd --no-create-home --shell /bin/false $EXPORTER_USER
    echo -e "${GREEN}✓ User created${NC}"
else
    echo -e "${YELLOW}✓ User already exists${NC}"
fi

echo -e "${YELLOW}[2/6] Installing node_exporter binary...${NC}"
cp -f node_exporter $INSTALL_DIR/
chmod +x $INSTALL_DIR/node_exporter
chown $EXPORTER_USER:$EXPORTER_USER $INSTALL_DIR/node_exporter
echo -e "${GREEN}✓ Binary installed to $INSTALL_DIR${NC}"

echo -e "${YELLOW}[3/6] Creating systemd service file...${NC}"
cat > $SERVICE_FILE <<EOF
[Unit]
Description=Node Exporter
Documentation=https://github.com/prometheus/node_exporter
After=network-online.target

[Service]
Type=simple
User=$EXPORTER_USER
Group=$EXPORTER_USER
ExecStart=$INSTALL_DIR/node_exporter \\
    --web.listen-address=:$EXPORTER_PORT \\
    --collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)(\$|/)
SyslogIdentifier=node_exporter
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
echo -e "${GREEN}✓ Service file created${NC}"

echo -e "${YELLOW}[4/6] Reloading systemd daemon...${NC}"
systemctl daemon-reload
echo -e "${GREEN}✓ Daemon reloaded${NC}"

echo -e "${YELLOW}[5/6] Starting node_exporter service...${NC}"
systemctl enable node_exporter
systemctl restart node_exporter
echo -e "${GREEN}✓ Service started and enabled${NC}"

echo -e "${YELLOW}[6/6] Verifying installation...${NC}"
sleep 2
if systemctl is-active --quiet node_exporter; then
    echo -e "${GREEN}✓ Node Exporter is running${NC}"

    # Test metrics endpoint
    if curl -s http://localhost:$EXPORTER_PORT/metrics > /dev/null; then
        echo -e "${GREEN}✓ Metrics endpoint is responding${NC}"
    else
        echo -e "${YELLOW}⚠ Metrics endpoint may not be accessible (check firewall)${NC}"
    fi
else
    echo -e "${RED}✗ Node Exporter failed to start${NC}"
    echo -e "${YELLOW}Run 'sudo systemctl status node_exporter' for details${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Installation Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "Node Exporter is now running on port ${GREEN}$EXPORTER_PORT${NC}"
echo -e "Metrics endpoint: ${GREEN}http://$(hostname -I | awk '{print $1}'):$EXPORTER_PORT/metrics${NC}"
echo ""
echo -e "Useful commands:"
echo -e "  - Check status: ${YELLOW}sudo systemctl status node_exporter${NC}"
echo -e "  - View logs:    ${YELLOW}sudo journalctl -u node_exporter -f${NC}"
echo -e "  - Restart:      ${YELLOW}sudo systemctl restart node_exporter${NC}"
echo -e "  - Stop:         ${YELLOW}sudo systemctl stop node_exporter${NC}"
echo ""
echo -e "${GREEN}You can now register this server in the monitoring platform${NC}"
echo -e "${GREEN}with host=$(hostname -I | awk '{print $1}') and port=$EXPORTER_PORT${NC}"
echo ""