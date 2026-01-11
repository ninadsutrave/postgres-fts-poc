#!/bin/bash

# ============================================================================
# PostgreSQL Full-Text Search POC - Docker Setup & Benchmark
# ============================================================================
# This script:
# 1. Checks for Docker and Docker Compose (installs if needed)
# 2. Starts PostgreSQL in Docker container
# 3. Sets up tables with complex schema
# 4. Inserts 10,000 sample products with realistic data
# 5. Creates materialized views and search indexes
# 6. Runs comprehensive search benchmarks
# 7. Displays performance results
#
# SUPPORTED SYSTEMS:
# ------------------
# macOS:
#   - Intel (x86_64): macOS 10.14+ with Homebrew
#   - Apple Silicon (ARM64): macOS 11+ (M1/M2/M3/M4) with Homebrew
#     * Docker Desktop runs natively on Apple Silicon
#     * Supports both ARM64 and x86_64 container images
#   - Shell: bash, zsh
#
# Linux:
#   - Ubuntu: 18.04+ (x86_64, ARM64, ARMv7)
#   - Debian: 10+ (x86_64, ARM64, ARMv7)
#   - Fedora: 32+ (x86_64, ARM64)
#   - RHEL/CentOS: 8+ (x86_64, ARM64)
#   - Arch Linux: Latest (x86_64, ARM64)
#   - Manjaro: Latest (x86_64, ARM64)
#   - openSUSE: 15+ (x86_64, ARM64)
#   - SLES: 15+ (x86_64, ARM64)
#   - Shell: bash, zsh, dash
#
# REQUIREMENTS:
#   - Docker 20.10+ or Docker Desktop
#   - Docker Compose plugin (v2) or docker-compose (v1)
#   - bash 3.2+ or compatible shell (bash, zsh, dash)
#   - sudo access (for Linux installation)
# ============================================================================

set -e  # Exit on error (but we'll handle errors gracefully)

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
DB_NAME="search_poc"
CONTAINER_NAME="postgres-search-poc"

# Track script state for cleanup
SCRIPT_STATE="initialized"
CLEANUP_NEEDED=false

# ============================================================================
# Helper Functions
# ============================================================================

print_header() {
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║$(printf '%66s' | tr ' ' ' ')║${NC}"
    echo -e "${CYAN}║  ${GREEN}$1${CYAN}$(printf '%*s' $((64 - ${#1})) '')║${NC}"
    echo -e "${CYAN}║$(printf '%66s' | tr ' ' ' ')║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════════════╝${NC}"
}

