#!/bin/bash
# Comprehensive GHCR Workflow Test
# Tests the complete GitHub Container Registry integration

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

# Test counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
SKIPPED_TESTS=0

# Test result tracking
pass_test() {
    echo -e "${GREEN}✓${NC} $1"
    ((PASSED_TESTS++))
    ((TOTAL_TESTS++))
}

fail_test() {
    echo -e "${RED}✗${NC} $1"
    ((FAILED_TESTS++))
    ((TOTAL_TESTS++))
}

skip_test() {
    echo -e "${YELLOW}⊘${NC} $1"
    ((SKIPPED_TESTS++))
    ((TOTAL_TESTS++))
}

info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

section() {
    echo ""
    echo -e "${BLUE}═══ $1 ═══${NC}"
}

# =============================================================================
# Phase 1: Pre-Flight Checks
# =============================================================================

section "Phase 1: Pre-Flight Checks"

# Test 1.1: Verify pixi is installed
if command -v pixi &>/dev/null; then
    PIXI_VERSION=$(pixi --version 2>&1 | head -1)
    pass_test "pixi is installed: $PIXI_VERSION"
else
    fail_test "pixi is not installed"
    exit 1
fi

# Test 1.2: Verify Docker is accessible
if docker ps &>/dev/null; then
    DOCKER_VERSION=$(docker --version)
    pass_test "Docker is accessible: $DOCKER_VERSION"
else
    fail_test "Docker is not accessible"
    exit 1
fi

# Test 1.3: Verify local image exists
if docker images arch-devops:latest --format "{{.Repository}}" | grep -q "arch-devops"; then
    IMAGE_SIZE=$(docker images arch-devops:latest --format "{{.Size}}")
    IMAGE_CREATED=$(docker images arch-devops:latest --format "{{.CreatedAt}}")
    pass_test "Local image exists: arch-devops:latest ($IMAGE_SIZE, created: $IMAGE_CREATED)"
else
    fail_test "Local image arch-devops:latest does not exist"
    info "Run 'pixi run build' to create the image"
    exit 1
fi

# Test 1.4: Verify pixi.toml has GHCR tasks
if grep -q "ghcr-login" pixi.toml && \
   grep -q "ghcr-tag" pixi.toml && \
   grep -q "ghcr-push" pixi.toml && \
   grep -q "ghcr-publish" pixi.toml && \
   grep -q "ghcr-pull" pixi.toml; then
    pass_test "pixi.toml contains all GHCR tasks"
else
    fail_test "pixi.toml is missing GHCR tasks"
    exit 1
fi

# Test 1.5: Verify task list includes GHCR tasks
TASK_LIST=$(pixi task list 2>&1)
if echo "$TASK_LIST" | grep -q "ghcr-login" && \
   echo "$TASK_LIST" | grep -q "ghcr-tag" && \
   echo "$TASK_LIST" | grep -q "ghcr-push" && \
   echo "$TASK_LIST" | grep -q "ghcr-publish" && \
   echo "$TASK_LIST" | grep -q "ghcr-pull"; then
    pass_test "All GHCR tasks are available in pixi task list"
else
    fail_test "GHCR tasks not found in pixi task list"
    exit 1
fi

# =============================================================================
# Phase 2: Image Tagging Test
# =============================================================================

section "Phase 2: Image Tagging Test"

# Test 2.1: Tag image for GHCR
info "Running: pixi run ghcr-tag"
if pixi run ghcr-tag 2>&1 | tee /tmp/ghcr-tag.log; then
    pass_test "Image tagging completed successfully"
else
    fail_test "Image tagging failed"
    cat /tmp/ghcr-tag.log
    exit 1
fi

# Test 2.2: Verify latest tag exists
if docker images ghcr.io/atrawog/arch-devops:latest --format "{{.Repository}}" | grep -q "ghcr.io/atrawog/arch-devops"; then
    TAG_SIZE=$(docker images ghcr.io/atrawog/arch-devops:latest --format "{{.Size}}")
    pass_test "Tag ghcr.io/atrawog/arch-devops:latest exists ($TAG_SIZE)"
else
    fail_test "Tag ghcr.io/atrawog/arch-devops:latest not found"
fi

# Test 2.3: Verify version tag exists
if docker images ghcr.io/atrawog/arch-devops:v1.0.0 --format "{{.Repository}}" | grep -q "ghcr.io/atrawog/arch-devops"; then
    TAG_SIZE=$(docker images ghcr.io/atrawog/arch-devops:v1.0.0 --format "{{.Size}}")
    pass_test "Tag ghcr.io/atrawog/arch-devops:v1.0.0 exists ($TAG_SIZE)"
else
    fail_test "Tag ghcr.io/atrawog/arch-devops:v1.0.0 not found"
fi

# Test 2.4: Verify both tags point to same image
LATEST_ID=$(docker images ghcr.io/atrawog/arch-devops:latest --format "{{.ID}}" 2>/dev/null || echo "")
VERSION_ID=$(docker images ghcr.io/atrawog/arch-devops:v1.0.0 --format "{{.ID}}" 2>/dev/null || echo "")
BASE_ID=$(docker images arch-devops:latest --format "{{.ID}}" 2>/dev/null || echo "")

