#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

ACL_FILE="acl/acl.json"
BACKUP_DIR="backups"
API_BASE="https://api.tailscale.com/api/v2"

# 1Password configuration
OP_VAULT="Homelab"
OP_ITEM="Tailscale API Key"

# Function to show usage
show_usage() {
    echo "Usage: $0 [OPTIONS]"
    echo
    echo "Options:"
    echo "  --rollback [FILE]    Rollback to a previous ACL backup"
    echo "  --list-backups       List all available backups"
    echo "  --help               Show this help message"
    echo
    echo "Without options, deploys the current ACL from $ACL_FILE"
    echo
    echo "Requirements:"
    echo "  - 1Password CLI (op) must be installed and authenticated"
    echo "  - Credentials stored in 1Password vault '$OP_VAULT', item '$OP_ITEM'"
    echo "  - Fields: TAILSCALE_API_KEY, TAILSCALE_TAILNET"
}

# Function to load credentials from 1Password
load_credentials() {
    # Check if op CLI is installed
    if ! command -v op &> /dev/null; then
        echo -e "${RED}Error: 1Password CLI (op) not found${NC}"
        echo
        echo "Install 1Password CLI: https://developer.1password.com/docs/cli/get-started/"
        echo "  macOS: brew install 1password-cli"
        exit 1
    fi

    echo -e "${BLUE}Loading credentials from 1Password...${NC}"

    # Load API key
    TAILSCALE_API_KEY=$(op read "op://${OP_VAULT}/${OP_ITEM}/TAILSCALE_API_KEY" 2>&1)
    if [ $? -ne 0 ]; then
        echo -e "${RED}Error: Failed to read TAILSCALE_API_KEY from 1Password${NC}"
        echo "Vault: $OP_VAULT"
        echo "Item: $OP_ITEM"
        echo "Field: TAILSCALE_API_KEY"
        echo
        echo "Make sure you're signed in to 1Password CLI:"
        echo "  eval \$(op signin)"
        exit 1
    fi

    # Load tailnet name
    TAILSCALE_TAILNET=$(op read "op://${OP_VAULT}/${OP_ITEM}/TAILSCALE_TAILNET" 2>&1)
    if [ $? -ne 0 ]; then
        echo -e "${RED}Error: Failed to read TAILSCALE_TAILNET from 1Password${NC}"
        echo "Vault: $OP_VAULT"
        echo "Item: $OP_ITEM"
        echo "Field: TAILSCALE_TAILNET"
        exit 1
    fi

    echo -e "${GREEN}✓ Credentials loaded successfully${NC}"
    echo
}

# Function to list backups
list_backups() {
    echo -e "${BLUE}Available ACL backups:${NC}"
    echo
    if [ -d "$BACKUP_DIR" ] && [ "$(ls -A $BACKUP_DIR 2>/dev/null)" ]; then
        ls -lht "$BACKUP_DIR" | tail -n +2 | awk '{print $9, "(" $6, $7, $8 ")"}'
    else
        echo "No backups found in $BACKUP_DIR/"
    fi
}

# Function to rollback to a previous ACL
rollback_acl() {
    local backup_file="$1"

    if [ -z "$backup_file" ]; then
        list_backups
        echo
        echo -e "${YELLOW}Please specify a backup file to restore:${NC}"
        echo "Example: $0 --rollback backups/acl-backup-2024-01-30-143022.json"
        exit 1
    fi

    if [ ! -f "$backup_file" ]; then
        echo -e "${RED}Error: Backup file not found: $backup_file${NC}"
        exit 1
    fi

    echo -e "${YELLOW}Rolling back to: $backup_file${NC}"
    echo

    load_credentials

    # Backup current ACL before rollback
    backup_current_acl "pre-rollback"

    # Deploy the backup
    deploy_acl_file "$backup_file"

    if [ $? -eq 0 ]; then
        echo
        echo -e "${GREEN}✓ Rollback successful!${NC}"
    else
        echo
        echo -e "${RED}✗ Rollback failed${NC}"
        exit 1
    fi
}

