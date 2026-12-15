#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL
#
# Configure and build chiaki-ng (GUI + CLI + tests) on Linux.
#
# Usage:
#   ./scripts/build-linux.sh                 # Release build in ./build
#   BUILD_DIR=build-debug ./scripts/build-linux.sh -DCMAKE_BUILD_TYPE=Debug
#   ./scripts/build-linux.sh --target chiaki  # extra args go to cmake --build
#
# See docs/linux-build.md for the list of system dependencies to install first.

set -euo pipefail

cd "$(dirname "$0")/.."

BUILD_DIR="${BUILD_DIR:-build}"
JOBS="${JOBS:-$(nproc)}"

echo ">> Configuring into ${BUILD_DIR}"
cmake -S . -B "${BUILD_DIR}" -G Ninja -DCMAKE_BUILD_TYPE=Release

echo ">> Building (${JOBS} jobs)"
cmake --build "${BUILD_DIR}" -j"${JOBS}" "$@"

echo ">> Running tests"
ctest --test-dir "${BUILD_DIR}" --output-on-failure || true

echo
echo "Build finished. Binaries:"
echo "  GUI: ${BUILD_DIR}/gui/chiaki"
echo "  CLI: ${BUILD_DIR}/cli/chiaki-cli"
echo "Run the GUI with: ${BUILD_DIR}/gui/chiaki"
echo "Install system-wide with: sudo cmake --install ${BUILD_DIR}"
