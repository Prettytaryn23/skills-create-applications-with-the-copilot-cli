#!/usr/bin/env bash
# scripts/upgrade-anthropic-auto.sh
# Non-interactive upgrade: snapshot -> npm install <pkgs> -> diff -> report
# Usage: ./scripts/upgrade-anthropic-auto.sh @anthropic-ai/sdk@latest @anthropic-ai/claude-agent-sdk@latest

set -euo pipefail

if ! command -v rsync >/dev/null 2>&1; then
  echo "rsync is required. Install it and try again." >&2
  exit 1
fi

PKGS=("@anthropic-ai/sdk" "@anthropic-ai/claude-agent-sdk")
if [[ $# -gt 0 ]]; then
  PKGS=("$@")
fi

TMPDIR=$(mktemp -d)
REPORT="$PWD/anthropic-upgrade-auto-report.md"
cleanup() { rm -rf -- "$TMPDIR"; }
trap cleanup EXIT

echo "Temporary workdir: $TMPDIR"
echo "Report: $REPORT"

echo "# Anthropic automated upgrade report" > "$REPORT"
echo "Generated: $(date -u)" >> "$REPORT"
echo "" >> "$REPORT"

snapshot_old() {
  local pkg dest pkg_path
  for pkg in "${PKGS[@]}"; do
    dest=$(echo "$pkg" | tr '/@' '__')
    pkg_path="node_modules/$pkg"
    if [[ -d "$pkg_path" ]]; then
      mkdir -p "$TMPDIR/snap_old/$dest"
      rsync -a --prune-empty-dirs --exclude='node_modules' --include='*/' \
        --include='*.d.ts' --include='*.js' --include='package.json' --exclude='*' \
        "$pkg_path/" "$TMPDIR/snap_old/$dest/"
    else
      echo "Warning: $pkg_path not found; continuing."
    fi
  done
}

snapshot_new() {
  local pkg dest pkg_path
  for pkg in "${PKGS[@]}"; do
    dest=$(echo "$pkg" | tr '/@' '__')
    pkg_path="node_modules/$pkg"
    if [[ -d "$pkg_path" ]]; then
      mkdir -p "$TMPDIR/snap_new/$dest"
      rsync -a --prune-empty-dirs --exclude='node_modules' --include='*/' \
        --include='*.d.ts' --include='*.js' --include='package.json' --exclude='*' \
        "$pkg_path/" "$TMPDIR/snap_new/$dest/"
    else
      echo "Warning: $pkg_path not found after install; continuing."
    fi
  done
}

compare_and_report() {
  local pkg dest olddir newdir
  for pkg in "${PKGS[@]}"; do
    dest=$(echo "$pkg" | tr '/@' '__')
    olddir="$TMPDIR/snap_old/$dest"
    newdir="$TMPDIR/snap_new/$dest"

    echo "## Diff summary for $pkg" >> "$REPORT"
    echo "" >> "$REPORT"

    if [[ ! -d "$olddir" && ! -d "$newdir" ]]; then
      echo "- No files found for $pkg (old and new missing)" | tee -a "$REPORT"
      echo "" >> "$REPORT"
      continue
    fi

    # build lists
    mapfile -t ADDED < <( [[ -d "$newdir" ]] && find "$newdir" -type f -print | sed "s|$newdir/||" || true )
    mapfile -t OLD < <( [[ -d "$olddir" ]] && find "$olddir" -type f -print | sed "s|$olddir/||" || true )

    declare -A seen
    for f in "${OLD[@]}"; do seen["$f"]=1; done

    ADDED_FILES=()
    CHANGED_FILES=()
    REMOVED_FILES=()

    # added or changed
    if [[ -d "$newdir" ]]; then
      while IFS= read -r -d $'\0' f; do
        rel="${f#$newdir/}"
        if [[ -f "$olddir/$rel" ]]; then
          if ! cmp -s "$olddir/$rel" "$f"; then
            CHANGED_FILES+=("$rel")
          fi
          unset "seen[$rel]"
        else
          ADDED_FILES+=("$rel")
        fi
      done < <(find "$newdir" -type f -print0)
    fi

    # remaining in seen are removed
    for k in "${!seen[@]}"; do
      REMOVED_FILES+=("$k")
    done

    if (( ${#ADDED_FILES[@]} == 0 && ${#REMOVED_FILES[@]} == 0 && ${#CHANGED_FILES[@]} == 0 )); then
      echo "- No file-level changes detected for $pkg" | tee -a "$REPORT"
      echo "" >> "$REPORT"
      continue
    fi

    if (( ${#ADDED_FILES[@]} > 0 )); then
      echo "### Added files" | tee -a "$REPORT"
      for x in "${ADDED_FILES[@]}"; do echo "- $x" | tee -a "$REPORT"; done
      echo "" >> "$REPORT"
    fi

    if (( ${#REMOVED_FILES[@]} > 0 )); then
      echo "### Removed files" | tee -a "$REPORT"
      for x in "${REMOVED_FILES[@]}"; do echo "- $x" | tee -a "$REPORT"; done
      echo "" >> "$REPORT"
    fi

    if (( ${#CHANGED_FILES[@]} > 0 )); then
      echo "### Changed files (unified diffs below)" | tee -a "$REPORT"
      echo "" >> "$REPORT"
      for x in "${CHANGED_FILES[@]}"; do
        echo "---- DIFF: $x ----" | tee -a "$REPORT"
        echo '```diff' >> "$REPORT"
        if [[ -f "$olddir/$x" && -f "$newdir/$x" ]]; then
          diff -u --label "old/$x" --label "new/$x" "$olddir/$x" "$newdir/$x" | sed 's/^/    /' >> "$REPORT" || true
        else
          echo "    (file missing in one side)" >> "$REPORT"
        fi
        echo '```' >> "$REPORT"
        echo "" >> "$REPORT"
      done
    fi

  done
}

# Run
snapshot_old

echo "Installing packages: ${PKGS[*]}"
# Use --save-exact to pin installed versions
npm install --no-audit --no-fund --save-exact "${PKGS[@]}"

snapshot_new

compare_and_report

echo "Report written to $REPORT"

echo
echo "Quick checks:"
for pkg in "${PKGS[@]}"; do echo "- Installed: $(npm ls --depth=0 "$pkg" 2>/dev/null | sed -n '1,2p')"; done

exit 0