# Function to backup current ACL
backup_current_acl() {
    local suffix="$1"
    local timestamp=$(date +%Y-%m-%d-%H%M%S)
    local backup_name="acl-backup-${timestamp}"

    if [ -n "$suffix" ]; then
        backup_name="${backup_name}-${suffix}"
    fi

    local backup_file="${BACKUP_DIR}/${backup_name}.json"

    # Create backup directory if it doesn't exist
    mkdir -p "$BACKUP_DIR"

    echo -e "${BLUE}Backing up current ACL...${NC}"

    # Fetch current ACL via API
    local response=$(curl -s -f \
        -H "Authorization: Bearer ${TAILSCALE_API_KEY}" \
        "${API_BASE}/tailnet/${TAILSCALE_TAILNET}/acl")

    if [ $? -eq 0 ]; then
        echo "$response" > "$backup_file"
        echo -e "${GREEN}✓ Backup saved to: $backup_file${NC}"
        echo
    else
        echo -e "${YELLOW}Warning: Could not backup current ACL${NC}"
        echo "Continuing with deployment..."
        echo
    fi
}

# Function to deploy an ACL file
deploy_acl_file() {
    local file_to_deploy="$1"

    echo -e "${YELLOW}Deploying ACL to Tailscale...${NC}"

    # Fetch current ETag for optimistic concurrency control
    local etag=$(curl -s -I \
        -H "Authorization: Bearer ${TAILSCALE_API_KEY}" \
        "${API_BASE}/tailnet/${TAILSCALE_TAILNET}/acl" \
        | grep -i "^etag:" | cut -d' ' -f2 | tr -d '\r')

    local response
    if [ -n "$etag" ]; then
        # Use ETag if available for safer updates
        response=$(curl -s -w "\n%{http_code}" \
            -X POST \
            -H "Authorization: Bearer ${TAILSCALE_API_KEY}" \
            -H "Content-Type: application/json" \
            -H "If-Match: ${etag}" \
            --data-binary "@${file_to_deploy}" \
            "${API_BASE}/tailnet/${TAILSCALE_TAILNET}/acl")
    else
        # Fallback to no If-Match header
        response=$(curl -s -w "\n%{http_code}" \
            -X POST \
            -H "Authorization: Bearer ${TAILSCALE_API_KEY}" \
            -H "Content-Type: application/json" \
            --data-binary "@${file_to_deploy}" \
            "${API_BASE}/tailnet/${TAILSCALE_TAILNET}/acl")
    fi

    local http_code=$(echo "$response" | tail -n1)
    local body=$(echo "$response" | sed '$d')

    if [ "$http_code" = "200" ]; then
        return 0
    else
        echo -e "${RED}HTTP Status: $http_code${NC}"
        if [ -n "$body" ]; then
            echo -e "${RED}Error: $body${NC}"
        fi
        return 1
    fi
}

# Parse command line arguments
case "${1:-}" in
    --help)
        show_usage
        exit 0
        ;;
    --list-backups)
        list_backups
        exit 0
        ;;
    --rollback)
        rollback_acl "$2"
        exit 0
        ;;
    -*)
        echo -e "${RED}Error: Unknown option: $1${NC}"
        echo
        show_usage
        exit 1
        ;;
esac

# Main deployment flow
echo -e "${YELLOW}Tailscale ACL Deployment${NC}"
echo "========================="
echo

# Check if acl.json exists
if [ ! -f "$ACL_FILE" ]; then
    echo -e "${RED}Error: $ACL_FILE not found${NC}"
    exit 1
fi

# Load credentials from 1Password
load_credentials

# Note: Tailscale ACLs support JSONC (JSON with Comments)
# Standard JSON validators like jq will fail on comments
# We rely on Tailscale's own validation during deployment
if command -v jq &> /dev/null; then
    # Try to validate, but don't fail if comments are present
    if jq empty "$ACL_FILE" 2>/dev/null; then
        echo -e "${GREEN}✓ JSON syntax validated${NC}"
    else
        echo -e "${YELLOW}Note: File contains comments (JSONC format - this is normal for Tailscale ACLs)${NC}"
    fi
    echo
fi

echo "ACL file: $ACL_FILE"
echo "Tailnet: $TAILSCALE_TAILNET"
echo

# Backup current ACL before deploying
backup_current_acl

# Deploy the ACL
deploy_acl_file "$ACL_FILE"

if [ $? -eq 0 ]; then
    echo
    echo -e "${GREEN}✓ ACL deployed successfully!${NC}"
    echo
    echo -e "${BLUE}Tip: Use '$0 --list-backups' to see all backups${NC}"
    echo -e "${BLUE}Tip: Use '$0 --rollback <file>' to restore a previous version${NC}"
else
    echo
    echo -e "${RED}✗ ACL deployment failed${NC}"
    echo "Check the error message above for details"
    exit 1
fi
