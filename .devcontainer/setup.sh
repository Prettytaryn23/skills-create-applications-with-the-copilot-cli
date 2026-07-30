#!/usr/bin/env bash

# Devcontainer setup script - non-fatal, best-effort installs and checks.
# This script is run during postCreateCommand (once when the container is created).

set +e

echo "[devcontainer] Running .devcontainer/setup.sh"

# Check for copilot CLI
if command -v copilot >/dev/null 2>&1; then
  echo "[devcontainer] GitHub Copilot CLI already installed: $(copilot --version 2>/dev/null || true)"
else
  echo "[devcontainer] Installing GitHub Copilot CLI (@github/copilot) via npm..."
  if npm install -g @github/copilot; then
    echo "[devcontainer] Copilot CLI installed successfully."
  else
    echo "[devcontainer] Warning: automatic installation of Copilot CLI failed."
    echo "[devcontainer] You can install it manually inside the container: npm install -g @github/copilot"
  fi
fi

# Make sure any project-specific scripts are executable (no-op if none exist)
chmod +x .devcontainer/*.sh 2>/dev/null || true

echo "[devcontainer] Setup script finished."

exit 0