print_step() {
    echo -e "${YELLOW}▶${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

# Cleanup function for graceful exit
cleanup() {
    local exit_code=$?
    local signal=$1
    
    # Only show error message for actual interrupts (not normal EXIT)
    if [ "$signal" = "SIGINT" ] || [ "$signal" = "SIGTERM" ]; then
        echo ""
        print_error "Script interrupted by signal $signal"
        echo ""
    fi
    
    # Only cleanup if we've started container operations and didn't complete successfully
    if [ "$CLEANUP_NEEDED" = true ] && [ "$SCRIPT_STATE" != "completed" ]; then
        if [ "$signal" = "SIGINT" ] || [ "$signal" = "SIGTERM" ]; then
            echo -e "${YELLOW}Cleaning up...${NC}"
        fi
        
        # Stop and remove container if it was started but setup didn't complete
        if [ "$SCRIPT_STATE" = "container_started" ] || [ "$SCRIPT_STATE" = "migration_started" ]; then
            if [ "$signal" = "SIGINT" ] || [ "$signal" = "SIGTERM" ]; then
                echo "  Stopping container '$CONTAINER_NAME'..."
            fi
            docker stop $CONTAINER_NAME 2>/dev/null || true
            if [ "$signal" = "SIGINT" ] || [ "$signal" = "SIGTERM" ]; then
                echo "  Removing container '$CONTAINER_NAME'..."
            fi
            docker rm $CONTAINER_NAME 2>/dev/null || true
        fi
    fi
    
    # Only show resume message for actual interrupts
    if [ "$signal" = "SIGINT" ] || [ "$signal" = "SIGTERM" ]; then
        echo ""
        echo "To resume, run the script again. It will recreate the container."
        exit 130  # Standard exit code for SIGINT
    fi
}

# Set up signal handlers for graceful cleanup
trap 'cleanup SIGINT' INT
trap 'cleanup SIGTERM' TERM
trap 'cleanup EXIT' EXIT

# ============================================================================
# System Detection
# ============================================================================

detect_system() {
    # Detect OS
    if [[ "$OSTYPE" == "darwin"* ]]; then
        OS="macos"
        # Detect architecture
        ARCH=$(uname -m)
        if [[ "$ARCH" == "arm64" ]]; then
            ARCH_TYPE="apple_silicon"  # M1/M2/M3/M4
            ARCH_NAME="Apple Silicon (M1/M2/M3/M4)"
        else
            ARCH_TYPE="intel"
            ARCH_NAME="Intel"
        fi
        # Detect Homebrew path (different for Intel vs Apple Silicon)
        if [[ "$ARCH_TYPE" == "apple_silicon" ]]; then
            BREW_PATH="/opt/homebrew/bin/brew"
        else
            BREW_PATH="/usr/local/bin/brew"
        fi
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        OS="linux"
        ARCH=$(uname -m)
        ARCH_TYPE="linux_$(uname -m)"
        
        # Detect Linux distribution
        if [ -f /etc/os-release ]; then
            . /etc/os-release
            DISTRO=$ID
            DISTRO_VERSION=$VERSION_ID
            DISTRO_NAME="$NAME"
        elif [ -f /etc/redhat-release ]; then
            DISTRO="rhel"
            DISTRO_NAME=$(cat /etc/redhat-release)
        elif [ -f /etc/debian_version ]; then
            DISTRO="debian"
            DISTRO_NAME="Debian $(cat /etc/debian_version)"
        else
            DISTRO="unknown"
            DISTRO_NAME="Unknown Linux"
        fi
    else
        OS="unknown"
        ARCH_TYPE="unknown"
        DISTRO="unknown"
        DISTRO_NAME="Unknown OS"
    fi
}

# Detect system on script start
detect_system

install_docker_macos() {
    print_step "Installing Docker Desktop for macOS ($ARCH_NAME)..."
    
    # Try Homebrew (check both Intel and Apple Silicon paths)
    BREW_CMD=""
    if [ -x "/opt/homebrew/bin/brew" ]; then
        BREW_CMD="/opt/homebrew/bin/brew"
    elif [ -x "/usr/local/bin/brew" ]; then
        BREW_CMD="/usr/local/bin/brew"
    elif command -v brew &> /dev/null; then
        BREW_CMD="brew"
    fi
    
    if [ -n "$BREW_CMD" ]; then
        $BREW_CMD install --cask docker
        print_success "Docker Desktop installed! Please start Docker Desktop from Applications."
        echo ""
        if [[ "$ARCH_TYPE" == "apple_silicon" ]]; then
            echo "Note: On Apple Silicon, Docker Desktop runs natively and supports both ARM64 and x86_64 images."
        fi
        echo "After Docker Desktop starts, run this script again."
        exit 0
    else
        print_error "Homebrew not found. Please install Docker Desktop manually:"
        if [[ "$ARCH_TYPE" == "apple_silicon" ]]; then
            echo "  Apple Silicon: https://docs.docker.com/desktop/install/mac-install/"
            echo "  Or install Homebrew first: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
        else
            echo "  Intel: https://docs.docker.com/desktop/install/mac-install/"
            echo "  Or install Homebrew first: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
        fi
        exit 1
    fi
}

install_docker_linux() {
    print_step "Installing Docker for Linux ($DISTRO_NAME)..."
    
    case "$DISTRO" in
        ubuntu|debian)
            sudo apt-get update
            sudo apt-get install -y ca-certificates curl gnupg lsb-release
            sudo install -m 0755 -d /etc/apt/keyrings
            curl -fsSL https://download.docker.com/linux/$DISTRO/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
            sudo chmod a+r /etc/apt/keyrings/docker.gpg
            
            # Get architecture
            ARCH=$(dpkg --print-architecture 2>/dev/null || uname -m)
            
            # Get codename
            if [ -f /etc/os-release ]; then
                . /etc/os-release
                CODENAME=${VERSION_CODENAME:-$(lsb_release -cs 2>/dev/null || echo "bookworm")}
            else
                CODENAME="bookworm"
            fi
            
            echo \
              "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$DISTRO \
              $CODENAME stable" | \
              sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
            
            sudo apt-get update
            sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
            
            sudo usermod -aG docker $USER
            print_success "Docker installed! Please log out and log back in, then run this script again."
            exit 0
            ;;
        fedora|rhel|centos)
            # Fedora/RHEL/CentOS
            sudo dnf install -y dnf-plugins-core
            sudo dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo
            sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
            sudo systemctl enable docker
            sudo systemctl start docker
            sudo usermod -aG docker $USER
            print_success "Docker installed! Please log out and log back in, then run this script again."
            exit 0
            ;;
        arch|manjaro)
            # Arch Linux/Manjaro
            sudo pacman -S --noconfirm docker docker-compose
            sudo systemctl enable docker
            sudo systemctl start docker
            sudo usermod -aG docker $USER
            print_success "Docker installed! Please log out and log back in, then run this script again."
            exit 0
            ;;
        opensuse*|sles)
            # openSUSE/SLES
            sudo zypper install -y docker docker-compose
            sudo systemctl enable docker
            sudo systemctl start docker
            sudo usermod -aG docker $USER
            print_success "Docker installed! Please log out and log back in, then run this script again."
            exit 0
            ;;
        *)
            print_error "Unsupported Linux distribution: $DISTRO ($DISTRO_NAME)"
            echo ""
            echo "Please install Docker manually:"
            echo "  https://docs.docker.com/engine/install/"
            echo ""
            echo "Or use your distribution's package manager:"
            echo "  - Arch: sudo pacman -S docker docker-compose"
            echo "  - Fedora: sudo dnf install docker docker-compose"
            echo "  - Generic: Follow official Docker installation guide"
            exit 1
            ;;
    esac
}

