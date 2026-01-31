# Claude Context

This repository manages Tailscale ACL (Access Control List) configuration for a personal infrastructure network.

## What is Tailscale?

Tailscale is a VPN service that creates a secure mesh network between devices. The ACL defines who can access what within that network.

## Repository Purpose

The main file is [`acl/acl.json`](acl/acl.json) (JSONC format with `//` comments), which defines:

- **Access control rules** between different types of devices
- **SSH permissions** with specific user accounts
- **Device tags** that group machines by role
- **Special capabilities** like exit nodes and Funnel

## Key Concepts

### Tags

Devices are organized with tags like `tag:server`, `tag:endpoint`, `tag:ai-agent`, etc. Tags determine what a device can access.

### Access Levels

1. **benoram@github** (owner) - Unrestricted access to everything
2. **tag:endpoint** - Personal devices with broad access
3. **tag:ai-agent** - AI assistants with restricted access to designated servers only

### Security Design

The configuration isolates AI agents to only access servers explicitly tagged as `tag:ai-accessible`. This prevents AI assistants from accessing sensitive infrastructure while allowing them to work on designated development/test servers.

## Deployment & Rollback

The [`deploy.sh`](deploy.sh) script handles ACL deployment with automatic backups via the Tailscale API:

- **Authentication**: Automatically loads credentials from 1Password CLI (`op`)
  - Vault: `Homelab`
  - Item: `Tailscale API Key`
  - Fields: `TAILSCALE_API_KEY`, `TAILSCALE_TAILNET`
- **Deploy**: Automatically backs up the current ACL before deploying changes
- **Rollback**: Can restore any previous backup if a deployment causes issues
- **JSONC Support**: Handles JSON with comments natively (Tailscale validates the syntax)

Backups are stored in `backups/` (not tracked in git) with timestamps.

Prerequisites: 1Password CLI must be installed and authenticated (`eval $(op signin)`)

## Device Deployment Scripts

The [`scripts/`](scripts/) directory contains automated deployment scripts for setting up Tailscale on different platforms:

- **macOS endpoints**: `scripts/macos/deploy-endpoint.sh`
- **Windows endpoints**: `scripts/windows/deploy-endpoint.ps1`
- **Ubuntu endpoints**: `scripts/ubuntu/deploy-endpoint.sh`
- **Ubuntu servers**: `scripts/ubuntu/deploy-server.sh`
- **Ubuntu AI agents**: `scripts/ubuntu/deploy-ai-agent.sh` (restricted access servers)
- **Ubuntu exit nodes**: `scripts/ubuntu/deploy-exit-node.sh`
- **Ubuntu subnet routers**: `scripts/ubuntu/deploy-subnet-router.sh` (auto-discovers subnets)
- **Ubuntu subnet router + exit node**: `scripts/ubuntu/deploy-subnet-router-and-exit-node.sh`

Each script handles installation, configuration, and tag assignment for the specific role. Subnet router scripts include automatic subnet discovery via `ip route`.

## Common Tasks

When helping with this repository, you might:

- Add new ACL rules for new device types
- Modify SSH access permissions
- Update tag assignments
- Add new auto-approval rules
- Adjust AI agent access restrictions
- Test deployments and rollback if needed
- Update or create new deployment scripts for additional platforms
