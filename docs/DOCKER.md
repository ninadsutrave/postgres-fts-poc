# 🐳 Docker Setup Guide

## Quick Start (Recommended)

```bash
# One-command setup (prompts to install Docker if missing)
../scripts/setup-docker.sh
```

This script will:
- ✅ Check for Docker/Docker Compose
- ✅ **If Docker is missing:** Prompts you to install it (macOS/Ubuntu/Debian only)
  - Requires user confirmation (y/n)
  - After installation, you'll need to start Docker and run the script again
- ✅ Start PostgreSQL container
- ✅ Create database with 10,000 products
- ✅ Build indexes and run benchmarks
- ✅ Display results

**Note:** Docker installation requires:
- **macOS:** Homebrew must be installed
- **Linux:** Ubuntu/Debian only, requires sudo access
- **User confirmation:** Interactive prompt (won't work in CI/CD)

**Total time:** ~2 minutes (after Docker is installed and running)

## Manual Docker Commands

### Basic Operations

```bash
# Start PostgreSQL container
docker-compose up -d

# Check container status
docker ps

# View logs
docker-compose logs -f postgres

# Stop containers
docker-compose down

# Stop and remove all data (fresh start)
docker-compose down -v
```

### Connecting to Database

```bash
# Connect with psql
docker exec -it postgres-search-poc psql -U postgres -d search_poc

# Run SQL file
docker exec -it postgres-search-poc psql -U postgres -d search_poc -f /path/to/file.sql
```

### Running Example Queries

```bash
# Basic search examples
docker exec -it postgres-search-poc psql -U postgres -d search_poc <<EOF
SELECT * FROM search_products_poc('Cricket World Cup', 10);
SELECT * FROM search_products_poc('Football', 10);
SELECT * FROM search_products_poc('creket', 10);  -- typo!
EOF
```

### Performance Monitoring

```bash
# Check database stats
docker exec -it postgres-search-poc psql -U postgres -d search_poc -c "
SELECT 
    COUNT(*) as total_products,
    pg_size_pretty(pg_database_size('search_poc')) as database_size
FROM products;
"

# Check cache hit rate
docker exec -it postgres-search-poc psql -U postgres -d search_poc -c "
SELECT 
    relname,
    heap_blks_hit * 100 / NULLIF(heap_blks_hit + heap_blks_read, 0) as cache_hit_pct
FROM pg_statio_user_tables
WHERE relname = 'product_search_mv';
"
```

### With pgAdmin (Optional)

```bash
# Start with pgAdmin UI
docker-compose --profile with-ui up -d

# Access pgAdmin:
# URL: http://localhost:8080
# Email: admin@example.com
# Password: admin

# Add PostgreSQL server in pgAdmin:
# Host: postgres
# Port: 5432
# Database: search_poc
# Username: postgres
# Password: postgres
```

## PostgreSQL Configuration

### Base Image
- PostgreSQL 15 Alpine (official image)
- Lightweight (~50MB compressed)

### Optimized Settings (via docker-compose.yml)
- `work_mem = 50MB` (faster sorting)
- `shared_buffers = 256MB` (more RAM cache)
- `max_connections = 100`

### Extensions (installed automatically by setup-docker.sh)
- `pg_trgm` - Trigram matching for fuzzy search
- `pg_prewarm` - Cache pre-warming

**Note:** Docker itself must be installed first. The script can help install Docker (with user confirmation) on macOS/Ubuntu/Debian.

## Docker Compose Features

### Services

1. **postgres**
   - PostgreSQL 15 Alpine (official image)
   - Port: 5432
   - Setup handled by `setup-docker.sh`

2. **pgadmin** (optional)
   - Web-based PostgreSQL GUI
   - Port: 8080
   - Only starts with `--profile with-ui`

### Volumes

- `postgres_data` - Persistent database storage
- Survives container restarts
- Remove with `docker-compose down -v`

### Health Checks

Container automatically checks if PostgreSQL is ready:
- Every 10 seconds
- 5 retries before marking unhealthy
- Useful for dependent services

## Troubleshooting

### Port 5432 Already in Use

```bash
# Check what's using port 5432
lsof -i :5432

# Option 1: Stop local PostgreSQL
brew services stop postgresql  # macOS
sudo systemctl stop postgresql  # Linux

# Option 2: Use different port
# Edit docker-compose.yml: "5433:5432"
# Then connect: psql -h localhost -p 5433 -U postgres -d search_poc
```

### Container Won't Start

```bash
# Check logs
docker-compose logs postgres

# Common issues:
# 1. Port conflict (see above)
# 2. Not enough memory (increase Docker Desktop RAM)
# 3. Disk space full (clean up: docker system prune)
```

### Database Setup Taking Too Long

The initial setup creates 10,000 products and indexes:
- Expected time: 30-60 seconds
- Watch progress: `docker-compose logs -f postgres`
- Look for: "Setup complete!" message

### Reset Database

```bash
# Complete reset
docker-compose down -v  # Remove volumes
docker-compose up -d    # Fresh start
```

## Performance Tips

### Increase Shared Memory

Edit `docker-compose.yml`:

```yaml
environment:
  POSTGRES_SHARED_BUFFERS: 512MB  # Increase for better caching
```

### Enable More Connections

```yaml
command:
  - postgres
  - -c
  - max_connections=200  # Increase if needed
```

### Mount Volume for Faster I/O

For production, use a volume with better I/O:

```yaml
volumes:
  postgres_data:
    driver: local
    driver_opts:
      type: 'none'
      o: 'bind'
      device: '/path/to/fast/ssd'
```

## Next Steps

1. ✅ Container running
2. ✅ Database created with 10K products
3. 🎯 Try the example queries in the [README](../README.md)
4. 🎨 Customize the search function
5. 🚀 Deploy to production (see deployment guide)

## Useful Links

- [PostgreSQL Docker Image](https://hub.docker.com/_/postgres)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [PostgreSQL Configuration](https://www.postgresql.org/docs/current/runtime-config.html)

