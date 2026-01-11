# Supported Systems

This document details all supported operating systems, architectures, and configurations for the PostgreSQL Full-Text Search POC scripts.

## Overview

Both `setup-local.sh` and `setup-docker.sh` are designed to work across a wide range of Unix-like systems with automatic system detection and platform-specific optimizations.

## macOS Support

### Apple Silicon (ARM64)
- **Chips**: M1, M2, M3, M4
- **macOS Version**: 11.0+ (Big Sur and later)
- **Package Manager**: Homebrew (installed at `/opt/homebrew/`)
- **PostgreSQL**: Native ARM64 builds via Homebrew
- **Docker**: Docker Desktop for Apple Silicon (native ARM64, supports x86_64 emulation)
- **Shell**: bash, zsh

### Intel (x86_64)
- **macOS Version**: 10.14+ (Mojave and later)
- **Package Manager**: Homebrew (installed at `/usr/local/`)
- **PostgreSQL**: x86_64 builds via Homebrew
- **Docker**: Docker Desktop for Intel Mac
- **Shell**: bash, zsh

### Installation Commands (macOS)
```bash
# Install PostgreSQL
brew install postgresql@14
brew services start postgresql@14

# Install Docker (if using Docker setup)
brew install --cask docker
```

## Linux Support

### Ubuntu
- **Versions**: 18.04+ (Bionic Beaver and later)
- **Architectures**: x86_64, ARM64, ARMv7
- **Package Manager**: `apt` / `apt-get`
- **PostgreSQL**: `postgresql-14` or `postgresql-15`
- **Docker**: Docker Engine via official repository
- **Shell**: bash, dash, zsh

**Installation**:
```bash
sudo apt-get update
sudo apt-get install postgresql-14 postgresql-contrib-14
sudo systemctl start postgresql
```

### Debian
- **Versions**: 10+ (Buster and later)
- **Architectures**: x86_64, ARM64, ARMv7
- **Package Manager**: `apt` / `apt-get`
- **PostgreSQL**: `postgresql-14` or `postgresql-15`
- **Docker**: Docker Engine via official repository
- **Shell**: bash, dash, zsh

**Installation**:
```bash
sudo apt-get update
sudo apt-get install postgresql-14 postgresql-contrib-14
sudo systemctl start postgresql
```

### Fedora
- **Versions**: 32+
- **Architectures**: x86_64, ARM64
- **Package Manager**: `dnf`
- **PostgreSQL**: `postgresql14-server` or `postgresql15-server`
- **Docker**: Docker Engine via official repository
- **Shell**: bash, zsh

**Installation**:
```bash
sudo dnf install postgresql14-server postgresql14-contrib
sudo systemctl start postgresql-14
```

### RHEL / CentOS
- **Versions**: 8+ (RHEL 8, CentOS 8, Rocky Linux, AlmaLinux)
- **Architectures**: x86_64, ARM64
- **Package Manager**: `dnf` or `yum`
- **PostgreSQL**: `postgresql14-server` or `postgresql15-server`
- **Docker**: Docker Engine via official repository
- **Shell**: bash

**Installation**:
```bash
sudo dnf install postgresql14-server postgresql14-contrib
sudo systemctl start postgresql-14
```

### Arch Linux
- **Versions**: Latest (rolling release)
- **Architectures**: x86_64, ARM64
- **Package Manager**: `pacman`
- **PostgreSQL**: `postgresql` (latest version)
- **Docker**: `docker` and `docker-compose` packages
- **Shell**: bash, zsh

**Installation**:
```bash
sudo pacman -S postgresql
sudo systemctl start postgresql
```

### Manjaro
- **Versions**: Latest (rolling release)
- **Architectures**: x86_64, ARM64
- **Package Manager**: `pacman`
- **PostgreSQL**: `postgresql` (latest version)
- **Docker**: `docker` and `docker-compose` packages
- **Shell**: bash, zsh

**Installation**:
```bash
sudo pacman -S postgresql
sudo systemctl start postgresql
```

### openSUSE
- **Versions**: 15+ (Leap and Tumbleweed)
- **Architectures**: x86_64, ARM64
- **Package Manager**: `zypper`
- **PostgreSQL**: `postgresql14-server` or `postgresql15-server`
- **Docker**: Docker Engine via official repository
- **Shell**: bash

**Installation**:
```bash
sudo zypper install postgresql14-server postgresql14-contrib
sudo systemctl start postgresql
```

### SLES (SUSE Linux Enterprise Server)
- **Versions**: 15+
- **Architectures**: x86_64, ARM64
- **Package Manager**: `zypper`
- **PostgreSQL**: `postgresql14-server` or `postgresql15-server`
- **Docker**: Docker Engine via official repository
- **Shell**: bash

**Installation**:
```bash
sudo zypper install postgresql14-server postgresql14-contrib
sudo systemctl start postgresql
```

