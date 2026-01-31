#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}Tailscale Ubuntu Server Deployment${NC}"
echo "===================================="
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
echo -e "${BLUE}Server Configuration${NC}"
echo "Please choose server type:"
echo "  1) Regular server (tag:server)"
echo "  2) AI-accessible server (tag:server + tag:ai-accessible)"
read -p "Enter choice [1-2]: " SERVER_TYPE

ADVERTISE_TAGS="tag:server"
if [ "$SERVER_TYPE" = "2" ]; then
    ADVERTISE_TAGS="tag:server,tag:ai-accessible"
    echo -e "${YELLOW}Note: Server will be accessible to AI agents${NC}"
fi

echo
echo -e "${BLUE}Authentication Required${NC}"
echo "You need an auth key from: https://login.tailscale.com/admin/settings/keys"
echo "Make sure the auth key has the following tags pre-authorized: $ADVERTISE_TAGS"
echo
read -p "Enter your Tailscale auth key: " AUTH_KEY

if [ -z "$AUTH_KEY" ]; then
    echo -e "${RED}Error: Auth key is required for server deployment${NC}"
    exit 1
fi

# Configure Tailscale
tailscale up \
    --authkey="$AUTH_KEY" \
    --advertise-tags="$ADVERTISE_TAGS" \
    --ssh \
    --accept-dns

echo
echo -e "${GREEN}✓ Tailscale server configured successfully!${NC}"
echo
echo "Configuration:"
echo "  - Tags: $ADVERTISE_TAGS"
echo "  - SSH: Enabled (Tailscale SSH access)"
echo "  - Accept DNS: Yes (use Tailscale DNS)"
echo
echo "Status:"
tailscale status
echo
echo -e "${BLUE}Next steps:${NC}"
echo "1. Verify your server appears in the admin console with correct tags"
echo "2. Test SSH access from authorized devices"
if [ "$SERVER_TYPE" = "2" ]; then
    echo "3. Verify AI agents can access this server"
fi
