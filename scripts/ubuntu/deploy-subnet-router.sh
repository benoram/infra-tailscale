#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}Tailscale Ubuntu Subnet Router Deployment${NC}"
echo "==========================================="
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
echo -e "${YELLOW}Configuring system for subnet routing...${NC}"

# Enable IP forwarding (check if already configured to avoid duplicates)
if ! grep -q "net.ipv4.ip_forward = 1" /etc/sysctl.d/99-tailscale.conf 2>/dev/null; then
    echo 'net.ipv4.ip_forward = 1' | tee -a /etc/sysctl.d/99-tailscale.conf
fi
if ! grep -q "net.ipv6.conf.all.forwarding = 1" /etc/sysctl.d/99-tailscale.conf 2>/dev/null; then
    echo 'net.ipv6.conf.all.forwarding = 1' | tee -a /etc/sysctl.d/99-tailscale.conf
fi
sysctl -p /etc/sysctl.d/99-tailscale.conf

echo -e "${GREEN}✓ IP forwarding enabled${NC}"

echo
echo -e "${BLUE}Discovering local subnets...${NC}"

# Function to discover local subnets
discover_subnets() {
    # Get all non-Tailscale, non-loopback routes
    ip route | grep -v "tailscale0" | grep -v "lo" | grep "proto kernel" | awk '{print $1}' | sort -u
}

# Discover subnets
DISCOVERED_SUBNETS=$(discover_subnets)

if [ -z "$DISCOVERED_SUBNETS" ]; then
    echo -e "${RED}Error: Could not auto-discover any subnets${NC}"
    echo "Please check your network configuration"
    exit 1
fi

echo -e "${GREEN}Discovered subnets:${NC}"
echo "$DISCOVERED_SUBNETS" | while read subnet; do
    echo "  - $subnet"
done
echo

# Convert to comma-separated list
SUBNET_LIST=$(echo "$DISCOVERED_SUBNETS" | tr '\n' ',' | sed 's/,$//')

echo -e "${YELLOW}Selected subnets to advertise:${NC} $SUBNET_LIST"
echo

read -p "Do you want to advertise these subnets? (Y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Nn]$ ]]; then
    echo "Please enter subnets manually (comma-separated, e.g., 192.168.1.0/24,10.0.0.0/16):"
    read -r SUBNET_LIST
fi

if [ -z "$SUBNET_LIST" ]; then
    echo -e "${RED}Error: No subnets specified${NC}"
    exit 1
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
echo "Make sure the auth key has 'tag:server' and 'tag:subnet-router' tags pre-authorized."
echo
read -p "Enter your Tailscale auth key: " AUTH_KEY

if [ -z "$AUTH_KEY" ]; then
    echo -e "${RED}Error: Auth key is required for subnet router deployment${NC}"
    exit 1
fi

# Configure Tailscale as subnet router
tailscale up \
    --authkey="$AUTH_KEY" \
    --advertise-tags="tag:server,tag:subnet-router" \
    --advertise-routes="$SUBNET_LIST" \
    --ssh \
    --accept-dns

echo
echo -e "${GREEN}✓ Tailscale subnet router configured successfully!${NC}"
echo
echo "Configuration:"
echo "  - Tags: tag:server, tag:subnet-router"
echo "  - Advertised routes: $SUBNET_LIST"
echo "  - SSH: Enabled (Tailscale SSH access)"
echo "  - Accept DNS: Yes (use Tailscale DNS)"
echo "  - IP forwarding: Enabled"
echo
echo "Status:"
tailscale status
echo
echo -e "${BLUE}Next steps:${NC}"
echo "1. Verify your subnet router appears in the admin console"
echo "2. Approve the advertised routes in the admin console"
echo "   (Routes must be approved by tailnet owner)"
echo "3. Test connectivity to devices on the advertised subnets"
echo "4. On client devices, ensure they accept routes (--accept-routes)"
echo
echo -e "${YELLOW}Note:${NC} Subnet routes require manual approval in the admin console"
echo "unless your ACL includes autoApprovers for these specific routes."