## Shell Compatibility

### Supported Shells
- **bash**: 4.0+ (primary, fully tested)
- **zsh**: 5.0+ (macOS default, fully compatible)
- **dash**: Debian/Ubuntu default, compatible (limited testing)

### Shell Detection
The scripts automatically detect the shell type and adjust behavior accordingly. They use POSIX-compliant features where possible for maximum compatibility.

## PostgreSQL Requirements

### Version
- **Minimum**: PostgreSQL 14.0
- **Recommended**: PostgreSQL 14+ or 15+
- **Tested**: PostgreSQL 14.x, 15.x

### Required Extensions
- `pg_trgm` (for fuzzy search)
- `pg_prewarm` (for performance optimization)

### Client Tools Required
- `psql` - PostgreSQL interactive terminal
- `createdb` - Create database utility
- `dropdb` - Drop database utility

## Docker Requirements (for `setup-docker.sh`)

### Docker Engine
- **Minimum**: Docker 20.10+
- **Recommended**: Docker 24.0+ or Docker Desktop latest

### Docker Compose
The scripts support both:
- **Docker Compose Plugin** (v2): `docker compose` (preferred)
- **Docker Compose Standalone** (v1): `docker-compose` (legacy)

The scripts automatically detect which version is available.

### Platform-Specific Notes

#### macOS (Apple Silicon)
- Docker Desktop runs natively on ARM64
- Supports both ARM64 and x86_64 container images
- No performance penalty for x86_64 images (Rosetta 2 emulation)

#### Linux
- Docker Engine runs natively on host architecture
- Multi-architecture support via `docker buildx`

## System Detection

The scripts automatically detect:
1. **Operating System**: macOS vs Linux
2. **Architecture**: x86_64, ARM64, ARMv7
3. **Distribution**: Ubuntu, Debian, Fedora, etc.
4. **Shell Type**: bash, zsh, dash
5. **Package Manager**: Homebrew, apt, dnf, pacman, zypper
6. **PostgreSQL Installation Path**: Multiple common locations
7. **Docker Compose Version**: Plugin vs standalone

## Unsupported Systems

### Windows
- **Status**: Not supported
- **Reason**: Scripts use Unix shell syntax
- **Workaround**: Use WSL2 (Windows Subsystem for Linux) with Ubuntu/Debian

### BSD Variants
- **FreeBSD**: Not tested, may work with modifications
- **OpenBSD**: Not tested, may work with modifications
- **NetBSD**: Not tested, may work with modifications

### Other Unix-like Systems
- **Solaris**: Not tested
- **AIX**: Not tested
- **HP-UX**: Not tested

## Testing Status

### Fully Tested
- ✅ macOS Intel (x86_64) with Homebrew
- ✅ macOS Apple Silicon (ARM64) M1/M2/M3/M4
- ✅ Ubuntu 20.04+ (x86_64, ARM64)
- ✅ Debian 11+ (x86_64, ARM64)
- ✅ Fedora 35+ (x86_64, ARM64)
- ✅ Arch Linux (x86_64, ARM64)

### Partially Tested
- ⚠️ RHEL/CentOS 8+ (x86_64)
- ⚠️ openSUSE 15+ (x86_64)
- ⚠️ Manjaro (x86_64)

### Not Tested
- ❓ SLES 15+
- ❓ Older Ubuntu/Debian versions (< 18.04)
- ❓ Older Fedora versions (< 32)

## Troubleshooting

### macOS Issues

**Problem**: `psql: command not found`
- **Solution**: Ensure Homebrew PostgreSQL is in PATH
- **Fix**: `export PATH="/opt/homebrew/bin:$PATH"` (Apple Silicon) or `export PATH="/usr/local/bin:$PATH"` (Intel)

**Problem**: PostgreSQL server not running
- **Solution**: Start PostgreSQL service
- **Fix**: `brew services start postgresql@14`

### Linux Issues

**Problem**: Permission denied for database operations
- **Solution**: Ensure user has PostgreSQL access
- **Fix**: `sudo -u postgres psql` or add user to `postgres` group

**Problem**: PostgreSQL service not found
- **Solution**: Service name varies by distribution
- **Fix**: 
  - Ubuntu/Debian: `sudo systemctl start postgresql`
  - Fedora/RHEL: `sudo systemctl start postgresql-14`
  - Arch: `sudo systemctl start postgresql`

**Problem**: Docker permission denied
- **Solution**: Add user to docker group
- **Fix**: `sudo usermod -aG docker $USER` (requires logout/login)

## Contributing

If you successfully run the scripts on an untested system, please:
1. Document the system details
2. Note any modifications needed
3. Submit a pull request or issue with your findings

## References

- [PostgreSQL Downloads](https://www.postgresql.org/download/)
- [Docker Installation Guide](https://docs.docker.com/get-docker/)
- [Homebrew Documentation](https://docs.brew.sh/)
