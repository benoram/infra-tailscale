#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}Tailscale Ubuntu Ansible Agent Deployment${NC}"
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
echo -e "${BLUE}Ansible Agent Configuration${NC}"
echo "This will configure the server as an Ansible agent with the following characteristics:"
echo "  - Tagged as: tag:server, tag:ansible-agent"
echo "  - Can access: All servers in the network"
echo "  - SSH user: ansible (as configured in ACL)"
echo "  - Purpose: Ansible automation and configuration management"
echo

read -p "Continue with Ansible agent deployment? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled"
    exit 0
fi

echo
echo -e "${BLUE}Authentication Required${NC}"
echo "You need an auth key from: https://login.tailscale.com/admin/settings/keys"
echo "Make sure the auth key has 'tag:server' and 'tag:ansible-agent' tags pre-authorized."
echo
read -p "Enter your Tailscale auth key: " AUTH_KEY

if [ -z "$AUTH_KEY" ]; then
    echo -e "${RED}Error: Auth key is required for Ansible agent deployment${NC}"
    exit 1
fi

# Configure Tailscale as Ansible agent
tailscale up \
    --authkey="$AUTH_KEY" \
    --advertise-tags="tag:server,tag:ansible-agent" \
    --ssh \
    --accept-routes \
    --accept-dns

echo
echo -e "${GREEN}✓ Tailscale Ansible agent configured successfully!${NC}"
echo
echo "Configuration:"
echo "  - Tags: tag:server, tag:ansible-agent"
echo "  - SSH: Enabled (Tailscale SSH access as user 'ansible')"
echo "  - Accept routes: Yes (can access advertised subnets)"
echo "  - Accept DNS: Yes (use Tailscale DNS)"
echo
echo "Status:"
tailscale status
echo
echo -e "${BLUE}Access Permissions:${NC}"
echo "Per ACL configuration, this Ansible agent can:"
echo "  - Access all servers in the network (tag:server)"
echo "  - SSH access as user 'ansible' on all servers"
echo
echo -e "${BLUE}Next steps:${NC}"
echo "1. Verify the device appears in admin console with tags: tag:server, tag:ansible-agent"
echo "2. Create 'ansible' user on target servers if not already present"
echo "3. Test connectivity to target servers"
echo "4. Test SSH access as user 'ansible' to servers"
echo "5. Configure Ansible inventory with Tailscale hostnames"
echo
echo -e "${YELLOW}Usage Note:${NC}"
echo "This Ansible control node can manage all servers in your Tailscale"
echo "network. Ensure proper security practices for Ansible playbooks and"
echo "vault credentials stored on this machine."
echo