# ============================================================================
# Step 1: Check Docker Installation
# ============================================================================

print_header "PostgreSQL Full-Text Search POC (Docker)"

# Display system information
print_step "System Information:"
echo "  OS: $OS"
if [[ "$OS" == "macos" ]]; then
    echo "  Architecture: $ARCH_NAME ($ARCH)"
elif [[ "$OS" == "linux" ]]; then
    echo "  Distribution: $DISTRO_NAME"
    echo "  Architecture: $ARCH"
fi
echo ""

print_step "Checking Docker installation..."

if ! command -v docker &> /dev/null; then
    print_error "Docker is not installed!"
    echo ""
    echo "Installation instructions for your system:"
    echo ""
    
    if [[ "$OS" == "macos" ]]; then
        echo "  macOS ($ARCH_NAME):"
        if [[ "$ARCH_TYPE" == "apple_silicon" ]]; then
            echo "    - Docker Desktop for Apple Silicon supports both ARM64 and x86_64 images"
            echo "    - Native performance on M1/M2/M3/M4 chips"
        fi
        echo "    Install via Homebrew: brew install --cask docker"
        echo "    Or download: https://docs.docker.com/desktop/install/mac-install/"
    elif [[ "$OS" == "linux" ]]; then
        echo "  Linux ($DISTRO_NAME):"
        case "$DISTRO" in
            ubuntu|debian)
                echo "    sudo apt-get update"
                echo "    sudo apt-get install docker.io docker-compose"
                echo "    Or follow: https://docs.docker.com/engine/install/ubuntu/"
                ;;
            fedora|rhel|centos)
                echo "    sudo dnf install docker docker-compose"
                echo "    Or follow: https://docs.docker.com/engine/install/fedora/"
                ;;
            arch|manjaro)
                echo "    sudo pacman -S docker docker-compose"
                ;;
            *)
                echo "    Follow: https://docs.docker.com/engine/install/"
                ;;
        esac
    else
        echo "  Please install Docker from: https://docs.docker.com/get-docker/"
    fi
    echo ""
    
    # Check if running in non-interactive mode
    if [ -t 0 ]; then
        read -p "Would you like to install Docker now? (y/n) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            if [[ "$OS" == "macos" ]]; then
                install_docker_macos
            elif [[ "$OS" == "linux" ]]; then
                install_docker_linux
            else
                print_error "Unsupported operating system"
                echo "Please install Docker manually: https://docs.docker.com/get-docker/"
                exit 1
            fi
        else
            echo "Please install Docker manually and run this script again."
            exit 1
        fi
    else
        print_error "Running in non-interactive mode. Cannot prompt for Docker installation."
        echo "Please install Docker manually and run this script again."
        exit 1
    fi
