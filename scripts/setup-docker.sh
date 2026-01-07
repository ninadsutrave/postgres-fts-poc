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
# ============================================================================

set -e  # Exit on error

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

install_docker_macos() {
    print_step "Installing Docker Desktop for macOS..."
    if command -v brew &> /dev/null; then
        brew install --cask docker
        print_success "Docker Desktop installed! Please start Docker Desktop from Applications."
        echo ""
        echo "After Docker Desktop starts, run this script again."
        exit 0
    else
        print_error "Homebrew not found. Please install Docker Desktop manually:"
        echo "  https://docs.docker.com/desktop/install/mac-install/"
        exit 1
    fi
}

install_docker_linux() {
    print_step "Installing Docker for Linux..."
    
    # Detect Linux distribution
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
    else
        print_error "Cannot detect Linux distribution"
        exit 1
    fi
    
    case "$OS" in
        ubuntu|debian)
            sudo apt-get update
            sudo apt-get install -y ca-certificates curl gnupg
            sudo install -m 0755 -d /etc/apt/keyrings
            curl -fsSL https://download.docker.com/linux/$OS/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
            sudo chmod a+r /etc/apt/keyrings/docker.gpg
            
            echo \
              "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$OS \
              $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
              sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
            
            sudo apt-get update
            sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
            
            sudo usermod -aG docker $USER
            print_success "Docker installed! Please log out and log back in, then run this script again."
            exit 0
            ;;
        *)
            print_error "Unsupported Linux distribution: $OS"
            echo "Please install Docker manually: https://docs.docker.com/engine/install/"
            exit 1
            ;;
    esac
}

# ============================================================================
# Step 1: Check Docker Installation
# ============================================================================

print_header "PostgreSQL Full-Text Search POC (Docker)"

print_step "Checking Docker installation..."

if ! command -v docker &> /dev/null; then
    print_error "Docker is not installed!"
    echo ""
    # Check if running in non-interactive mode
    if [ -t 0 ]; then
        read -p "Would you like to install Docker now? (y/n) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
        case "$(uname -s)" in
            Darwin*)
                install_docker_macos
                ;;
            Linux*)
                install_docker_linux
                ;;
            *)
                print_error "Unsupported operating system"
                echo "Please install Docker manually: https://docs.docker.com/get-docker/"
                exit 1
                ;;
        esac
        else
            echo "Please install Docker manually: https://docs.docker.com/get-docker/"
            exit 1
        fi
    else
        print_error "Running in non-interactive mode. Cannot prompt for Docker installation."
        echo "Please install Docker manually: https://docs.docker.com/get-docker/"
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

# Check for docker-compose
if ! docker compose version &> /dev/null; then
    print_error "Docker Compose is not available!"
    echo "Please install Docker Compose: https://docs.docker.com/compose/install/"
    exit 1
fi

print_success "Docker Compose is available"

# ============================================================================
# Step 2: Start Docker Containers
# ============================================================================

print_step "Starting PostgreSQL container..."

# Stop and remove existing container if it exists
docker stop $CONTAINER_NAME 2>/dev/null || true
docker rm $CONTAINER_NAME 2>/dev/null || true

# Start containers using docker-compose
docker compose up -d

print_success "PostgreSQL container started"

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

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Copy migration file into container and execute it
docker cp "$PROJECT_ROOT/sql/migration.sql" $CONTAINER_NAME:/tmp/migration.sql
docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -v ON_ERROR_STOP=1 -f /tmp/migration.sql

print_success "Schema created and 10,000 products inserted!"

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
    
    printf "  %-25s | %6s results | %s%7.1f ms%s | %s\n" \
        "$query" "$count" "$time_color" "$time_ms" "$NC" "$match_type"
}

echo ""
echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}  Search Term               Results      Time         Match Type${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"

for query in "${queries[@]}"; do
    # Run query and capture timing
    result=$(docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -t -A << EOSQL 2>&1
\timing on
SELECT COUNT(*), match_type FROM search_products_poc('$query', 20) GROUP BY match_type ORDER BY COUNT(*) DESC LIMIT 1;
EOSQL
)
    
    # Extract count and timing
    count=$(echo "$result" | head -1 | cut -d'|' -f1)
    match_type=$(echo "$result" | head -1 | cut -d'|' -f2 | tr -d ' ')
    time_line=$(echo "$result" | grep "Time:")
    time_ms=$(extract_ms "$time_line")
    
    print_benchmark_row "$query" "$count" "$time_ms" "$match_type"
done

echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"
echo ""

# ============================================================================
# Step 6: Display Sample Results
# ============================================================================

print_header "Sample Search Results"

# Copy test queries file into container and execute it
docker cp "$PROJECT_ROOT/sql/test-queries.sql" $CONTAINER_NAME:/tmp/test-queries.sql
docker exec $CONTAINER_NAME psql -U postgres -d $DB_NAME -f /tmp/test-queries.sql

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
echo -e "  ${CYAN}docker-compose ps${NC}                    -- View container status"
echo -e "  ${CYAN}docker-compose logs -f${NC}              -- View logs"
echo -e "  ${CYAN}docker-compose stop${NC}                 -- Stop containers"
echo -e "  ${CYAN}docker-compose down${NC}                 -- Stop and remove containers"
echo -e "  ${CYAN}docker-compose down -v${NC}              -- Stop and remove data"
echo ""
echo -e "${GREEN}✓${NC} POC Setup Complete! Ready for benchmarking and testing."
echo ""

