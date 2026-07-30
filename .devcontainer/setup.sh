#!/usr/bin/env bash

# .devcontainer/setup.sh — robust, non-fatal setup for devcontainer
LOG=/tmp/devcontainer-setup.log
exec >"${LOG}" 2>&1

# Print to both log and stdout (so Dev Containers log shows it)
tee /dev/stderr <<'EOF'
[devcontainer] Starting setup script
EOF

set +e

echo "[devcontainer] start: $(date -u)"

# Check for node/npm
if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
  echo "[devcontainer] node or npm not found — aborting Copilot CLI install"
  echo "[devcontainer] node: $(command -v node || true)"
  echo "[devcontainer] npm: $(command -v npm || true)"
  echo "[devcontainer] finished (no-op)"
  exit 0
fi

echo "[devcontainer] node: $(node -v), npm: $(npm -v)"

install_copilot() {
  local cmd="$1"
  echo "[devcontainer] trying: $cmd"
  if bash -lc "$cmd"; then
    echo "[devcontainer] copilot installed successfully via: $cmd"
    return 0
  else
    echo "[devcontainer] attempt failed: $cmd"
    return 1
  fi
}

if command -v copilot >/dev/null 2>&1; then
  echo "[devcontainer] copilot already available: $(copilot --version 2>/dev/null || true)"
else
  attempts=0
  max_attempts=3
  while [ $attempts -lt $max_attempts ]; do
    attempts=$((attempts+1))
    echo "[devcontainer] install attempt $attempts/$max_attempts"
    install_copilot "npm install -g @github/copilot" && break
    install_copilot "npm install -g @github/copilot --unsafe-perm=true" && break
    mkdir -p ~/.npm-global
    npm config set prefix ~/.npm-global
    export PATH=~/.npm-global/bin:$PATH
    install_copilot "npm install -g @github/copilot --unsafe-perm=true" && break
    echo "[devcontainer] waiting before retry..."
    sleep 2
  done

  if command -v copilot >/dev/null 2>&1; then
    echo "[devcontainer] copilot now available: $(copilot --version 2>/dev/null || true)"
  else
    echo "[devcontainer] Warning: copilot installation failed after $attempts attempts. See $LOG for details."
    echo "[devcontainer] Manual install inside container: npm install -g @github/copilot"
  fi
fi

# Make project scripts executable
chmod +x .devcontainer/*.sh 2>/dev/null || true

echo "[devcontainer] finished: $(date -u)"
exit 0