if [ -n "$LATEST_ID" ] && [ -n "$VERSION_ID" ] && [ -n "$BASE_ID" ]; then
    if [ "$LATEST_ID" = "$VERSION_ID" ] && [ "$LATEST_ID" = "$BASE_ID" ]; then
        pass_test "All tags point to same image ID: $LATEST_ID"
    else
        fail_test "Tags point to different images: latest=$LATEST_ID, version=$VERSION_ID, base=$BASE_ID"
    fi
else
    fail_test "Could not verify image IDs"
fi

# =============================================================================
# Phase 3: Authentication Check
# =============================================================================

section "Phase 3: Authentication Check"

# Test 3.1: Check if GITHUB_TOKEN is set
if [ -n "$GITHUB_TOKEN" ]; then
    TOKEN_LENGTH=${#GITHUB_TOKEN}
    pass_test "GITHUB_TOKEN is set (length: $TOKEN_LENGTH characters)"
    AUTHENTICATED=true
else
    skip_test "GITHUB_TOKEN not set - authentication tests will be skipped"
    info "To test authentication: export GITHUB_TOKEN=your_token"
    AUTHENTICATED=false
fi

# Test 3.2: Test ghcr-login command (if token exists)
if [ "$AUTHENTICATED" = true ]; then
    info "Running: pixi run ghcr-login"
    if pixi run ghcr-login 2>&1 | tee /tmp/ghcr-login.log; then
        if grep -q "Login Succeeded" /tmp/ghcr-login.log; then
            pass_test "Login to ghcr.io succeeded"
        else
            fail_test "Login completed but 'Login Succeeded' not found in output"
            cat /tmp/ghcr-login.log
        fi
    else
        fail_test "Login to ghcr.io failed"
        cat /tmp/ghcr-login.log
    fi
else
    skip_test "ghcr-login (GITHUB_TOKEN not set)"
fi

# Test 3.3: Verify Docker config contains ghcr.io credentials
if [ "$AUTHENTICATED" = true ]; then
    if [ -f ~/.docker/config.json ] && grep -q "ghcr.io" ~/.docker/config.json; then
        pass_test "Docker config contains ghcr.io credentials"
    else
        fail_test "Docker config does not contain ghcr.io credentials"
    fi
else
    skip_test "Docker credentials check (not authenticated)"
fi

# =============================================================================
# Phase 4: Push Workflow Test (Only if Authenticated)
# =============================================================================

section "Phase 4: Push Workflow Test"

if [ "$AUTHENTICATED" = true ]; then
    # Test 4.1: Test ghcr-push command
    info "Running: pixi run ghcr-push"
    info "This will push ~3.79GB to GHCR - may take several minutes"

    if pixi run ghcr-push 2>&1 | tee /tmp/ghcr-push.log; then
        pass_test "Push to ghcr.io completed successfully"
    else
        fail_test "Push to ghcr.io failed"
        cat /tmp/ghcr-push.log
    fi

    # Test 4.2: Verify both tags were pushed
    if grep -q "ghcr.io/atrawog/arch-devops:latest" /tmp/ghcr-push.log && \
       grep -q "ghcr.io/atrawog/arch-devops:v1.0.0" /tmp/ghcr-push.log; then
        pass_test "Both tags (latest and v1.0.0) were pushed"
    else
        fail_test "Not all tags were pushed"
    fi

    PUSHED=true
else
    skip_test "ghcr-push (not authenticated)"
    skip_test "Tag verification (not pushed)"
    PUSHED=false
    info "To test push workflow:"
    info "  1. Create GitHub PAT at: https://github.com/settings/tokens/new"
    info "  2. Add scopes: write:packages, read:packages"
    info "  3. export GITHUB_TOKEN=your_token"
    info "  4. Run this test again"
fi

# =============================================================================
# Phase 5: Pull Verification (Only if Pushed)
# =============================================================================

section "Phase 5: Pull Verification"

if [ "$PUSHED" = true ]; then
    # Test 5.1: Remove local GHCR tags
    info "Removing local GHCR tags to test pull"
    docker rmi ghcr.io/atrawog/arch-devops:latest 2>/dev/null || true
    docker rmi ghcr.io/atrawog/arch-devops:v1.0.0 2>/dev/null || true

    if ! docker images ghcr.io/atrawog/arch-devops:latest --format "{{.Repository}}" | grep -q "ghcr.io/atrawog/arch-devops"; then
        pass_test "Local GHCR tags removed"
    else
        fail_test "Could not remove local GHCR tags"
    fi

    # Test 5.2: Pull from GHCR
    info "Running: pixi run ghcr-pull"
    if pixi run ghcr-pull 2>&1 | tee /tmp/ghcr-pull.log; then
        pass_test "Pull from ghcr.io completed successfully"
    else
        fail_test "Pull from ghcr.io failed"
        cat /tmp/ghcr-pull.log
    fi

    # Test 5.3: Verify pulled image exists
    if docker images ghcr.io/atrawog/arch-devops:latest --format "{{.Repository}}" | grep -q "ghcr.io/atrawog/arch-devops"; then
        PULLED_SIZE=$(docker images ghcr.io/atrawog/arch-devops:latest --format "{{.Size}}")
        pass_test "Pulled image exists: ghcr.io/atrawog/arch-devops:latest ($PULLED_SIZE)"
    else
        fail_test "Pulled image not found"
    fi

    # Test 5.4: Verify pulled image matches local
    PULLED_ID=$(docker images ghcr.io/atrawog/arch-devops:latest --format "{{.ID}}" 2>/dev/null || echo "")
    LOCAL_ID=$(docker images arch-devops:latest --format "{{.ID}}" 2>/dev/null || echo "")

    if [ -n "$PULLED_ID" ] && [ -n "$LOCAL_ID" ]; then
        if [ "$PULLED_ID" = "$LOCAL_ID" ]; then
            pass_test "Pulled image matches local image (ID: $PULLED_ID)"
        else
            fail_test "Pulled image differs from local (pulled: $PULLED_ID, local: $LOCAL_ID)"
        fi
    else
        fail_test "Could not compare image IDs"
    fi
else
    skip_test "Pull verification (image not pushed)"
    info "Complete authentication and push steps to enable pull verification"
fi

# =============================================================================
# Phase 6: DevContainer Integration Test
# =============================================================================

section "Phase 6: DevContainer Integration Test"

# Test 6.1: Verify devcontainer.json contains GHCR image
if grep -q '"image": "ghcr.io/atrawog/arch-devops:latest"' .devcontainer/devcontainer.json; then
    pass_test "devcontainer.json configured to use GHCR image"
else
    fail_test "devcontainer.json not configured for GHCR image"
fi

# Test 6.2: Verify devcontainer.json has fallback build
if grep -q '"dockerfile": "../Dockerfile"' .devcontainer/devcontainer.json && \
   grep -q '"context": ".."' .devcontainer/devcontainer.json; then
    pass_test "devcontainer.json has fallback build configuration"
else
    fail_test "devcontainer.json missing fallback build"
fi

# Test 6.3: Verify REGISTRY.md exists
if [ -f "REGISTRY.md" ]; then
    REGISTRY_SIZE=$(wc -l < REGISTRY.md)
    pass_test "REGISTRY.md exists ($REGISTRY_SIZE lines)"
else
    fail_test "REGISTRY.md not found"
fi

# Test 6.4: Verify README.md contains GHCR section
if [ -f "README.md" ] && grep -q "GitHub Container Registry" README.md; then
    pass_test "README.md contains GHCR documentation"
else
    fail_test "README.md missing GHCR documentation"
fi

# =============================================================================
# Phase 7: Complete Workflow Test (ghcr-publish)
# =============================================================================

section "Phase 7: Complete Workflow Test"

if [ "$AUTHENTICATED" = true ]; then
    info "Testing pixi run ghcr-publish (build → tag → push)"
    info "Note: This will rebuild the image"

    # Test 7.1: Test complete workflow
    skip_test "ghcr-publish workflow (skipped to avoid rebuild - already tested components)"
    info "To test complete workflow manually: pixi run ghcr-publish"
    info "This runs: build → ghcr-tag → ghcr-push"
else
    skip_test "ghcr-publish workflow (not authenticated)"
fi

# =============================================================================
# Test Summary
# =============================================================================

echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "                     GHCR WORKFLOW TEST SUMMARY"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "Total Tests:   $TOTAL_TESTS"
echo -e "${GREEN}Passed:        $PASSED_TESTS${NC}"
echo -e "${RED}Failed:        $FAILED_TESTS${NC}"
echo -e "${YELLOW}Skipped:       $SKIPPED_TESTS${NC}"
echo ""

if [ $FAILED_TESTS -eq 0 ]; then
    echo -e "${GREEN}✓ All tests passed!${NC}"
    echo ""

    if [ "$AUTHENTICATED" = false ]; then
        echo -e "${YELLOW}Note: Some tests were skipped (GITHUB_TOKEN not set)${NC}"
        echo ""
        echo "To complete full testing:"
        echo "  1. Create GitHub PAT: https://github.com/settings/tokens/new"
        echo "  2. Add scopes: write:packages, read:packages"
        echo "  3. export GITHUB_TOKEN=your_token"
        echo "  4. Run: bash scripts/test-ghcr-workflow.sh"
    else
        echo "All GHCR workflow components tested successfully!"
        echo ""
        echo "Your image is now available at:"
        echo "  - ghcr.io/atrawog/arch-devops:latest"
        echo "  - ghcr.io/atrawog/arch-devops:v1.0.0"
    fi

    exit 0
else
    echo -e "${RED}✗ Some tests failed${NC}"
    echo ""
    echo "Review the output above for details"
    exit 1
fi
