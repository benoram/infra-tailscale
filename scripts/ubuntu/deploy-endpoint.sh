#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}Tailscale Ubuntu Endpoint Deployment${NC}"
echo "======================================"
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
echo "Make sure the auth key has the 'tag:endpoint' tag pre-authorized."
echo
read -p "Enter your Tailscale auth key (or press Enter to use web auth): " AUTH_KEY

if [ -z "$AUTH_KEY" ]; then
    # Use web authentication
    tailscale up \
        --accept-routes \
        --accept-dns \
        --ssh
else
    # Use auth key
    tailscale up \
        --authkey="$AUTH_KEY" \
        --accept-routes \
        --accept-dns \
        --ssh
fi

echo
echo -e "${GREEN}✓ Tailscale configured successfully!${NC}"
echo
echo "Configuration:"
echo "  - Accept routes: Yes (can access other networks)"
echo "  - Accept DNS: Yes (use Tailscale DNS)"
echo "  - SSH: Enabled (Tailscale SSH access)"
echo "  - Tags: Should be tagged as 'tag:endpoint' via auth key or admin console"
echo
echo "Status:"
tailscale status
echo
echo -e "${BLUE}Next steps:${NC}"
echo "1. Verify your device appears in the admin console"
echo "2. Apply 'tag:endpoint' tag if not already applied"
echo "3. Test connectivity to other devices"
