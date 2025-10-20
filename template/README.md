# Arch DevOps Template

This template enables you to use the pre-built `ghcr.io/atrawog/arch-devops:latest` container image as a DevContainer for your project. The container provides a complete DevOps development environment with Wayland desktop, VNC access, and Docker-from-Docker support.

## Quick Start

### 1. Copy Template to Your Project

```bash
# In your project repository
cp -r /path/to/arch-devops/template/* .
cp /path/to/arch-devops/template/.gitignore .
cp /path/to/arch-devops/template/.env.example .
```

Or download directly from GitHub:

```bash
git clone --depth 1 --filter=blob:none --sparse https://github.com/atrawog/arch-devops.git
cd arch-devops
git sparse-checkout set template
cp -r template/* /path/to/your/project/
```

### 2. Configure Environment Variables

```bash
# Create your .env file from the template
cp .env.example .env

# Edit with your credentials
nano .env  # or vim, code, etc.
```

### 3. Start the Container

**Option A: Using DevContainer CLI (Recommended)**

```bash
# Install pixi if not already installed
curl -fsSL https://pixi.sh/install.sh | bash

# Start the container
pixi run dc-up

# Verify Docker access
pixi run dc-verify-docker

# Open a shell
pixi run dc-shell
```

**Option B: Using VS Code**

1. Install "Dev Containers" extension
2. Open your project in VS Code
3. Press F1 → "Dev Containers: Reopen in Container"
4. Wait for container to start
5. Connect to VNC at `localhost:5900`

### 4. Access the Desktop

Connect via VNC to `localhost:5900` (no password required). Compatible with KRDC, TigerVNC, or any VNC client.

## How It Works

### Workspace Mounting

