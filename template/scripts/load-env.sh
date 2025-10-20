#!/bin/bash
# Load environment variables from .env file
# Safe sourcing with validation and error handling

# Get the project root directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$PROJECT_ROOT/.env"
ENV_EXAMPLE="$PROJECT_ROOT/.env.example"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored messages
info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

success() {
    echo -e "${GREEN}✓${NC} $1"
}

warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

error() {
    echo -e "${RED}✗${NC} $1"
}

# Check if .env file exists
if [ ! -f "$ENV_FILE" ]; then
    warning ".env file not found at: $ENV_FILE"

    # Check if .env.example exists
    if [ -f "$ENV_EXAMPLE" ]; then
        info "Found .env.example template"
        echo ""
        echo "To create your .env file:"
        echo "  cp .env.example .env"
        echo "  nano .env  # Edit with your credentials"
        echo ""

        # Offer to create .env from template
        if [ -t 0 ]; then  # Check if running interactively
            read -p "Create .env from .env.example now? (y/N) " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                cp "$ENV_EXAMPLE" "$ENV_FILE"
                success "Created .env from template"
                info "Edit .env with your credentials before using"
                return 1
            fi
        fi
    else
        error ".env.example template not found"
        error "Cannot create .env file"
        return 1
    fi

    return 1
fi

# Validate .env file is readable
if [ ! -r "$ENV_FILE" ]; then
    error ".env file is not readable: $ENV_FILE"
    error "Check file permissions"
    return 1
fi

# Count loaded variables
LOADED_COUNT=0

# Source .env file safely
# This loads environment variables line by line, skipping comments and empty lines
while IFS='=' read -r key value; do
    # Skip empty lines
    [ -z "$key" ] && continue

    # Skip comments
    [[ "$key" =~ ^[[:space:]]*# ]] && continue

    # Trim whitespace
    key=$(echo "$key" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    value=$(echo "$value" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

    # Skip if key is empty after trimming
    [ -z "$key" ] && continue

    # Remove quotes from value if present
    value="${value%\"}"
    value="${value#\"}"
    value="${value%\'}"
    value="${value#\'}"

    # Export the variable
    export "$key=$value"
    ((LOADED_COUNT++))

done < "$ENV_FILE"

if [ $LOADED_COUNT -gt 0 ]; then
    success "Loaded $LOADED_COUNT environment variables from .env"
else
    warning "No environment variables found in .env"
    info "Check if .env file contains valid KEY=value pairs"
fi

# Validate critical environment variables (optional)
MISSING_VARS=()

# Check for common required variables (customize as needed)
# Uncomment to enforce required variables
# if [ -z "$GITHUB_TOKEN" ]; then
#     MISSING_VARS+=("GITHUB_TOKEN")
# fi

# if [ -z "$AWS_ACCESS_KEY_ID" ]; then
#     MISSING_VARS+=("AWS_ACCESS_KEY_ID")
# fi

# if [ -z "$AWS_SECRET_ACCESS_KEY" ]; then
#     MISSING_VARS+=("AWS_SECRET_ACCESS_KEY")
# fi

# Report missing variables
if [ ${#MISSING_VARS[@]} -gt 0 ]; then
    warning "Missing recommended environment variables:"
    for var in "${MISSING_VARS[@]}"; do
        echo "  - $var"
    done
    echo ""
    info "These variables are not required but recommended"
    info "See .env.example for complete list"
fi

# Print loaded environment summary (without showing sensitive values)
if [ "$1" = "--verbose" ] || [ "$1" = "-v" ]; then
    info "Loaded environment variables:"
    while IFS='=' read -r key value; do
        # Skip empty lines and comments
        [ -z "$key" ] && continue
        [[ "$key" =~ ^[[:space:]]*# ]] && continue

        # Trim whitespace
        key=$(echo "$key" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        [ -z "$key" ] && continue

        # Show key with masked value
        if [[ "$key" =~ (TOKEN|PASSWORD|SECRET|KEY) ]]; then
            echo "  $key=***masked***"
        else
            echo "  $key=${!key}"
        fi
    done < "$ENV_FILE"
fi

return 0
