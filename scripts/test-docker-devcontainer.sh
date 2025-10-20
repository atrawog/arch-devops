#!/bin/bash
# Comprehensive Docker-from-Docker test for DevContainer
# Tests all aspects of Docker socket access, GID sync, and auto-refresh

set -e

FAILED_TESTS=0
PASSED_TESTS=0

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

pass() {
    echo -e "${GREEN}✓${NC} $1"
    ((PASSED_TESTS++))
}

fail() {
    echo -e "${RED}✗${NC} $1"
    ((FAILED_TESTS++))
}

info() {
    echo -e "${YELLOW}ℹ${NC} $1"
}

section() {
    echo ""
    echo "========================================"
    echo "$1"
    echo "========================================"
}

section "Docker-from-Docker DevContainer Test Suite"
echo "Testing Docker access, GID sync, and auto-refresh functionality"
echo ""

# Phase 1: Pre-Flight Checks
section "Phase 1: Pre-Flight Checks"

if [ -e /var/run/docker.sock ]; then
    pass "Host Docker socket exists"
    HOST_GID=$(stat -c '%g' /var/run/docker.sock 2>/dev/null)
    info "Host Docker socket GID: $HOST_GID"
else
    fail "Host Docker socket missing"
    exit 1
fi

if docker ps >/dev/null 2>&1; then
    pass "Host Docker is accessible"
else
    fail "Host Docker not accessible"
    exit 1
fi

if docker images arch-devops:latest >/dev/null 2>&1; then
    pass "arch-devops:latest image exists"
else
    fail "arch-devops:latest image not found - run 'pixi run build' first"
    exit 1
fi

if docker run --rm arch-devops:latest cat /home/jovian/.bashrc | grep -q "DOCKER_GROUP_REFRESHED"; then
    pass "Bashrc contains auto-refresh logic"
else
    fail "Bashrc missing auto-refresh logic"
fi

# Phase 2: DevContainer CLI Tests
section "Phase 2: DevContainer CLI Tests"

info "Building DevContainer..."
if devcontainer build --workspace-folder . >/dev/null 2>&1; then
    pass "DevContainer build succeeded"
else
    fail "DevContainer build failed"
fi

info "Starting DevContainer..."
DC_RESULT=$(devcontainer up --workspace-folder . 2>&1)
if echo "$DC_RESULT" | grep -q '"outcome":"success"'; then
    pass "DevContainer up succeeded"
    CONTAINER_ID=$(echo "$DC_RESULT" | grep -o '"containerId":"[^"]*"' | cut -d'"' -f4)
    info "Container ID: $CONTAINER_ID"
else
    fail "DevContainer up failed"
    echo "$DC_RESULT" | grep "error" || true
    exit 1
fi

# Phase 3: GID Sync Verification
section "Phase 3: GID Sync Verification"

if docker logs "$CONTAINER_ID" 2>&1 | grep -q "Container Initialization"; then
    pass "Entrypoint initialization ran"
else
    fail "Entrypoint initialization not found in logs"
fi

if docker logs "$CONTAINER_ID" 2>&1 | grep -q "Docker GID sync complete"; then
    pass "Docker GID sync completed"
else
    fail "Docker GID sync not completed"
fi

CONTAINER_DOCKER_GID=$(docker exec -u jovian "$CONTAINER_ID" bash -c 'getent group docker | cut -d: -f3')
if [ "$CONTAINER_DOCKER_GID" = "$HOST_GID" ]; then
    pass "Container docker group GID matches host ($CONTAINER_DOCKER_GID)"
else
    fail "Container docker group GID ($CONTAINER_DOCKER_GID) doesn't match host ($HOST_GID)"
fi

if docker exec -u jovian "$CONTAINER_ID" bash -c 'id -nG | grep -qw docker'; then
    pass "jovian user is in docker group"
else
    fail "jovian user not in docker group"
fi

# Phase 4: Docker Access Tests
section "Phase 4: Docker Access Tests"

if docker exec -u jovian "$CONTAINER_ID" bash -l -c 'docker ps >/dev/null 2>&1'; then
    pass "docker ps works"
else
    fail "docker ps failed"
fi

if docker exec -u jovian "$CONTAINER_ID" bash -l -c 'docker images >/dev/null 2>&1'; then
    pass "docker images works"
else
    fail "docker images failed"
fi

if docker exec -u jovian "$CONTAINER_ID" bash -l -c 'docker info >/dev/null 2>&1'; then
    pass "docker info works"
else
    fail "docker info failed"
fi

if docker exec -u jovian "$CONTAINER_ID" bash -l -c 'docker run --rm hello-world >/dev/null 2>&1'; then
    pass "docker run works"
else
    fail "docker run failed"
fi

# Phase 5: Multi-Terminal Tests
section "Phase 5: Multi-Terminal Tests"

for i in 1 2 3; do
    if docker exec -u jovian "$CONTAINER_ID" bash -l -c 'id -G' | grep -qw "$HOST_GID"; then
        pass "Terminal $i has correct Docker GID"
    else
        fail "Terminal $i missing correct Docker GID"
    fi
done

if docker exec -u jovian "$CONTAINER_ID" bash -l -c 'docker ps >/dev/null 2>&1'; then
    pass "Login shell has Docker access"
else
    fail "Login shell Docker access failed"
fi

if docker exec -u jovian "$CONTAINER_ID" bash -c 'docker ps >/dev/null 2>&1'; then
    pass "Non-login shell has Docker access"
else
    fail "Non-login shell Docker access failed"
fi

# Phase 6: Auto-Refresh Tests
section "Phase 6: Auto-Refresh Tests"

REFRESH_FLAG=$(docker exec -u jovian "$CONTAINER_ID" bash -l -c 'echo $DOCKER_GROUP_REFRESHED')
if [ -n "$REFRESH_FLAG" ]; then
    info "Auto-refresh flag set: $REFRESH_FLAG"
    pass "Auto-refresh mechanism active"
else
    info "Auto-refresh not triggered (GID already correct)"
fi

# Check welcome message
WELCOME_MSG=$(docker exec -u jovian "$CONTAINER_ID" bash -l -c 'exit' 2>&1 | head -10)
if echo "$WELCOME_MSG" | grep -q "Welcome to Arch DevOps Container"; then
    pass "Welcome message displays"
else
    fail "Welcome message not found"
fi

if echo "$WELCOME_MSG" | grep -q "Docker access: Ready"; then
    pass "Welcome message shows Docker status"
else
    fail "Welcome message missing Docker status"
fi

# Phase 7: Cleanup
section "Test Summary"

echo ""
echo "Tests Passed: $PASSED_TESTS"
echo "Tests Failed: $FAILED_TESTS"
echo ""

if [ $FAILED_TESTS -eq 0 ]; then
    echo -e "${GREEN}🎉 All tests passed!${NC}"
    echo ""
    info "DevContainer cleanup: docker stop $CONTAINER_ID"
    exit 0
else
    echo -e "${RED}❌ Some tests failed!${NC}"
    echo ""
    info "Container left running for debugging: $CONTAINER_ID"
    info "Check logs: docker logs $CONTAINER_ID"
    info "Shell into container: docker exec -it -u jovian $CONTAINER_ID bash -l"
    exit 1
fi