Your **current project directory** is automatically mounted to `/workspace` inside the container according to the [DevContainer specification](https://containers.dev/implementors/spec/#workspace-folder).

```
Your Project (Host)          Container
─────────────────────        ──────────────────
my-project/                  /workspace/
├── .devcontainer/           ├── .devcontainer/
├── scripts/                 ├── scripts/
├── pixi.toml                ├── pixi.toml
├── .env                     ├── .env
└── <your files>             └── <your files>
```

**Important**: There is NO separate "workspace template" - your existing project structure becomes `/workspace` in the container.

### Docker-from-Docker Architecture

This container uses **Docker-from-Docker** (not Docker-in-Docker):

- Host's Docker socket is mounted at `/var/run/docker.sock`
- Container uses host's Docker daemon
- No nested Docker daemon overhead
- Automatic GID synchronization via ENTRYPOINT
- `jovian` user has Docker access without sudo

## Available Commands

All commands are defined in `pixi.toml` and can be run with `pixi run <command>`:

### Core DevContainer Operations

| Command | Description |
|---------|-------------|
| `dc-up` | Start the DevContainer |
| `dc-shell` | Open bash shell in container |
| `dc-exec` | Execute bash in container |
| `dc-config` | Show DevContainer configuration |

### Lifecycle Management

| Command | Description |
|---------|-------------|
| `dc-stop` | Stop the DevContainer |
| `dc-down` | Stop and remove the DevContainer |
| `dc-clean` | Clean up DevContainer (alias for dc-down) |

### Verification & Testing

| Command | Description |
|---------|-------------|
| `dc-verify-docker` | Verify Docker socket access works |
| `dc-dev` | Start container and verify Docker access |

### Utilities

| Command | Description |
|---------|-------------|
| `vnc` | Display VNC connection info |
| `status` | Show DevContainer status |

### Aliases

| Alias | Equivalent | Description |
|-------|------------|-------------|
| `dc` | `dc-up` | Quick start |
| `devcontainer` | `dc-up` | Quick start |

## Pre-installed Tools

The container includes a comprehensive DevOps toolkit:

### Cloud & Infrastructure
- **AWS CLI** - Amazon Web Services management
- **Scaleway CLI** - Scaleway cloud management
- **OpenTofu** - Infrastructure as Code (Terraform fork)
- **kubectl** - Kubernetes cluster management
- **Helm** - Kubernetes package manager

### Container & Docker
- **Docker** - Container runtime (Docker-from-Docker)
- **docker-compose** - Multi-container orchestration
- **docker-buildx** - Extended build capabilities
- **DevContainer CLI** - `@devcontainers/cli`

### Development Tools
- **Claude CLI** - `@anthropic-ai/claude-code`
- **Node.js** - JavaScript runtime
- **npm** - Node package manager
- **pixi** - Python package & task manager
- **just** - Command runner (justfile executor)
- **git** - Version control
- **GitHub CLI** - `gh` command
- **neovim** - Modern Vim editor

### Desktop Environment
- **Sway** - Wayland tiling window manager
- **waybar** - Status bar
- **wofi** - Application launcher
- **foot** - Wayland terminal
- **Google Chrome** - Web browser
- **wayvnc** - VNC server for Wayland

## Environment Variables

The container supports environment variables via `.env` file:

### Required Variables

```bash
GITHUB_TOKEN=ghp_your_token_here  # For private GHCR images
```

### AWS Credentials

```bash
AWS_ACCESS_KEY_ID=your_access_key
AWS_SECRET_ACCESS_KEY=your_secret_key
AWS_DEFAULT_REGION=us-east-1
```

### Display Configuration

```bash
DISPLAY_WIDTH=1920
DISPLAY_HEIGHT=1080
```

See `.env.example` for complete reference.

## Troubleshooting

### Docker Permission Denied

If `docker ps` fails with "permission denied":

**Solution 1: Refresh Your Shell** (Most Common)

```bash
# Simply restart your shell session
exec bash

# Or use the helper script
/usr/local/bin/docker-refresh-groups.sh
```

**Solution 2: Verify Container Started Correctly**

```bash
# Check container logs for GID sync
docker logs <container-name> | grep "Docker socket"
```

**Why this happens**: Your shell session started before the Docker GID sync completed. The entrypoint script automatically syncs the Docker group GID at startup, but existing shells need to refresh to pick up the new group membership.

### Container Won't Start

```bash
# Check DevContainer status
pixi run status

# View logs
docker logs $(docker ps -a --filter label=devcontainer.local_folder --format '{{.Names}}' | head -1)

# Clean and restart
pixi run dc-clean
pixi run dc-up
```

### VNC Connection Refused

```bash
# Verify port forwarding
docker ps -a --filter label=devcontainer.local_folder --format 'table {{.Names}}\t{{.Ports}}'

# Check if VNC is running inside container
pixi run dc-exec
pgrep -l wayvnc
ss -tln | grep 5900
```

### Environment Variables Not Loading

```bash
# Verify .env exists
ls -la .env

# Test loading manually
source scripts/load-env.sh

# Check VS Code loaded variables (in container)
printenv | grep GITHUB_TOKEN
```

## Customization

### Change Project Name

Edit `pixi.toml`:

```toml
[project]
name = "my-awesome-project"  # Change this
version = "1.0.0"
description = "My DevOps project"
```

### Add Custom Tasks

Add to `pixi.toml` `[tasks]` section:

```toml
[tasks]
my-task = "echo 'Hello from my task'"
my-deploy = { cmd = "kubectl apply -f k8s/" }
```

### Customize VS Code Extensions

Edit `.devcontainer/devcontainer.json`:

```json
{
  "customizations": {
    "vscode": {
      "extensions": [
        "ms-azuretools.vscode-docker",
        "your-extension-id-here"
      ]
    }
  }
}
```

### Mount Additional Volumes

Edit `.devcontainer/devcontainer.json`:

```json
{
  "mounts": [
    {
      "source": "/var/run/docker.sock",
      "target": "/var/run/docker.sock",
      "type": "bind"
    },
    {
      "source": "${localEnv:HOME}/.aws",
      "target": "/home/jovian/.aws",
      "type": "bind"
    }
  ]
}
```

## Building from Source

To build the container image yourself instead of using the pre-built image:

```bash
# Clone the source repository
git clone https://github.com/atrawog/arch-devops.git
cd arch-devops

# Build and run
pixi run build
pixi run run

# Or use DevContainer
pixi run dc-up
```

See the [main arch-devops repository](https://github.com/atrawog/arch-devops) for full build documentation.

## Architecture Details

### Container User: jovian

- **User**: `jovian` (UID 1000, customizable)
- **Groups**: `wheel` (sudo), `docker` (Docker access)
- **Home**: `/home/jovian`
- **Shell**: bash with custom configuration

### Automatic GID Synchronization

The container automatically syncs the Docker group GID at startup:

1. **ENTRYPOINT** runs as root before services start
2. Detects host Docker socket GID
3. Updates container's `docker` group to match
4. Adds `jovian` to docker group
5. Starts s6-overlay services as `jovian`

**Key Benefit**: Works on any host without manual configuration or rebuild.

### Service Management (s6-overlay)

Services managed by s6-overlay:

1. **workspace-fix** - Ensures workspace permissions
2. **sway** - Wayland compositor (depends on workspace-fix)
3. **wayvnc** - VNC server on port 5900 (depends on sway)

## Support & Resources

- **Source Repository**: [github.com/atrawog/arch-devops](https://github.com/atrawog/arch-devops)
- **Container Registry**: [ghcr.io/atrawog/arch-devops](https://github.com/atrawog/arch-devops/pkgs/container/arch-devops)
- **DevContainer Spec**: [containers.dev](https://containers.dev)
- **Pixi Documentation**: [pixi.sh](https://pixi.sh)

## License

This template follows the same license as the arch-devops project. See the source repository for details.
