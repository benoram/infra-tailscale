#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}Tailscale Ubuntu Exit Node Deployment${NC}"
echo "======================================="
echo

# Check if running as root or with sudo
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root or with sudo${NC}"
    exit 1
fi

# Check if Tailscale is already installed
if command -v tailscale &> /dev/null; then
    echo -e "${GREEN}✓ Tailscale is already installed${NC}"
    tailscale version
else
    echo -e "${YELLOW}Installing Tailscale...${NC}"

    # Install Tailscale using official script
    curl -fsSL https://tailscale.com/install.sh | sh

    echo -e "${GREEN}✓ Tailscale installed${NC}"
fi

echo
echo -e "${YELLOW}Configuring system for exit node...${NC}"

# Enable IP forwarding (check if already configured to avoid duplicates)
if ! grep -q "net.ipv4.ip_forward = 1" /etc/sysctl.d/99-tailscale.conf 2>/dev/null; then
    echo 'net.ipv4.ip_forward = 1' | tee -a /etc/sysctl.d/99-tailscale.conf
fi
if ! grep -q "net.ipv6.conf.all.forwarding = 1" /etc/sysctl.d/99-tailscale.conf 2>/dev/null; then
    echo 'net.ipv6.conf.all.forwarding = 1' | tee -a /etc/sysctl.d/99-tailscale.conf
fi
sysctl -p /etc/sysctl.d/99-tailscale.conf

echo -e "${GREEN}✓ IP forwarding enabled${NC}"

# Configure firewall if ufw is active
if systemctl is-active --quiet ufw; then
    echo -e "${YELLOW}Configuring UFW firewall...${NC}"

    # Detect default network interface
    DEFAULT_IFACE=$(ip route | grep '^default' | awk '{print $5}' | head -n1)
    if [ -z "$DEFAULT_IFACE" ]; then
        echo -e "${YELLOW}Warning: Could not detect default interface, using eth0${NC}"
        DEFAULT_IFACE="eth0"
    else
        echo -e "${GREEN}Detected default interface: $DEFAULT_IFACE${NC}"
    fi

    # Allow forwarding
    sed -i 's/DEFAULT_FORWARD_POLICY="DROP"/DEFAULT_FORWARD_POLICY="ACCEPT"/' /etc/default/ufw

    # Add masquerading rules
    if ! grep -q "# START TAILSCALE" /etc/ufw/before.rules; then
        cat >> /etc/ufw/before.rules << EOF

# START TAILSCALE
*nat
:POSTROUTING ACCEPT [0:0]
-A POSTROUTING -o $DEFAULT_IFACE -j MASQUERADE
COMMIT
# END TAILSCALE
EOF
    fi

    ufw reload
    echo -e "${GREEN}✓ Firewall configured${NC}"
fi

echo
echo -e "${YELLOW}Starting Tailscale...${NC}"

# Check if already connected
if systemctl is-active --quiet tailscaled && tailscale status &> /dev/null; then
    echo -e "${YELLOW}Tailscale is already running${NC}"
    tailscale status
    echo
    read -p "Do you want to reconfigure? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Exiting without changes"
        exit 0
    fi
    tailscale down
fi

# Ensure tailscaled is running
systemctl enable --now tailscaled

echo
echo -e "${BLUE}Authentication Required${NC}"
echo "You need an auth key from: https://login.tailscale.com/admin/settings/keys"
echo "Make sure the auth key has 'tag:server' and 'tag:exit-node' tags pre-authorized."
echo
read -p "Enter your Tailscale auth key: " AUTH_KEY

if [ -z "$AUTH_KEY" ]; then
    echo -e "${RED}Error: Auth key is required for exit node deployment${NC}"
    exit 1
fi

# Configure Tailscale as exit node
tailscale up \
    --authkey="$AUTH_KEY" \
    --advertise-tags="tag:server,tag:exit-node" \
    --advertise-exit-node \
    --ssh \
    --accept-dns

echo
echo -e "${GREEN}✓ Tailscale exit node configured successfully!${NC}"
echo
echo "Configuration:"
echo "  - Tags: tag:server, tag:exit-node"
echo "  - Exit node: Advertised"
echo "  - SSH: Enabled (Tailscale SSH access)"
echo "  - Accept DNS: Yes (use Tailscale DNS)"
echo "  - IP forwarding: Enabled"
echo
echo "Status:"
tailscale status
echo
echo -e "${BLUE}Next steps:${NC}"
echo "1. Verify your exit node appears in the admin console"
echo "2. The exit node is auto-approved based on ACL (tag:exit-node)"
echo "3. Test connecting through this exit node from an endpoint"
echo "4. Monitor system resources and bandwidth usage"
echo
echo -e "${YELLOW}Note:${NC} As an exit node, this device will route internet traffic"
echo "for other devices in your tailnet. Ensure you have adequate bandwidth"
echo "and comply with your ISP's terms of service."
