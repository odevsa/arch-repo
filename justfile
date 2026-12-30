set shell := ["bash", "-euo", "pipefail", "-c"]
set positional-arguments

# Show available recipes
default:
    @just --list

# Show help
help:
    @just --list

# Create a package from a GitHub repository: `just new <name> <owner/repo>`
new name repo:
    @scripts/new "$@"

# Check repository conventions: `just lint [package...]`
lint *packages:
    @scripts/check lint "$@"

# Check PKGBUILD security without executing it: `just audit [package...]`
audit *packages:
    @scripts/check audit "$@"

# Lint and audit: `just check [package...]`
check *packages:
    @scripts/check all "$@"

# Run the tests of the scripts
test:
    @tests/run

# Build all packages, or specific ones: `just build [package...]`
build *packages:
    @scripts/build "$@"

# Update, build, and install package locally: `just install <package>`
install package="":
    @scripts/install "$@"

# Update all packages versions, or specific ones: `just update [package...]`
update *packages:
    @scripts/update "$@"

# Recalculate sha256sums after changing sources: `just rehash <package>`
rehash package:
    @scripts/rehash "$@"

# Suggest depends=() for a .deb, tarball or built package: `just deps <file>`
deps file:
    @scripts/deps "$@"

# Update repo database
database:
    @scripts/database

# Remove built packages, build directories and cached downloads
clean:
    rm -rf ./public ./.cache

# Show version or package version: `just version [package]`
version package="":
    #!/usr/bin/env bash
    set -euo pipefail
    source lib/common.sh
    if [ -n "${1:-}" ]; then
        require_package "$1"
        sed -n 's/^pkgver=//p' "packages/$1/PKGBUILD" | tr -d "\"'"
    else
        git describe --tags --always 2>/dev/null || echo "1.0.0"
    fi
