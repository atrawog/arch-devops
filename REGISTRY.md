# GitHub Container Registry Guide

This document describes how to use and publish the arch-devops container image via GitHub Container Registry (GHCR).

## Published Images

The arch-devops container is available at:

- **Latest**: `ghcr.io/atrawog/arch-devops:latest`
- **Version**: `ghcr.io/atrawog/arch-devops:v1.0.0`

**Image Details**:
- **Size**: ~3.79GB
- **Base**: Arch Linux (latest)
- **Architecture**: linux/amd64
- **Published**: GitHub Container Registry

## Using the Pre-built Image

### Option 1: Template Directory (Recommended)

The easiest way to use arch-devops in your own project is via the template:

```bash
# Copy template to your project
cp -r template/* /path/to/your/project/

# Configure environment
cd /path/to/your/project
cp .env.example .env
nano .env  # Add GITHUB_TOKEN and other credentials

# Start using
pixi run dc-up
```

See [template/README.md](template/README.md) for complete guide.

### Option 2: Direct Docker Pull

Pull and run the image directly:

```bash
# Pull the image
docker pull ghcr.io/atrawog/arch-devops:latest

# Run with Docker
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
    ghcr.io/atrawog/arch-devops:latest

# Connect via VNC to localhost:5900
```

### Option 3: DevContainer CLI

Use with DevContainer CLI (from this repository):

```bash
# Authenticate (for private images)
export GITHUB_TOKEN=ghp_your_token
pixi run ghcr-login

# Start DevContainer
pixi run dc-up

# Open shell
pixi run dc-shell
```

### Option 4: VS Code

1. Copy `.devcontainer/devcontainer.json` to your project
2. Ensure `"image": "ghcr.io/atrawog/arch-devops:latest"` is set
3. Open project in VS Code
4. F1 → "Dev Containers: Reopen in Container"

## Authentication

### For Public Images

No authentication needed:

```bash
docker pull ghcr.io/atrawog/arch-devops:latest
```

### For Private Images

Authenticate with GitHub Personal Access Token:

```bash
# Create token at: https://github.com/settings/tokens
# Required scope: read:packages

# Authenticate
echo $GITHUB_TOKEN | docker login ghcr.io -u your-github-username --password-stdin

# Or use pixi task
export GITHUB_TOKEN=ghp_your_token
pixi run ghcr-login
```

## Publishing Images

### Prerequisites

1. **GitHub Personal Access Token** with `write:packages` scope
   - Create at: https://github.com/settings/tokens/new
   - Select scope: `write:packages`

2. **Add token to .env**:
   ```bash
   cp .env.example .env
   nano .env
   # Add: GITHUB_TOKEN=ghp_your_token_here
   ```

### Publishing Workflow

The complete workflow is automated via pixi tasks:

```bash
# 1. Authenticate to GHCR
pixi run ghcr-login

# 2. Build the image (if not already built)
pixi run build

# 3. Tag the image
pixi run ghcr-tag

# 4. Push to GHCR
pixi run ghcr-push

# Or run all steps at once
pixi run ghcr-publish
```

**Manual steps** (if not using pixi):

```bash
# 1. Authenticate
echo $GITHUB_TOKEN | docker login ghcr.io -u atrawog --password-stdin

# 2. Build
docker build -t arch-devops:latest .

# 3. Tag
docker tag arch-devops:latest ghcr.io/atrawog/arch-devops:latest
docker tag arch-devops:latest ghcr.io/atrawog/arch-devops:v1.0.0

# 4. Push
docker push ghcr.io/atrawog/arch-devops:latest
docker push ghcr.io/atrawog/arch-devops:v1.0.0
```

### Verification

After publishing, verify the image:

```bash
# Pull the published image
pixi run ghcr-pull

# Run it
docker run --rm ghcr.io/atrawog/arch-devops:latest --version

# Or test full workflow
pixi run dc-up
pixi run dc-verify-docker
pixi run dc-clean
```

## Version Management

### Current Versions

| Tag | Digest | Published |
|-----|--------|-----------|
| `latest` | `sha256:190caaf6050826c33c3d6a6876fa58b8c39f59dc748e422e04c95137b668f11b` | 2025-10-20 |
| `v1.0.0` | `sha256:190caaf6050826c33c3d6a6876fa58b8c39f59dc748e422e04c95137b668f11b` | 2025-10-20 |

