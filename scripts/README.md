# Tailscale Deployment Scripts

Automated deployment scripts for setting up Tailscale on various platforms and device roles.

## Directory Structure

```
scripts/
├── macos/
│   └── deploy-endpoint.sh                      # Deploy Tailscale on macOS endpoint
├── windows/
│   └── deploy-endpoint.ps1                     # Deploy Tailscale on Windows endpoint
└── ubuntu/
    ├── deploy-endpoint.sh                      # Deploy Tailscale on Ubuntu endpoint
    ├── deploy-server.sh                        # Deploy Tailscale on Ubuntu server
    ├── deploy-ai-agent.sh                      # Deploy Tailscale as AI agent
    ├── deploy-exit-node.sh                     # Deploy Tailscale as exit node
    ├── deploy-subnet-router.sh                 # Deploy Tailscale as subnet router
    └── deploy-subnet-router-and-exit-node.sh   # Deploy as subnet router + exit node
```

## Prerequisites

Before running any deployment script, you need:

1. **Auth Key**: Generate at https://login.tailscale.com/admin/settings/keys
   - Set appropriate tag pre-authorization based on device role
   - Optionally set expiration and reusability

2. **Admin Access**: Most scripts require sudo/administrator privileges

## macOS Endpoint

**Use case:** Personal Mac laptop or desktop

```bash
cd scripts/macos
./deploy-endpoint.sh
```

**Features:**
- Installs via Homebrew
- Configures as endpoint with tag:endpoint
- Enables SSH, accepts routes and DNS
- Can access other endpoints and servers

## Windows Endpoint

**Use case:** Personal Windows laptop or desktop

**PowerShell (Run as Administrator):**
```powershell
cd scripts\windows
.\deploy-endpoint.ps1
```

**Features:**
- Installs via winget
- Configures as endpoint with tag:endpoint
- Enables SSH, accepts routes and DNS
- Can access other endpoints and servers

## Ubuntu Endpoint

**Use case:** Ubuntu desktop or workstation

```bash
cd scripts/ubuntu
sudo ./deploy-endpoint.sh
```

**Features:**
- Installs via official Tailscale script
- Configures as endpoint with tag:endpoint
- Enables SSH, accepts routes and DNS
- Can access other endpoints and servers

## Ubuntu Server

**Use case:** General purpose servers (web, database, etc.)

```bash
cd scripts/ubuntu
sudo ./deploy-server.sh
```

**Configuration options:**
1. **Regular server** - `tag:server`
2. **AI-accessible server** - `tag:server,tag:ai-accessible`

**Features:**
- Installs via official Tailscale script
- Advertises appropriate server tags
- Enables SSH for Tailscale access
- Optionally accessible to AI agents

## Ubuntu AI Agent

**Use case:** AI assistant servers with restricted access

```bash
cd scripts/ubuntu
sudo ./deploy-ai-agent.sh
```

**Features:**
- Installs via official Tailscale script
- Advertises as AI agent with tag:server, tag:ai-agent
- Enables SSH access as user 'sheldon' (configured in ACL)
- Accepts routes and DNS
- Restricted access to only tag:ai-accessible servers

**Access Restrictions:**
Per ACL configuration, AI agents can ONLY access:
- Servers tagged with tag:ai-accessible
- SSH access as user 'sheldon' on ai-accessible servers

**Use cases:**
- AI assistant automation servers
- Secure AI agent with limited network access
- Isolated AI processing nodes

**Important:** This deployment is intentionally restricted to prevent AI agents from accessing sensitive infrastructure. Only servers explicitly tagged as tag:ai-accessible will be reachable.

## Ubuntu Exit Node

**Use case:** Route internet traffic for other devices

```bash
cd scripts/ubuntu
sudo ./deploy-exit-node.sh
```

**Features:**
- Enables IP forwarding (IPv4 and IPv6)
- Configures firewall (UFW) for NAT
- Advertises as exit node with tag:server, tag:exit-node
- Auto-approved via ACL policy
- Enables SSH for management

**Important:** Ensure your server has adequate bandwidth and complies with ISP terms of service.

## Ubuntu Subnet Router

**Use case:** Provide access to local network subnets

