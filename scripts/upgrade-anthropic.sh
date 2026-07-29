#!/usr/bin/env bash
# scripts/upgrade-anthropic.sh
# Usage: ./scripts/upgrade-anthropic.sh [--pack-mode] [--packages "@anthropic-ai/sdk@latest @anthropic-ai/claude-agent-sdk@latest"]
#
# - Default mode snapshots node_modules/* for listed packages, runs `npm install` manually, then diffs.
# - --pack-mode fetches package tarballs (npm pack) for the target versions and compares without touching node_modules.
#
# Requires: bash, rsync, find, cmp, npm, tar
set -euo pipefail

PACK_MODE=false
PKGS=("@anthropic-ai/sdk" "@anthropic-ai/claude-agent-sdk")
REPORT_FILE="anthropic-upgrade-report.md"

usage() {
  cat <<EOF
Usage: $0 [--pack-mode] [--packages "<pkg1@ver> <pkg2@ver>"]
Examples:
  $0
  $0 --pack-mode --packages "@anthropic-ai/sdk@0.72.1 @anthropic-ai/claude-agent-sdk@0.9.0"
EOF
  exit 1
}

# parse args
while [[ ${#} -gt 0 ]]; do
  case "$1" in
    --pack-mode) PACK_MODE=true; shift ;;
    --packages) shift; IFS=' ' read -r -a PKGS <<< "$1"; shift ;;
    -h|--help) usage ;;
    *) echo "Unknown arg: $1"; usage ;;
  esac
done

TMPDIR="$(mktemp -d)"
cleanup() { rm -rf -- "$TMPDIR"; }
trap cleanup EXIT

echo "Temporary workdir: $TMPDIR"
echo "Packages: ${PKGS[*]}"
echo "Pack mode: $PACK_MODE"
echo

mkdir -p "$TMPDIR/snapshot_old" "$TMPDIR/snapshot_new"

snapshot_from_node_modules() {
  local pkg="$1" dest="$2"
  local pkg_path="node_modules/${pkg}"
  if [[ -d "$pkg_path" ]]; then
    mkdir -p "$TMPDIR/snapshot_old/$dest"
    # copy only files we care about (types, lib, dist) but preserve tree
    rsync -a --prune-empty-dirs --exclude='node_modules' --include='*/' \
      --include='*.d.ts' --include='*.js' --include='package.json' --exclude='*' \
      "$pkg_path/" "$TMPDIR/snapshot_old/$dest/"
  else
    echo "Warning: $pkg_path not found. Skipping snapshot_from_node_modules for $pkg"
  fi
}

pack_and_extract() {
  # $1 is package@version or package
  local target="$1"
  local dest="$2"
  pushd "$TMPDIR" >/dev/null
  echo "Packing $target ..."
  if ! TARFILE="$(npm pack --ignore-scripts --silent "$target" 2>/dev/null)"; then
    echo "npm pack failed for $target"
    popd >/dev/null
    return 1
  fi
  mkdir -p "$TMPDIR/pack_extract/$dest"
  tar -xzf "$TARFILE" -C "$TMPDIR/pack_extract/$dest"
  # npm pack contents live under package/...
  rsync -a --prune-empty-dirs --exclude='node_modules' --include='*/' \
    --include='*.d.ts' --include='*.js' --include='package.json' --exclude='*' \
    "$TMPDIR/pack_extract/$dest/package/" "$TMPDIR/snapshot_new/$dest/"
  popd >/dev/null
}

snapshot_from_node_modules_to_new() {
  # snapshot the current node_modules copy into snapshot_new (used when not in pack mode)
  local pkg="$1" dest="$2"
  local pkg_path="node_modules/${pkg}"
  if [[ -d "$pkg_path" ]]; then
    mkdir -p "$TMPDIR/snapshot_new/$dest"
    rsync -a --prune-empty-dirs --exclude='node_modules' --include='*/' \
      --include='*.d.ts' --include='*.js' --include='package.json' --exclude='*' \
      "$pkg_path/" "$TMPDIR/snapshot_new/$dest/"
  else
    echo "Warning: $pkg_path not found. Skipping snapshot_from_node_modules_to_new for $pkg"
  fi
}