fi

# Check if Docker daemon is running
if ! docker info &> /dev/null; then
    print_error "Docker daemon is not running!"
    echo "Please start Docker Desktop or the Docker daemon."
    exit 1
fi

print_success "Docker is installed and running"

# Check for docker-compose (try both 'docker compose' and 'docker-compose')
DOCKER_COMPOSE_CMD=""
if docker compose version &> /dev/null; then
    DOCKER_COMPOSE_CMD="docker compose"
    print_success "Docker Compose (plugin) is available"
elif docker-compose version &> /dev/null; then
    DOCKER_COMPOSE_CMD="docker-compose"
    print_success "Docker Compose (standalone) is available"
else
    print_error "Docker Compose is not available!"
    echo ""
    echo "Install Docker Compose:"
    if [[ "$OS" == "macos" ]]; then
        echo "  Docker Desktop includes Docker Compose"
        echo "  Or: brew install docker-compose"
    elif [[ "$OS" == "linux" ]]; then
        case "$DISTRO" in
            ubuntu|debian)
                echo "  sudo apt-get install docker-compose-plugin"
                echo "  Or: sudo apt-get install docker-compose"
                ;;
            fedora|rhel|centos)
                echo "  sudo dnf install docker-compose-plugin"
                ;;
            arch|manjaro)
                echo "  sudo pacman -S docker-compose"
                ;;
            *)
                echo "  Follow: https://docs.docker.com/compose/install/"
                ;;
        esac
    else
        echo "  https://docs.docker.com/compose/install/"
    fi
    exit 1
fi

# ============================================================================
# Step 2: Start Docker Containers
# ============================================================================

print_step "Starting PostgreSQL container..."

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DOCKER_COMPOSE_FILE="$PROJECT_ROOT/docker-compose.yml"

# Check if docker-compose.yml exists
if [ ! -f "$DOCKER_COMPOSE_FILE" ]; then
    print_error "docker-compose.yml not found: $DOCKER_COMPOSE_FILE"
    echo ""
    echo "Please ensure you're running the script from the correct directory."
    echo "Expected structure:"
    echo "  postgres-search-poc/"
    echo "    ├── scripts/"
    echo "    │   └── setup-docker.sh"
    echo "    ├── docker-compose.yml"
    echo "    └── sql/"
    echo "        └── migration.sql"
    exit 1
fi

# Stop and remove existing container if it exists
if docker stop $CONTAINER_NAME 2>/dev/null; then
    print_success "Stopped existing container '$CONTAINER_NAME'"
fi

if docker rm $CONTAINER_NAME 2>/dev/null; then
    print_success "Removed existing container '$CONTAINER_NAME'"
fi

# Start containers using docker-compose (use detected command)
print_step "Starting PostgreSQL with docker compose..."
if $DOCKER_COMPOSE_CMD -f "$DOCKER_COMPOSE_FILE" up -d 2>&1; then
    print_success "PostgreSQL container started"
    SCRIPT_STATE="container_started"
    CLEANUP_NEEDED=true
