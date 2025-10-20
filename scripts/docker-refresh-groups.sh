#!/bin/bash
# Helper script to refresh shell group membership for Docker access
# Run this if you get "permission denied" when trying to use Docker

echo "=== Docker Group Membership Refresh ==="
echo ""
echo "Current user: $(whoami)"
echo "Current groups: $(id -nG)"
echo ""

# Check if user is in docker group
if id -nG | grep -qw docker; then
    echo "✓ You are in the 'docker' group"

    # Check Docker socket access
    if [ -e /var/run/docker.sock ]; then
        echo ""
        echo "Docker socket information:"
        ls -la /var/run/docker.sock
        echo ""

        # Try to access Docker
        if docker ps >/dev/null 2>&1; then
            echo "✓ Docker access is working!"
            echo ""
            echo "You can now use Docker commands:"
            echo "  docker ps"
            echo "  docker images"
            echo "  docker run ..."
        else
            echo "⚠ Docker group membership detected, but access still failing"
            echo ""
            echo "Starting new shell session with refreshed group membership..."
            echo "Note: This will replace your current shell"
            exec newgrp docker
        fi
    else
        echo "✗ Docker socket not mounted at /var/run/docker.sock"
        echo "Make sure the container was started with -v /var/run/docker.sock:/var/run/docker.sock"
    fi
else
    echo "✗ You are NOT in the 'docker' group"
    echo ""
    echo "Running Docker GID sync to fix this..."
    if [ -e /var/run/docker.sock ]; then
        sudo /usr/local/bin/sync-docker-gid.sh
        echo ""
        echo "GID sync complete. Starting new shell with refreshed groups..."
        exec newgrp docker
    else
        echo "✗ Docker socket not found - cannot sync GID"
        echo "Make sure the container was started with Docker socket mounted"
    fi
fi