### Tagging Strategy

- `latest` - Always points to the most recent build
- `v1.0.0` - Semantic versioning for releases
- `sha256:...` - Immutable digest for exact version pinning

### Creating New Versions

When releasing a new version:

1. Update version in `pixi.toml`:
   ```toml
   [project]
   version = "1.1.0"
   ```

2. Update the tag in `pixi.toml`:
   ```toml
   ghcr-tag = { cmd = """
   docker tag arch-devops:latest ghcr.io/atrawog/arch-devops:latest && \
   docker tag arch-devops:latest ghcr.io/atrawog/arch-devops:v1.1.0
   """ }
   ```

3. Build and publish:
   ```bash
   pixi run ghcr-publish
   ```

4. Update this REGISTRY.md with new version info

## Template Directory

The `template/` directory provides a self-contained configuration for using the pre-built image:

**What it includes**:
- `.devcontainer/devcontainer.json` - DevContainer config (no build section)
- `pixi.toml` - Minimal task configuration (dc-* commands only)
- `scripts/` - Required helper scripts (real copies, not symlinks)
- `.env.example` - Environment variable template
- `.gitignore` - Standard ignore patterns
- `README.md` - Complete usage guide

**Why use the template**:
- ✅ **No build required** - Uses pre-built GHCR image
- ✅ **Fully portable** - Copy to any repository
- ✅ **Self-contained** - No dependencies on parent repo
- ✅ **Quick setup** - Working in minutes, not hours
- ✅ **Your workspace** - Project directory becomes `/workspace`

**Usage**:

```bash
# Copy to your project
cp -r template/* /path/to/your/project/

# Configure
cd /path/to/your/project
cp .env.example .env
nano .env  # Add credentials

# Use
pixi run dc-up
```

See [template/README.md](template/README.md) for complete documentation.

## Troubleshooting

### Authentication Failed

**Error**: "denied: denied" when pulling/pushing

**Solution**:
```bash
# Verify token is set
echo $GITHUB_TOKEN

# Re-authenticate
export GITHUB_TOKEN=ghp_your_token_here
pixi run ghcr-login

# Test authentication
docker pull ghcr.io/atrawog/arch-devops:latest
```

### Image Not Found

**Error**: "manifest unknown" or "not found"

**Solutions**:
1. Verify you have access to the repository
2. Authenticate if image is private
3. Check image name and tag are correct
4. Ensure the image has been published

### Pull Rate Limits

GitHub Container Registry has rate limits:

- **Authenticated**: 10,000 requests per hour
- **Unauthenticated**: 100 requests per hour

**Solution**: Always authenticate for better rate limits.

### Large Image Size

The image is ~3.79GB due to:
- Full Arch Linux base
- Complete desktop environment (Sway, Wayland, VNC)
- All DevOps tools (AWS, kubectl, Docker, etc.)
- Development tools (Node.js, Chrome, etc.)

**Tips**:
- Use the pre-built image instead of building locally
- Cache is shared across pulls with same digest
- First pull is slow, subsequent pulls are fast

## Best Practices

### For Users

1. **Use the template** for new projects
2. **Authenticate** before pulling (better rate limits)
3. **Pin to digest** for reproducible builds:
   ```json
   "image": "ghcr.io/atrawog/arch-devops@sha256:190caaf6050826c33c3d6a6876fa58b8c39f59dc748e422e04c95137b668f11b"
   ```
4. **Keep .env in .gitignore** to protect secrets

### For Publishers

1. **Test locally** before publishing:
   ```bash
   pixi run build
   pixi run test-all
   ```

2. **Tag semantically**: Use semantic versioning (v1.0.0, v1.1.0, etc.)

3. **Update documentation**: Keep REGISTRY.md version table current

4. **Verify push**: Test pulling and running after push

5. **Document changes**: Update README and CLAUDE.md with changes

## Support

For issues with:
- **Image pulls**: Check authentication and network
- **Template usage**: See [template/README.md](template/README.md)
- **Publishing**: Verify GitHub token has write:packages scope
- **General help**: File issue on GitHub repository

## Resources

- **GHCR Documentation**: https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
- **DevContainer Spec**: https://containers.dev
- **Pixi Documentation**: https://pixi.sh
- **Project Repository**: https://github.com/atrawog/arch-devops