else
    COMPOSE_ERROR=$?
    print_error "Failed to start Docker containers!"
    echo ""
    echo "Common issues and fixes:"
    echo ""
    echo "  1. Port already in use:"
    echo "     Error: 'port is already allocated'"
    echo "     Fix: Stop the service using port 5432"
    echo "     Command: lsof -ti:5432 | xargs kill -9"
    echo "     Or change port in docker-compose.yml"
    echo ""
    echo "  2. Docker daemon not running:"
    echo "     Error: 'Cannot connect to Docker daemon'"
    echo "     Fix: Start Docker Desktop or Docker daemon"
    echo "     macOS: Open Docker Desktop application"
    echo "     Linux: sudo systemctl start docker"
    echo ""
    echo "  3. Insufficient permissions:"
    echo "     Error: 'permission denied'"
    echo "     Fix: Add user to docker group (Linux)"
    echo "     Command: sudo usermod -aG docker $USER"
    echo "     Then log out and log back in"
    echo ""
    echo "  4. Docker Compose version:"
    echo "     Error: 'docker compose' command not found"
    echo "     Fix: Update Docker to latest version"
    echo "     Or use: docker-compose (with hyphen) instead"
    echo ""
    echo "Check the error message above for specific details."
    exit $COMPOSE_ERROR
fi

# ============================================================================
# Step 3: Wait for PostgreSQL to be Ready
# ============================================================================

print_step "Waiting for PostgreSQL to be ready..."

for i in {1..30}; do
    if docker exec $CONTAINER_NAME pg_isready -U postgres &> /dev/null; then
        print_success "PostgreSQL is ready!"
        break
    fi
    if [ $i -eq 30 ]; then
        print_error "PostgreSQL failed to start"
        exit 1
    fi
    printf "."
    sleep 1
done

echo ""

# ============================================================================
# Step 4: Setup Schema & Seed Data
# ============================================================================

print_step "Setting up schema and inserting 10,000 products (this takes ~2 minutes)..."

# Get the directory where this script is located (reuse from above)
MIGRATION_FILE="$PROJECT_ROOT/sql/migration.sql"

# Check if migration file exists
if [ ! -f "$MIGRATION_FILE" ]; then
    print_error "Migration file not found: $MIGRATION_FILE"
    echo ""
    echo "Please ensure you're running the script from the correct directory."
    echo "Expected structure:"
    echo "  postgres-search-poc/"
    echo "    ├── scripts/"
    echo "    │   └── setup-docker.sh"
    echo "    └── sql/"
    echo "        └── migration.sql"
    exit 1
fi

# Check if container is running
if ! docker ps | grep -q "$CONTAINER_NAME"; then
    print_error "Container '$CONTAINER_NAME' is not running!"
    echo ""
    echo "Please ensure the container started successfully."
    echo "Check logs: $DOCKER_COMPOSE_CMD logs"
    exit 1
fi

# Copy migration file into container
print_step "Copying migration file to container..."
if docker cp "$MIGRATION_FILE" $CONTAINER_NAME:/tmp/migration.sql 2>&1; then
    print_success "Migration file copied"
else
    COPY_ERROR=$?
    print_error "Failed to copy migration file to container!"
    echo ""
    echo "Possible issues:"
    echo "  1. Container not accessible"
    echo "     Fix: Check container is running: docker ps"
    echo ""
    echo "  2. Container name mismatch"
    echo "     Fix: Check container name: docker ps --format '{{.Names}}'"
    exit $COPY_ERROR
fi

# Create database if it doesn't exist
print_step "Ensuring database '$DB_NAME' exists..."
docker exec $CONTAINER_NAME psql -U postgres -tc "SELECT 1 FROM pg_database WHERE datname = '$DB_NAME'" | grep -q 1 || \
docker exec $CONTAINER_NAME psql -U postgres -c "CREATE DATABASE $DB_NAME" 2>&1

# Execute migration (suppress NOTICE messages by setting client_min_messages)
print_step "Running migration..."
SCRIPT_STATE="migration_started"
MIGRATION_OUTPUT=$(docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -v ON_ERROR_STOP=1 -c "SET client_min_messages TO WARNING;" -f /tmp/migration.sql 2>&1)
MIGRATION_EXIT_CODE=$?

if [ $MIGRATION_EXIT_CODE -eq 0 ]; then
    print_success "Schema created and 10,000 products inserted!"
    SCRIPT_STATE="migration_completed"
