#!/bin/bash
# DevContainer down script - stops and removes DevContainer instances for this project

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="${1:-down}"  # Default to 'down' (stop+remove), or 'stop' (stop only)

if [ "$MODE" = "stop" ]; then
    echo "Stopping DevContainer instances for: $PROJECT_DIR"
    docker ps -a --filter "label=devcontainer.local_folder=$PROJECT_DIR" --format "{{.ID}}" | \
        xargs -r docker stop 2>/dev/null || true
    echo "DevContainer instances stopped"
else
    echo "Stopping and removing DevContainer instances for: $PROJECT_DIR"
    # Stop containers
    docker ps -a --filter "label=devcontainer.local_folder=$PROJECT_DIR" --format "{{.ID}}" | \
        xargs -r docker stop 2>/dev/null || true
    # Remove containers
    docker ps -a --filter "label=devcontainer.local_folder=$PROJECT_DIR" --format "{{.ID}}" | \
        xargs -r docker rm 2>/dev/null || true
    echo "DevContainer instances stopped and removed"
fi
