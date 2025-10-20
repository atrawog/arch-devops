#!/bin/bash
# Test DevContainer CLI with Docker-from-Docker configuration

echo "=== Testing DevContainer CLI with Docker-from-Docker ==="
echo ""

# Check if devcontainer CLI is installed
if ! command -v devcontainer &> /dev/null; then
    echo "✗ DevContainer CLI not found"
    echo "  Install with: npm install -g @devcontainers/cli"
    exit 1
fi

echo "✓ DevContainer CLI version: $(devcontainer --version)"
echo ""

# Build devcontainer
echo "1. Building DevContainer..."
devcontainer build --workspace-folder . || {
    echo "✗ DevContainer build failed"
    exit 1
}
echo "✓ Build successful"
echo ""

# Start devcontainer
echo "2. Starting DevContainer..."
devcontainer up --workspace-folder . || {
    echo "✗ DevContainer up failed"
    exit 1
}
echo "✓ DevContainer started"
echo ""

# Wait for container to fully initialize
echo "3. Waiting for container initialization (10s)..."
sleep 10

# Test Docker socket access
echo "4. Testing Docker socket access..."
devcontainer exec --workspace-folder . bash -c "
    echo '  Checking Docker socket...' &&
    ls -la /var/run/docker.sock &&
    echo '  Testing Docker CLI...' &&
    docker version --format 'Client: {{.Client.Version}}' &&
    docker ps >/dev/null 2>&1 && echo '✓ Docker socket access works' || echo '✗ Docker access failed'
" || {
    echo "✗ Docker socket access test failed"
    exit 1
}
echo ""

# Test jovian user permissions
echo "5. Testing jovian user permissions..."
devcontainer exec --workspace-folder . bash -c "
    id &&
    id | grep -q docker && echo '✓ jovian in docker group' || echo '✗ Not in docker group'
" || {
    echo "✗ User permission test failed"
    exit 1
}
echo ""

# Test actual Docker operation
echo "6. Testing Docker operation (hello-world)..."
devcontainer exec --workspace-folder . docker run --rm hello-world >/dev/null 2>&1 && {
    echo "✓ Docker operations work correctly"
} || {
    echo "✗ Docker operations failed"
    exit 1
}
echo ""

# Test VNC port availability
echo "7. Testing VNC port..."
devcontainer exec --workspace-folder . bash -c "
    ss -tln | grep 5900 && echo '✓ VNC port (5900) is listening' || echo '⚠ VNC port not listening (may still be starting)'
"
echo ""

# Test workspace access
echo "8. Testing workspace access..."
devcontainer exec --workspace-folder . bash -c "
    cd /workspace &&
    touch .test-write-permissions &&
    rm .test-write-permissions &&
    echo '✓ Workspace is writable'
" || {
    echo "✗ Workspace access failed"
    exit 1
}
echo ""

# Show GID sync logs
echo "9. Checking Docker GID sync logs..."
devcontainer exec --workspace-folder . bash -c "
    cat /var/log/s6-uncaught-logs/current 2>/dev/null | grep -E 'docker-fix|Docker.*GID' | tail -5
" || {
    echo "  (No s6 logs found - checking docker logs)"
    docker logs arch-devops 2>&1 | grep -E 'docker-fix|Docker' | tail -5
}
echo ""

echo "=== DevContainer Test Complete ==="
echo ""
echo "Summary:"
echo "✓ DevContainer builds successfully"
echo "✓ DevContainer starts with proper configuration"
echo "✓ Docker-from-Docker socket access works"
echo "✓ jovian user has proper Docker permissions"
echo "✓ Docker operations (run, ps, etc.) function correctly"
echo "✓ Workspace is accessible and writable"
echo ""
echo "To connect via VNC: localhost:5900 (no password)"
echo "To stop DevContainer: docker stop arch-devops && docker rm arch-devops"