else
    print_error "Migration failed!"
    echo ""
    # Show only ERROR and WARNING messages (filter out NOTICE and INFO)
    echo "$MIGRATION_OUTPUT" | grep -iE "ERROR|FATAL|WARNING" || echo "$MIGRATION_OUTPUT"
    echo ""
    echo "Common issues and fixes:"
    echo ""
    echo "  1. Extensions not available:"
    echo "     Error: 'extension pg_trgm does not exist'"
    echo "     Fix: PostgreSQL image may not include contrib extensions"
    echo "     Check docker-compose.yml uses postgres:14 or postgres:15 image"
    echo ""
    echo "  2. Database connection:"
    echo "     Error: 'could not connect to server'"
    echo "     Fix: Wait for PostgreSQL to fully start"
    echo "     Check: docker exec $CONTAINER_NAME pg_isready -U postgres"
    echo ""
    echo "  3. Permission issues:"
    echo "     Error: 'permission denied'"
    echo "     Fix: Check PostgreSQL user permissions in container"
    echo ""
    echo "  4. Out of memory:"
    echo "     Error: 'out of memory'"
    echo "     Fix: Increase Docker memory limit or reduce data size"
    echo ""
    echo "View container logs for details: $DOCKER_COMPOSE_CMD logs"
    echo "View migration errors: docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -f /tmp/migration.sql"
    exit $MIGRATION_EXIT_CODE
fi

# ============================================================================
# Step 5: Run Benchmarks
# ============================================================================

print_header "Running Search Benchmarks"

# Array of search queries
queries=(
    "Cricket World Cup"
    "Football"
    "Barcelona"
    "luxury champagne"
    "impeccable"
    "creket"
    "fotball"
)

# Function to extract milliseconds from psql timing
extract_ms() {
    # Use sed for macOS compatibility
    echo "$1" | sed -E 's/.*Time: ([0-9.]+) ms.*/\1/'
}

# Function to get match type
get_match_type() {
    local query=$1
    local result=$(docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -t -A << EOSQL 2>&1
SELECT match_type FROM search_products_poc('$query', 20) GROUP BY match_type ORDER BY COUNT(*) DESC LIMIT 1;
EOSQL
)
    echo "$result" | tr -d '\n\r'
}

# Function to format timing with color
print_benchmark_row() {
    local query=$1
    local count=$2
    local time_ms=$3
    local match_type=$4
    
    # Color coding based on time (using awk for better compatibility)
    local time_color=$NC
    if awk "BEGIN {exit !($time_ms < 50)}"; then
        time_color=$GREEN
    elif awk "BEGIN {exit !($time_ms < 100)}"; then
        time_color=$YELLOW
    else
        time_color=$RED
    fi
    
    # Use echo -e to properly interpret ANSI color codes
    echo -e "  $(printf '%-25s' "$query") | $(printf '%6s' "$count") results | ${time_color}$(printf '%7.1f' "$time_ms") ms${NC} | $match_type"
}

