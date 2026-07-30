# Dev Container for Copilot CLI Calculator Exercise

This devcontainer sets up a Node-based environment tailored to the Copilot CLI exercises.

What I changed for you
- Pinned the GitHub CLI feature to a stable version in `.devcontainer/devcontainer.json`.
- Added a best-effort setup script `.devcontainer/setup.sh` that attempts to install the GitHub Copilot CLI (`@github/copilot`) using npm. The script is non-fatal and will not stop container creation if installation fails.
- Updated `postCreateCommand` to make the setup script executable and run it automatically on first container creation.

How to rebuild the devcontainer locally
1. Open this repository in Visual Studio Code (with the Remote - Containers / Dev Containers extension installed).
2. Press F1 → "Dev Containers: Rebuild Container" (or use the status bar prompt).
3. Watch the build logs in the Dev Containers output panel.

If you see errors during rebuild
- Copy the build logs (the output in the "Dev Containers" channel) and paste them here — I will help interpret and fix them.
- Common issues:
  - "npm ERR!" while installing global packages: try running the install command manually inside the running container and check permissions.
  - Feature install failures: try changing the pinned `version` in `devcontainer.json` or remove `installDirectlyFromGitHubRelease` if it's not needed.

Notes & recommendations
- For reproducible builds, consider pinning the `mcr.microsoft.com/devcontainers/javascript-node` image to a more specific digest or tag.
- If you prefer the setup script to run on every container start (not just creation), move the call into `postStartCommand` in `devcontainer.json`.

If you'd like, I can also:
- Create a branch + PR instead of committing to main
- Test alternative pinned versions for the `github-cli` feature
- Change `postCreateCommand` to run the setup script with more verbose logging
