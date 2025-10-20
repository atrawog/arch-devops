# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

This is a DevOps development container based on Arch Linux with a full Wayland desktop environment accessible via VNC. It provides a complete development environment with infrastructure tools, Docker-in-Docker support, and the Claude CLI pre-installed.

**Key Purpose**: Provides a containerized Wayland desktop with KRDC-compatible VNC for DevOps workflows, including infrastructure automation, Kubernetes management, and AI development with Claude Code.

## Project Management with Pixi

This project uses **[Pixi](https://pixi.sh)** for task management and workflow automation. Pixi provides a consistent, reproducible way to build, run, and test the container across all platforms.

### Quick Start

```bash
# Install pixi (if not already installed)
curl -fsSL https://pixi.sh/install.sh | bash

# Build and run the container
pixi run dev

# Open a shell in the running container
pixi run shell

# Run all tests
pixi run test-all

# View all available tasks
pixi task list
```

### Common Pixi Commands

| Command | Description |
|---------|-------------|
| `pixi run build` | Build the Docker image |
| `pixi run run` | Start the container |
| `pixi run dev` | Build and run in one command |
| `pixi run shell` | Open bash shell in container |
| `pixi run logs` | View container logs |
| `pixi run stop` | Stop the container |
| `pixi run clean` | Remove the container |
| `pixi run reset` | Clean, rebuild, and run |
| `pixi run status` | Show container and image status |
| `pixi run health` | Check if services are running |
| `pixi run vnc` | Display VNC connection info |

### Test Commands

| Command | Description |
|---------|-------------|
| `pixi run test-all` | Run complete test suite |
| `pixi run test-tools` | Verify development tools |
| `pixi run test-docker` | Test Docker integration |
| `pixi run test-devcontainer` | Test DevContainer config |
| `pixi run test-launcher` | Test application launcher |
| `pixi run verify-tools` | Verify all tools installed |

### Development Workflow

```bash
# Start development
pixi run dev              # Build and start container
pixi run vnc              # Get VNC connection info
# Connect via VNC to localhost:5900

# Make changes to code/config
# ...

# Rebuild and restart
pixi run reset            # Clean slate restart

# Run tests
pixi run test-all         # Full test suite

# Debug
pixi run shell            # Interactive debugging
pixi run logs-follow      # Watch logs in real-time

# Clean up
pixi run clean            # Remove container
```

### Alternative: Manual Docker Commands

If you prefer not to use pixi, you can run Docker commands directly (see sections below).

## DevContainer Support (Docker-from-Docker)

This project includes full **DevContainer** support using the [@devcontainers/cli](https://github.com/devcontainers/cli), enabling standardized development container workflows for both command-line and VS Code usage.

### Architecture: Docker-from-Docker (NOT Docker-in-Docker)

**Critical Pattern**: This container uses **Docker-from-Docker** (DfD), NOT Docker-in-Docker (DinD):

```
Host Machine
  └── Docker Daemon (dockerd)
      └── arch-devops Container
          ├── Docker CLI tools ✓
          ├── /var/run/docker.sock → Host socket ✓
          └── jovian user in docker group ✓
```

**Key Benefits of Docker-from-Docker**:
- No nested Docker daemon overhead
- Shares host's Docker image cache
- More efficient resource usage
- Direct access to host Docker
- Automatic GID synchronization

### Using DevContainer CLI (via Pixi)

```bash
# Quick start
pixi run dc-up              # Build and start DevContainer
pixi run dc-verify-docker   # Verify Docker access works
pixi run dc-shell           # Open shell in DevContainer

# Development workflow
pixi run dc-dev             # Up + verification in one command
pixi run dc-test-all        # Run all tests inside DevContainer

# Configuration and debugging
pixi run dc-config          # Show parsed DevContainer config
pixi run dc-rebuild         # Rebuild from scratch

# Cleanup
pixi run dc-stop            # Stop DevContainer
pixi run dc-clean           # Stop and remove DevContainer
```

### Using VS Code Dev Containers

1. **Install Extension**: Install "Dev Containers" extension in VS Code
2. **Open in Container**:
   - F1 → "Dev Containers: Reopen in Container"
   - Or click the "><" icon in bottom-left corner
3. **Wait for Build**: First time builds the container (uses BuildKit cache)
4. **Start Coding**: VS Code automatically:
   - Connects to the container
   - Installs recommended extensions
   - Configures terminal and settings
   - Forwards VNC port (5900)

**VNC Access in VS Code**:
- Port 5900 is automatically forwarded
- Connect via VNC client to `localhost:5900`
- Use KRDC, TigerVNC, or any VNC viewer

### Docker-from-Docker Verification

After starting the DevContainer, verify Docker access works:

```bash
# Inside the DevContainer
docker ps                   # Should list host containers
docker images               # Should show host images
docker run hello-world      # Should work
id                          # Should show docker group membership
ls -la /var/run/docker.sock # Should be accessible
```

Or use the automated verification:
```bash
pixi run dc-verify-docker
```

### Troubleshooting Docker Access

If `docker ps` fails inside the DevContainer:

1. **Check GID Sync**:
   ```bash
   ls -la /var/run/docker.sock
   id  # Check if you're in docker group
   ```

2. **Refresh Group Membership**:
   ```bash
   newgrp docker
   # Or start a new shell
   su - jovian
   ```

3. **View Sync Logs**:
   ```bash
   docker logs arch-devops | grep docker-fix
   ```

4. **Manual Sync** (if needed):
   ```bash
   sudo /usr/local/bin/sync-docker-gid.sh
   ```

### DevContainer Configuration

The DevContainer configuration (`.devcontainer/devcontainer.json`) includes:
- Socket mounting: `/var/run/docker.sock` from host
- Automatic GID sync via `postStartCommand`
- UID remapping via `updateRemoteUserUID`
- Privileged mode for nested operations
- VNC port forwarding (5900)
- Pre-configured VS Code extensions

**Important**: We do NOT use docker-in-docker or docker-outside-of-docker features, as our Dockerfile already includes Docker tools and custom GID sync logic.

### Workflow Comparison

| Method | Socket Mount | GID Sync | Use Case | Command Example |
|--------|-------------|----------|----------|-----------------|
| **Raw Docker** | Manual | Via entrypoint | Direct control | `docker run --privileged -v /var/run/docker.sock:...` |
| **Pixi + Docker** | Via pixi.toml | Via entrypoint | Task automation | `pixi run dev` |
| **DevContainer CLI** | Via devcontainer.json | Via postStartCommand | Standards-based | `pixi run dc-up` |
| **VS Code** | Via devcontainer.json | Automatic | IDE integration | F1 → Reopen in Container |

All methods use the same Docker-from-Docker architecture and GID synchronization mechanism.

## Container Architecture

### Multi-Layer Service Management

The container uses **s6-overlay** for process supervision with a dependency chain:

1. **workspace-fix** → Ensures workspace permissions are correct
2. **docker-fix** → Syncs Docker GID with host socket (depends on workspace-fix)
3. **sway** → Starts Wayland compositor (depends on workspace-fix, docker-fix)
4. **wayvnc** → Starts VNC server on port 5900 (depends on sway)

Services are defined in `config/s6/` with explicit dependencies managed through `dependencies.d/` directories.

### Docker-in-Docker GID Synchronization

**Critical Pattern**: When the host Docker socket is mounted (`/var/run/docker.sock`), the container automatically syncs GID to match:

- `sync-docker-gid.sh` reads the socket's GID via `stat -c '%g'`
- Updates the container's `docker` group or creates `docker-host` group if GID conflicts exist
- Adds the `jovian` user to the appropriate group
- Runs at both entrypoint and as an s6 service for reliability

This pattern enables Docker commands from within the container to work seamlessly with the host Docker daemon.

### Wayland + VNC Architecture

- **Backend**: Headless Wayland via `WLR_BACKENDS=headless`
- **Compositor**: Sway (i3-compatible tiling window manager)
- **VNC Server**: wayvnc with seat0 configuration for proper input handling
- **Display**: 1920x1080 virtual display on HEADLESS-1 output
- **Socket**: Wayland socket at `/tmp/runtime-jovian/wayland-1`

The VNC server waits for Sway to initialize before starting and includes `--render-cursor` for cursor visibility.

## Building and Running

### Build the Image

```bash
docker build -t arch-devops:latest .
```

The Dockerfile uses BuildKit cache mounts for faster rebuilds:
- `--mount=type=cache,target=/var/cache/pacman/pkg` for system packages
- `--mount=type=cache,target=/home/jovian/.cache/yay` for AUR packages

### Run the Container

```bash
docker run -d \
    --name arch-devops \
    --hostname=arch-devops \
    --privileged \
    --cap-add=SYS_PTRACE \
    --security-opt seccomp=unconfined \
    --shm-size=2g \
    -v $(pwd):/workspace:cached \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -p 5900:5900 \
    arch-devops:latest
```

### Access the Desktop

Connect via VNC to `localhost:5900` (no authentication required). Compatible with KRDC, TigerVNC, or any VNC client.

## Key Technologies & Tools

### Pre-installed DevOps Tools

- **Cloud Providers**: AWS CLI, Scaleway CLI
- **Infrastructure as Code**: OpenTofu (Terraform)
- **Kubernetes**: kubectl, Helm
- **Container Runtime**: Docker, docker-compose, docker-buildx
- **DevContainer**: DevContainer CLI (`@devcontainers/cli`)
- **Package Management**: pixi (Python), npm (Node.js)
- **Task Runner**: just (justfile executor)
- **Version Control**: git, GitHub CLI (gh)
- **Development**: Node.js, npm, neovim, rsync, openssh
- **AI Development**: Claude CLI (`@anthropic-ai/claude-code`)

### AWS CLI Usage

The AWS CLI v2 is pre-installed for managing AWS resources from within the container:

```bash
# Configure AWS credentials (first time setup)
aws configure

# Check current identity
aws sts get-caller-identity  # or use alias: awswhoami

# List S3 buckets
aws s3 ls

# Describe EC2 instances
aws ec2 describe-instances

# Get available regions
aws ec2 describe-regions --output table
```

**Credentials Management**: Mount your `~/.aws` directory or use environment variables:

```bash
# Via Docker run:
docker run -v ~/.aws:/home/jovian/.aws:ro ...

# Via DevContainer - add to .devcontainer/devcontainer.json:
{
  "mounts": [
    {
      "source": "${localEnv:HOME}/.aws",
      "target": "/home/jovian/.aws",
      "type": "bind"
    }
  ]
}

# Or use environment variables:
docker run -e AWS_ACCESS_KEY_ID=xxx -e AWS_SECRET_ACCESS_KEY=yyy ...
```

**Helpful Alias**: `awswhoami` - Quick identity check using `aws sts get-caller-identity`

### Desktop Environment

- **Window Manager**: Sway with Tokyo Night color scheme
- **Terminal**: foot (Wayland-native)
- **Application Launcher**: wofi (Mod+d, right-click, or Mod+button3)
- **Status Bar**: waybar
- **Browser**: Google Chrome (--no-sandbox mode for container compatibility)

### User Configuration

- **User**: `jovian` (UID/GID 1000, configurable via build args)
- **Groups**: wheel (sudo), docker (Docker socket access)
- **Shell**: bash with custom configuration at `/home/jovian/.bashrc`
- **Workspace**: `/workspace` mounted from host

## Important Development Patterns

### Sway Keybindings

```
Mod4+Return        - Open terminal (foot)
Mod4+d             - Application launcher (wofi)
Mod4+c             - Google Chrome
Mod4+Shift+q       - Kill focused window
Mod4+Shift+r       - Reload Sway configuration
Mod4+Shift+e       - Exit Sway
Mod4+h/j/k/l       - Focus windows (vim-style)
Mod4+Shift+h/j/k/l - Move windows
Mod4+1/2/3/4       - Switch workspaces
Mod4+f             - Fullscreen toggle
Right-click        - Application launcher (multiple binding methods for reliability)
```

### Claude CLI Aliases

The `jovian` user has pre-configured aliases in `.bashrc`:

```bash
cl      # claude
clc     # claude --continue
cld     # claude --dangerously-skip-permissions
cldc    # claude --dangerously-skip-permissions --continue
```

Claude CLI is installed globally via npm to `~/.npm-global/bin` (already in PATH).

### Application Launcher Configuration

The launcher script (`launcher.sh`) filters desktop entries to show only custom applications by setting:
```bash
export XDG_DATA_DIRS=/home/jovian/.local/share
```

This prevents system applications from cluttering the launcher. Custom `.desktop` files are in `config/applications/`.

### Docker Usage Inside Container

Once the container is running with the Docker socket mounted:

```bash
# Connect to the container
docker exec -it arch-devops bash

# Docker commands work directly (no sudo needed for jovian user)
docker ps
docker build -t myimage .
docker-compose up
```

The GID sync ensures `jovian` can access the Docker socket without permission issues.

## Testing Scripts

The `scripts/` directory contains comprehensive test scripts:

- `test-devcontainer.sh` - DevContainer configuration compliance testing
- `test-docker-permissions.sh` - Verify Docker socket access for jovian user
- `test-docker-final.sh` - Complete Docker-in-Docker functionality test
- `verify-all-tools.sh` - Verify all DevOps tools are correctly installed
- `test-launcher.sh` - Test application launcher (wofi) functionality
- `test-mouse-events.sh` - Verify mouse input handling in Sway/VNC

Run tests against the built image:
```bash
./scripts/verify-all-tools.sh arch-devops:latest
```

## Environment Variables

Key environment variables set in the Dockerfile:

```bash
S6_CMD_WAIT_FOR_SERVICES_MAXTIME=30000  # s6 startup timeout
S6_VERBOSITY=2                           # s6 logging level
DISPLAY_WIDTH=1920                       # VNC display width
DISPLAY_HEIGHT=1080                      # VNC display height
PROJECT_NAME=arch-devops                 # Project identifier
USER=jovian                              # Default user
```

Sway services set additional Wayland-specific variables:
```bash
XDG_RUNTIME_DIR=/tmp/runtime-jovian
WLR_BACKENDS=headless
WLR_LIBINPUT_NO_DEVICES=1
WLR_SEAT=seat0
WAYLAND_DISPLAY=wayland-1
```

## File Structure

```
arch-devops/
├── Dockerfile                    # Multi-stage container build
├── config/                       # Container configuration files
│   ├── s6/                      # s6-overlay service definitions
│   │   ├── workspace-fix/       # Workspace permission service
│   │   ├── docker-fix/          # Docker GID sync service
│   │   ├── sway/                # Wayland compositor service
│   │   └── wayvnc/              # VNC server service
│   ├── sway/config              # Sway window manager config
│   ├── wayvnc/config            # VNC server config
│   ├── wofi/                    # Application launcher styling
│   ├── waybar/                  # Status bar configuration
│   ├── bashrc/bashrc            # jovian user bash configuration
│   └── applications/            # Custom .desktop entries
└── scripts/                      # Container utilities and tests
    ├── docker-entrypoint.sh     # Container entrypoint
    ├── sync-docker-gid.sh       # Docker GID synchronization
    ├── launcher.sh              # Application launcher wrapper
    └── test-*.sh                # Test suite scripts
```

## Notes

- **No Authentication**: VNC server has authentication disabled for development convenience
- **Privileged Mode**: Container requires `--privileged` for nested Docker and full device access
- **Shared Memory**: `--shm-size=2g` required for Chrome to function properly
- **AUR Support**: yay is installed and configured for building AUR packages
- **Cursor Visibility**: wayvnc runs with `--render-cursor` to ensure cursor appears in VNC sessions
- **Input Handling**: Multiple mouse binding methods in Sway config ensure right-click launcher works reliably in VNC
