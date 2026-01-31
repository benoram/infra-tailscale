# infra-tailscale

Tailscale ACL (Access Control List) configuration for my personal infrastructure.

## Overview

This repository contains the ACL policy that defines network access rules, SSH permissions, and device roles across my Tailscale network.

## Structure

- [`acl/acl.json`](acl/acl.json) - Main Tailscale ACL configuration file (JSONC format with comments)
- [`deploy.sh`](deploy.sh) - Deployment script for applying ACL changes
- [`scripts/`](scripts/) - Device deployment scripts for different platforms
  - [`macos/deploy-endpoint.sh`](scripts/macos/deploy-endpoint.sh) - macOS endpoint setup
  - [`windows/deploy-endpoint.ps1`](scripts/windows/deploy-endpoint.ps1) - Windows endpoint setup
  - [`ubuntu/deploy-endpoint.sh`](scripts/ubuntu/deploy-endpoint.sh) - Ubuntu endpoint setup
  - [`ubuntu/deploy-server.sh`](scripts/ubuntu/deploy-server.sh) - Ubuntu server setup
  - [`ubuntu/deploy-ai-agent.sh`](scripts/ubuntu/deploy-ai-agent.sh) - Ubuntu AI agent setup
  - [`ubuntu/deploy-exit-node.sh`](scripts/ubuntu/deploy-exit-node.sh) - Ubuntu exit node setup
  - [`ubuntu/deploy-subnet-router.sh`](scripts/ubuntu/deploy-subnet-router.sh) - Ubuntu subnet router setup
  - [`ubuntu/deploy-subnet-router-and-exit-node.sh`](scripts/ubuntu/deploy-subnet-router-and-exit-node.sh) - Ubuntu subnet router + exit node

> **Note:** The ACL file uses JSONC (JSON with Comments) format, which is supported by Tailscale. Standard JSON validators like `jq` will not parse it correctly due to the `//` style comments.

## Tags

The following tags organize devices and define access patterns:

- `tag:server` - General server infrastructure
- `tag:ai-accessible` - Servers that AI agents can access
- `tag:ai-agent` - AI agent devices/connections
- `tag:endpoint` - Personal devices (laptops, mobile)
- `tag:subnet-router` - Devices routing subnet traffic
- `tag:exit-node` - Devices serving as exit nodes

## Access Rules

### Network ACLs

- **benoram@github** - Full access to all devices and ports
- **tag:endpoint** - Can reach other endpoints and all servers
- **tag:ai-agent** - Restricted to `tag:ai-accessible` servers only

### SSH Access

- **benoram@github** - Can SSH as user `b` to all servers
- **tag:ai-agent** - Can SSH as user `sheldon` to `tag:ai-accessible` servers only

### Special Permissions

- **Exit Nodes**: Auto-approved for devices with `tag:exit-node`
- **Route Approval**: benoram@github can auto-approve all routes
- **Funnel**: Only available to benoram@github
- **Exit Node Usage**: Available to benoram@github and `tag:endpoint` devices (AI agents excluded)

## Deployment

### Prerequisites

1. **1Password CLI** - Install if not already present:
   ```bash
   brew install 1password-cli
   ```

2. **1Password Authentication** - Sign in to 1Password CLI:
   ```bash
   eval $(op signin)
   ```

3. **Credentials Setup** - Store credentials in 1Password:
   - Vault: `Homelab`
   - Item: `Tailscale API Key`
   - Fields:
     - `TAILSCALE_API_KEY` - Your Tailscale API key ([get one here](https://login.tailscale.com/admin/settings/keys))
     - `TAILSCALE_TAILNET` - Your tailnet name (e.g., `your-tailnet.ts.net`)

### Using the Deploy Script

Simply run:

```bash
./deploy.sh
```

The script will:
- Load credentials from 1Password automatically
- Backup the current ACL before deploying (saved to `backups/`)
- Deploy the ACL via Tailscale API (JSONC format with comments is supported)
- Provide colored output for success/failure

**Pro tip:** Add an alias to your shell profile for easier deployments:
```bash
alias tsdeploy='cd /path/to/infra-tailscale && ./deploy.sh'
```

### Rollback

List available backups:

```bash
./deploy.sh --list-backups
```

Rollback to a previous version:

```bash
./deploy.sh --rollback backups/acl-backup-2024-01-30-143022.json
```

The rollback process will:
- Load credentials from 1Password
- Create a backup of the current ACL (before rollback)
- Deploy the specified backup file
- Confirm success or failure

### Manual Deployment

#### Via Tailscale API

```bash
# Load credentials from 1Password
TAILSCALE_API_KEY=$(op read "op://Homelab/Tailscale API Key/TAILSCALE_API_KEY")
TAILSCALE_TAILNET=$(op read "op://Homelab/Tailscale API Key/TAILSCALE_TAILNET")

# Fetch current ETag
ETAG=$(curl -sI \
  -H "Authorization: Bearer ${TAILSCALE_API_KEY}" \
  "https://api.tailscale.com/api/v2/tailnet/${TAILSCALE_TAILNET}/acl" \
  | grep -i "^etag:" | cut -d' ' -f2 | tr -d '\r')

# Deploy with ETag
curl -X POST \
  -H "Authorization: Bearer ${TAILSCALE_API_KEY}" \
  -H "Content-Type: application/json" \
  -H "If-Match: ${ETAG}" \
  --data-binary "@acl/acl.json" \
  "https://api.tailscale.com/api/v2/tailnet/${TAILSCALE_TAILNET}/acl"
```

#### Via Admin Console

1. Go to [Tailscale Admin Console](https://login.tailscale.com/admin/acls)
2. Copy the contents of [`acl/acl.json`](acl/acl.json)
3. Paste into the ACL editor
4. Save and deploy

## Security Model

The ACL follows a principle of least privilege:

1. Default deny - everything not explicitly allowed is blocked
2. Personal devices have broad access for convenience
3. AI agents are isolated to designated servers only
4. Separate SSH users for different access contexts
