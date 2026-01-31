#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}Tailscale Ubuntu AI Agent Deployment${NC}"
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
echo -e "${BLUE}AI Agent Configuration${NC}"
echo "This will configure the server as an AI agent with the following characteristics:"
echo "  - Tagged as: tag:server, tag:ai-agent"
echo "  - Can access: Only servers tagged with tag:ai-accessible"
echo "  - SSH user: sheldon (as configured in ACL)"
echo "  - Purpose: AI assistant connections and automation"
echo

read -p "Continue with AI agent deployment? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled"
    exit 0
fi

echo
echo -e "${BLUE}Authentication Required${NC}"
echo "You need an auth key from: https://login.tailscale.com/admin/settings/keys"
echo "Make sure the auth key has 'tag:server' and 'tag:ai-agent' tags pre-authorized."
echo
read -p "Enter your Tailscale auth key: " AUTH_KEY

if [ -z "$AUTH_KEY" ]; then
    echo -e "${RED}Error: Auth key is required for AI agent deployment${NC}"
    exit 1
fi

# Configure Tailscale as AI agent
tailscale up \
    --authkey="$AUTH_KEY" \
    --advertise-tags="tag:server,tag:ai-agent" \
    --ssh \
    --accept-routes \
    --accept-dns

echo
echo -e "${GREEN}✓ Tailscale AI agent configured successfully!${NC}"
echo
echo "Configuration:"
echo "  - Tags: tag:server, tag:ai-agent"
echo "  - SSH: Enabled (Tailscale SSH access as user 'sheldon')"
echo "  - Accept routes: Yes (can access advertised subnets)"
echo "  - Accept DNS: Yes (use Tailscale DNS)"
echo
echo "Status:"
tailscale status
echo
echo -e "${BLUE}Access Restrictions:${NC}"
echo "Per ACL configuration, this AI agent can ONLY access:"
echo "  - Servers tagged with 'tag:ai-accessible'"
echo "  - SSH access as user 'sheldon' on ai-accessible servers"
echo
echo -e "${BLUE}Next steps:${NC}"
echo "1. Verify the device appears in admin console with tags: tag:server, tag:ai-agent"
echo "2. Ensure target servers are tagged with 'tag:ai-accessible'"
echo "3. Test connectivity to ai-accessible servers only"
echo "4. Test SSH access as user 'sheldon' to ai-accessible servers"
echo
echo -e "${YELLOW}Security Note:${NC}"
echo "This device is intentionally restricted to prevent access to"
echo "sensitive infrastructure. Only servers explicitly tagged as"
echo "'tag:ai-accessible' will be reachable from this agent."
