# infra-tailscale

Tailscale ACL (Access Control List) configuration for my personal infrastructure.

## Overview

This repository contains the ACL policy that defines network access rules, SSH permissions, and device roles across my Tailscale network.

## Structure

- [`acl/acl.json`](acl/acl.json) - Main Tailscale ACL configuration file (JSONC format with comments)
- [`deploy.sh`](deploy.sh) - Deployment script for applying ACL changes
- [`.env.example`](.env.example) - Template for API credentials (copy to `.env`)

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

### Using the Deploy Script (Recommended)

**First time setup:**

1. Copy the environment template and add your credentials:
   ```bash
   cp .env.example .env
   ```

2. Edit `.env` with your Tailscale API key and tailnet name:
   ```bash
   # Get an API key at: https://login.tailscale.com/admin/settings/keys
   TAILSCALE_API_KEY=tskey-api-...
   TAILSCALE_TAILNET=your-tailnet.ts.net
   ```

**Deploy changes:**

```bash
source .env && ./deploy.sh
```

The script will:
- Validate API credentials
- Backup the current ACL before deploying (saved to `backups/`)
- Deploy the ACL via Tailscale API (JSONC format with comments is supported)
- Provide colored output for success/failure

**Pro tip:** Add an alias to your shell profile for easier deployments:
```bash
alias tsdeploy='cd /path/to/infra-tailscale && source .env && ./deploy.sh'
```

### Rollback

List available backups:

```bash
source .env && ./deploy.sh --list-backups
```

Rollback to a previous version:

```bash
source .env && ./deploy.sh --rollback backups/acl-backup-2024-01-30-143022.json
```

The rollback process will:
- Create a backup of the current ACL (before rollback)
- Deploy the specified backup file
- Confirm success or failure

### Manual Deployment

#### Via Tailscale API

```bash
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
