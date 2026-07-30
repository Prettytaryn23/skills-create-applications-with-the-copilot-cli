### 1. Check Current Versions and Changelog

Follow this safe, reproducible upgrade checklist when upgrading Anthropic packages.

Important: snapshot before upgrade — always capture the current package contents before installing a new version so you can reliably diff and review changes.

Snapshot → Install → Diff → Test → Pin (one-line checklist)
1. Snapshot: capture current node_modules or package tarball
2. Install: update to target package(s) (or use npm pack for dry-run)
3. Diff: compare old vs new package contents (types, dist, package.json)
4. Test: run build and tests
5. Pin: if OK, pin the verified versions and commit

Quick version / metadata commands (copy-paste)
- Show currently installed versions in this project:
  - npm: npm ls @anthropic-ai/sdk @anthropic-ai/claude-agent-sdk --depth=0
- See published/latest versions and peerDependencies:
  - npm view @anthropic-ai/sdk version
  - npm view @anthropic-ai/sdk peerDependencies --json
- Inspect package.json dependency pins:
  - node -p "JSON.stringify(require('./package.json').dependencies || {}, null, 2)"

Recommended automation (script)
- Use scripts/upgrade-anthropic.sh (added in repo) to snapshot, compare, and generate a Markdown report (anthropic-upgrade-report.md).
  - Live (node_modules) mode: runs snapshot → you run npm install → snapshot → diff
  - Pack mode (dry-run): compares current node_modules snapshot to npm pack tarballs without modifying node_modules
- Example usage:
  - Live mode: ./scripts/upgrade-anthropic.sh
  - Pack mode: ./scripts/upgrade-anthropic.sh --pack-mode --packages "@anthropic-ai/sdk@0.72.1 @anthropic-ai/claude-agent-sdk@0.9.0"

Safe manual snapshot commands (if you prefer manual)
- Create a safe temp dir and copy with preserved paths (POSIX/bash):
  - TMPDIR=$(mktemp -d) && rsync -a --prune-empty-dirs --include='*/' --include='*.d.ts' --include='*.js' --include='package.json' --exclude='*' node_modules/@anthropic-ai/sdk/ "$TMPDIR/sdk_old/"
- Use npm pack for a dry unpacked package to inspect without changing node_modules:
  - mkdir -p /tmp/packtest && cd /tmp/packtest
  - npm pack @anthropic-ai/sdk@<target-version>
  - tar -xzf @anthropic-ai-sdk-*.tgz
  - inspect package/dist, package/types, package.json

What to diff and why
- Focus on:
  - .d.ts/type definition changes (export renames, signature changes)
  - public API surface (removed/renamed exports, parameter changes)
  - package.json changes (peerDependencies, engines, sideEffects)
  - runtime files (if JS code changed in dist/ or lib/)
- Report should list added / removed / changed files and show unified diffs for changed files.

Review checklist (when reading the report)
- Are any exported symbols renamed/removed?
- Are there signature changes requiring code updates?
- Are there new required parameters present?
- Do peerDependencies or Node engine ranges change?
- Any new runtime dependencies that need CI or infra changes?

Testing & pinning
- After reviewing diffs:
  - npm run build
  - npm test (or your project's test command)
- If tests pass and changes are acceptable, pin the tested versions:
  - npm install @anthropic-ai/sdk@<exact-version> --save-exact
  - Commit package.json and package-lock.json changes with a clear message:
    - git add package.json package-lock.json && git commit -m "chore: upgrade @anthropic-ai/sdk to x.y.z (verified)"

CI / PR guidance
- In the PR description include:
  - The anthropic-upgrade-report.md artifact (copy/paste or attach)
  - A short “what I checked” section listing tests run and results
  - Known risks or required follow-ups (peer dep changes, API changes to refactor)
- Add a CI job or step (example) that runs on the PR:
  - npm ci
  - npm run build
  - npm test
- Optionally add an automated verification job that runs the script in --pack-mode for future upgrades.

Example PR checklist (to paste in PR description)
- [ ] Snapshot report attached: anthropic-upgrade-report.md
- [ ] Build succeeds (npm run build)
- [ ] Unit tests pass (npm test)
- [ ] Manual smoke test of affected features completed
- [ ] Package.json pinned to exact version (save-exact)

Tone & rationale
- The script and checklist aim to make upgrades repeatable and safer than fragile cp/basename loops:
  - Use mktemp + trap to avoid leaking tmp dirs
  - Use rsync or npm pack to preserve directory structure
  - Produce a machine- and human-readable Markdown report for reviewers

If you want, I can also:
- Convert the anthropic-upgrade-report.md to a JSON machine summary for CI gating
- Add a small GitHub Actions job that runs the script in --pack-mode for PRs labeled "upgrade"
