#!/bin/bash
# Entrypoint script for Arch DevOps container
# This runs as root before s6-overlay starts, allowing us to fix permissions

echo "=== Container Initialization ==="

# Run Docker GID sync if socket is mounted
if [ -e /var/run/docker.sock ]; then
    echo "Docker socket detected, syncing GID permissions..."
    /usr/local/bin/sync-docker-gid.sh
    echo "Docker GID sync complete"
else
    echo "No Docker socket mounted, skipping Docker setup"
fi

echo "Starting s6-overlay..."
# Execute the main command (usually /init for s6-overlay)
exec "$@"