compare_dirs() {
  local olddir="$1" newdir="$2" prefix="$3"
  echo "Comparing $prefix"
  echo "## Diff summary: $prefix" >> "$REPORT_FILE"
  echo "" >> "$REPORT_FILE"

  declare -a ADDED=()
  declare -a REMOVED=()
  declare -a CHANGED=()

  # find files in newdir
  if [[ -d "$newdir" ]]; then
    while IFS= read -r -d '' f; do
      rel="${f#$newdir/}"
      if [[ -f "$olddir/$rel" ]]; then
        if ! cmp -s "$olddir/$rel" "$f"; then
          CHANGED+=("$rel")
        fi
      else
        ADDED+=("$rel")
      fi
    done < <(find "$newdir" -type f -print0)
  fi

  # find removed files (in olddir but not in newdir)
  if [[ -d "$olddir" ]]; then
    while IFS= read -r -d '' f; do
      rel="${f#$olddir/}"
      if [[ ! -f "$newdir/$rel" ]]; then
        REMOVED+=("$rel")
      fi
    done < <(find "$olddir" -type f -print0)
  fi

  if (( ${#ADDED[@]} == 0 && ${#REMOVED[@]} == 0 && ${#CHANGED[@]} == 0 )); then
    echo "- No file-level changes detected for $prefix" | tee -a "$REPORT_FILE"
    echo "" >> "$REPORT_FILE"
    return
  fi

  if (( ${#ADDED[@]} > 0 )); then
    echo "### Added files" | tee -a "$REPORT_FILE"
    for x in "${ADDED[@]}"; do echo "- $x" | tee -a "$REPORT_FILE"; done
    echo "" >> "$REPORT_FILE"
  fi

  if (( ${#REMOVED[@]} > 0 )); then
    echo "### Removed files" | tee -a "$REPORT_FILE"
    for x in "${REMOVED[@]}"; do echo "- $x" | tee -a "$REPORT_FILE"; done
    echo "" >> "$REPORT_FILE"
  fi

  if (( ${#CHANGED[@]} > 0 )); then
    echo "### Changed files (showing unified diff below)" | tee -a "$REPORT_FILE"
    echo "" >> "$REPORT_FILE"
    for x in "${CHANGED[@]}"; do
      echo "---- DIFF: $x ----" | tee -a "$REPORT_FILE"
      echo '```diff' >> "$REPORT_FILE"
      diff -u --label "old/$x" --label "new/$x" "$olddir/$x" "$newdir/$x" | sed 's/^/    /' >> "$REPORT_FILE" || true
      echo '```' >> "$REPORT_FILE"
      echo "" >> "$REPORT_FILE"
    done
  fi
}

# Start fresh report
echo "# Anthropic upgrade report" > "$REPORT_FILE"
echo "Generated: $(date -u)" >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"

# Snapshot "old" from node_modules (current installed)
for pkg in "${PKGS[@]}"; do
  # dest directory name safe
  dest="$(echo "$pkg" | tr '/@' '__')"
  snapshot_from_node_modules "$pkg" "$dest"
done

if $PACK_MODE; then
  echo "Running in pack mode. Will compare npm pack tarballs for specified package@versions."
  # pack target versions into snapshot_new
  for pkg in "${PKGS[@]}"; do
    dest="$(echo "$pkg" | tr '/@' '__')"
    pack_and_extract "$pkg" "$dest"
  done
else
  echo "Not in pack mode. Please run your npm install command (or update package.json) now."
  echo "Recommended: run 'npm install <package@version>' or update package.json and run 'npm ci'."
  echo "When finished, press ENTER to continue and snapshot the new node_modules contents."
  read -r -p "Press ENTER to continue after install (or Ctrl-C to abort)"
  for pkg in "${PKGS[@]}"; do
    dest="$(echo "$pkg" | tr '/@' '__')"
    snapshot_from_node_modules_to_new "$pkg" "$dest"
  done
fi

# compare each package subtree
for pkg in "${PKGS[@]}"; do
  dest="$(echo "$pkg" | tr '/@' '__')"
  compare_dirs "$TMPDIR/snapshot_old/$dest" "$TMPDIR/snapshot_new/$dest" "$pkg"
done

echo ""
echo "Report written to: $REPORT_FILE"
echo "You can open $REPORT_FILE to review added/removed/changed files and diffs."
echo "If you'd like a pre-check to see current vs latest versions, run:"
echo "  npm ls ${PKGS[*]} --depth=0"
echo "  npm view ${PKGS[0]} version && npm view ${PKGS[0]} peerDependencies --json"
echo ""
echo "Suggested next steps:"
echo " - Manually review $REPORT_FILE and check for breaking changes (signature changes, removed exports)."
echo " - Run full build and tests: npm run build && npm test"
echo " - Commit version pins and changelog notes as appropriate."
exit 0