```bash
cd scripts/ubuntu
sudo ./deploy-subnet-router.sh
```

**Features:**
- Auto-discovers local subnets via `ip route`
- Enables IP forwarding (IPv4 and IPv6)
- Advertises subnet routes with tag:server, tag:subnet-router
- Interactive subnet confirmation/editing
- Enables SSH for management

**Auto-discovery:** The script automatically detects your local network subnets (e.g., `192.168.1.0/24`) by analyzing the routing table.

**Note:** Subnet routes require manual approval in the Tailscale admin console unless configured in ACL `autoApprovers`.

## Ubuntu Subnet Router + Exit Node

**Use case:** Provide both local network access AND internet routing

```bash
cd scripts/ubuntu
sudo ./deploy-subnet-router-and-exit-node.sh
```

**Features:**
- Auto-discovers local subnets
- Enables IP forwarding (IPv4 and IPv6)
- Configures firewall (UFW) for NAT
- Advertises subnet routes with tag:server, tag:subnet-router
- Advertises as exit node with tag:exit-node
- Exit node auto-approved via ACL
- Subnet routes require manual approval

**Use cases:**
- Home gateway that provides both local network access and VPN exit
- Remote office router for accessing local resources and internet
- Multi-purpose network gateway

**Important:** This configuration requires significant bandwidth and should only be used on networks where you have permission to route traffic.

## Auth Key Setup

### For Endpoints (tag:endpoint)

When creating an auth key:
- ✅ Ephemeral: No (for permanent devices)
- ✅ Reusable: Optional (if deploying multiple devices)
- ✅ Pre-authorized: Yes
- ✅ Tags: `tag:endpoint`

### For Servers (tag:server)

When creating an auth key:
- ✅ Ephemeral: No
- ✅ Reusable: Optional
- ✅ Pre-authorized: Yes
- ✅ Tags: `tag:server` (or `tag:server,tag:ai-accessible`)

### For AI Agents (tag:ai-agent)

When creating an auth key:
- ✅ Ephemeral: No
- ✅ Reusable: No
- ✅ Pre-authorized: Yes
- ✅ Tags: `tag:server,tag:ai-agent`

### For Exit Nodes (tag:exit-node)

When creating an auth key:
- ✅ Ephemeral: No
- ✅ Reusable: No
- ✅ Pre-authorized: Yes
- ✅ Tags: `tag:server,tag:exit-node`

### For Subnet Routers (tag:subnet-router)

When creating an auth key:
- ✅ Ephemeral: No
- ✅ Reusable: No
- ✅ Pre-authorized: Yes
- ✅ Tags: `tag:server,tag:subnet-router`

### For Subnet Router + Exit Node

When creating an auth key:
- ✅ Ephemeral: No
- ✅ Reusable: No
- ✅ Pre-authorized: Yes
- ✅ Tags: `tag:server,tag:subnet-router,tag:exit-node`

## Script Features

All scripts include:

- ✅ **Idempotency** - Safe to run multiple times
- ✅ **Install detection** - Skips installation if already present
- ✅ **Status checking** - Shows current connection status
- ✅ **Reconfiguration** - Option to reconfigure existing installation
- ✅ **Colored output** - Clear visual feedback
- ✅ **Error handling** - Fails fast with helpful error messages

## Troubleshooting

### macOS

If Homebrew is not installed:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### Windows

If winget is not available:
- Download Tailscale manually from https://tailscale.com/download/windows
- Or use the Microsoft Store

### Ubuntu

If the install script fails:
```bash
# Check system architecture
uname -m

# Check Ubuntu version
lsb_release -a

# Try manual installation
# Visit https://tailscale.com/download/linux
```

### Connection Issues

Check Tailscale status:
```bash
tailscale status
tailscale ping <device-name>
```

View logs:
```bash
# macOS/Linux
sudo tailscale debug logs

# Windows
tailscale debug logs
```

## Security Notes

- **Auth keys contain sensitive credentials** - Never commit them to git
- Use **short-lived auth keys** for temporary deployments
- Use **reusable keys** only when necessary
- **Rotate keys** regularly for security
- For servers, prefer **tag-based auth keys** over user-based ones