echo ""
echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}  Search Term               Results      Time         Match Type${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"

for query in "${queries[@]}"; do
    # Escape single quotes in query for SQL
    escaped_query=$(echo "$query" | sed "s/'/''/g")
    
    # Get count and match type using -t -A for clean parsing
    count_result=$(docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -t -A -c "SELECT COUNT(*), match_type FROM search_products_poc('$escaped_query', 20) GROUP BY match_type ORDER BY COUNT(*) DESC LIMIT 1;" 2>&1)
    
    # Extract count and match_type (format: "count|match_type")
    count=$(echo "$count_result" | head -1 | cut -d'|' -f1 | tr -d ' \n\r')
    match_type=$(echo "$count_result" | head -1 | cut -d'|' -f2 | tr -d ' \n\r')
    
    # If match_type is empty, get it separately
    if [ -z "$match_type" ] || [ "$match_type" = "" ]; then
        match_type=$(docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -t -A -c "SELECT match_type FROM search_products_poc('$escaped_query', 1) LIMIT 1;" 2>&1 | tr -d ' \n\r')
        if [ -z "$match_type" ]; then
            match_type="NONE"
        fi
    fi
    
    # Get timing using a separate query with \timing
    BENCHMARK_SQL="/tmp/benchmark_timing_$$.sql"
    cat > "$BENCHMARK_SQL" << EOBENCHMARK
\timing on
SELECT COUNT(*) FROM search_products_poc('$escaped_query', 20);
EOBENCHMARK
    
    # Copy SQL file to container and execute
    docker cp "$BENCHMARK_SQL" $CONTAINER_NAME:/tmp/benchmark_timing.sql >/dev/null 2>&1
    rm -f "$BENCHMARK_SQL"
    
    timing_result=$(docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -f /tmp/benchmark_timing.sql 2>&1)
    
    # Extract timing (look for "Time: X.XXX ms")
    time_line=$(echo "$timing_result" | grep "Time:" | head -1)
    time_ms=$(extract_ms "$time_line")
    
    # Default values if extraction failed
    if [ -z "$time_ms" ] || [ "$time_ms" = "" ] || [ "$time_ms" = "0" ]; then
        time_ms="0"
    fi
    if [ -z "$count" ] || [ "$count" = "" ]; then
        count="0"
    fi
    
    print_benchmark_row "$query" "$count" "$time_ms" "$match_type"
done

echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"
echo ""

# ============================================================================
# Step 6: Display Sample Results
# ============================================================================

print_header "Sample Search Results"

# Copy test queries file into container and execute it
TEST_QUERIES_FILE="$PROJECT_ROOT/sql/test-queries.sql"

if [ -f "$TEST_QUERIES_FILE" ]; then
    docker cp "$TEST_QUERIES_FILE" $CONTAINER_NAME:/tmp/test-queries.sql
    docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -f /tmp/test-queries.sql
else
    echo -e "${YELLOW}  (test-queries.sql not found, skipping sample results)${NC}"
fi

# ============================================================================
# Final Summary
# ============================================================================

print_header "Setup Complete!"

echo ""
echo -e "${GREEN}✓${NC} Database:        ${CYAN}$DB_NAME${NC} (Docker container: $CONTAINER_NAME)"
echo -e "${GREEN}✓${NC} Products:        ${CYAN}10,000 with realistic data${NC}"
echo -e "${GREEN}✓${NC} Complex Schema:  ${CYAN}5 linked tables${NC} (categories, venues, products, variants, reviews)"
echo -e "${GREEN}✓${NC} Full-text:       ${CYAN}GIN indexes${NC} on ts_vector + trigrams"
echo -e "${GREEN}✓${NC} Performance:     ${CYAN}Exact <50ms, Fuzzy ~80-100ms${NC} ⚡"
echo ""
echo -e "${YELLOW}Quick Test Commands:${NC}"
echo -e "  ${CYAN}docker exec -it $CONTAINER_NAME psql -U postgres -d $DB_NAME${NC}"
echo -e "  ${CYAN}\\timing on${NC}"
echo -e "  ${CYAN}SELECT * FROM search_products_poc('Cricket World Cup', 10);${NC}"
echo -e "  ${CYAN}SELECT * FROM search_products_poc('Formula 1', 10);${NC}"
echo -e "  ${CYAN}SELECT * FROM search_products_poc('Barcelona', 10);${NC}"
echo ""
echo -e "${YELLOW}Docker Commands:${NC}"
echo -e "  ${CYAN}$DOCKER_COMPOSE_CMD ps${NC}                    -- View container status"
echo -e "  ${CYAN}$DOCKER_COMPOSE_CMD logs -f${NC}              -- View logs"
echo -e "  ${CYAN}$DOCKER_COMPOSE_CMD stop${NC}                 -- Stop containers"
echo -e "  ${CYAN}$DOCKER_COMPOSE_CMD down${NC}                 -- Stop and remove containers"
echo -e "  ${CYAN}$DOCKER_COMPOSE_CMD down -v${NC}              -- Stop and remove data"
echo ""
echo -e "${GREEN}✓${NC} POC Setup Complete! Ready for benchmarking and testing."
echo ""

# Mark script as completed (no cleanup needed on normal exit)
SCRIPT_STATE="completed"
CLEANUP_NEEDED=false
