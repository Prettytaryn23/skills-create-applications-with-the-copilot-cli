# Dev Container for Copilot CLI Calculator Exercise

This devcontainer sets up a Node-based environment tailored to the Copilot CLI exercises.

What changed in this branch
- Added a hardened, idempotent `.devcontainer/setup.sh` that:
  - Logs to `/tmp/devcontainer-setup.log`.
  - Attempts to install the GitHub Copilot CLI (`@github/copilot`) with retries and fallbacks.
  - Uses a per-user npm prefix fallback and `--unsafe-perm` as needed.
  - Is non-fatal — it won't break the container creation if the install fails.
- `devcontainer.json` includes both `postCreateCommand` (initial run) and `postStartCommand` (runs on every start) to ensure the script runs when appropriate.
- README updated with rebuild and troubleshooting steps.

How to test locally
1. Open this branch in VS Code (Dev Containers extension installed).
2. Rebuild the container (F1 → Dev Containers: Rebuild Container).
3. View logs in: View → Output → select "Dev Containers".
4. After the container is running, check the setup log:
   - cat /tmp/devcontainer-setup.log
   - ls -l .devcontainer/setup.sh
   - copilot --version || echo 'copilot not installed'

If install fails
- Paste the Dev Containers output and the contents of `/tmp/devcontainer-setup.log` here and I will diagnose.
- Common fix for npm permission errors:
  - npm install -g @github/copilot --unsafe-perm=true
  - or use per-user npm prefix (the script attempts this as a fallback).

If you want me to adjust the script (e.g., install via GitHub Releases or use apt), tell me which method you prefer and I’ll modify it.
