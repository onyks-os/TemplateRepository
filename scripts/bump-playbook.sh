#!/usr/bin/env bash
#
# bump-playbook.sh — pin the dev-playbook plugin to another release.
#
#   scripts/bump-playbook.sh v0.2.0
#
# Moves the ref in overlay/.claude/settings.json, and replaces the copy of the
# working modes in overlay/AGENTS.md.append with that release's text, keeping
# the marker and the "This maintainer" section. Then: make test, and a pull request.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
die() { printf '!!! %s\n' "$*" >&2; exit 1; }

tag="${1:-}"
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: scripts/bump-playbook.sh vX.Y.Z (a release tag)"
url="${PLAYBOOK_RAW:-https://raw.githubusercontent.com/onyks-os/dev-playbook}/${tag}/skills/kickoff/working-modes.md"
modes="$(curl -fsSL "$url")" || die "cannot fetch ${url}"
[[ "$modes" == "## Working modes"* ]] || die "${url} does not start with '## Working modes'"

python3 - "$ROOT/overlay" "$tag" "$modes" <<'PY'
import json, pathlib, sys

overlay, tag, modes = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]

settings = overlay / ".claude" / "settings.json"
data = json.loads(settings.read_text())
data["extraKnownMarketplaces"]["dev-playbook"]["source"]["ref"] = tag
settings.write_text(json.dumps(data, indent=2) + "\n")

append = overlay / "AGENTS.md.append"
lines = append.read_text().splitlines(keepends=True)
start = next(i for i, l in enumerate(lines) if l.startswith("## Working modes"))
end = next(i for i, l in enumerate(lines) if l.startswith("### This maintainer"))
head = [lines[0]] + [l.replace(l[l.index("dev-playbook v"):l.index(":")], f"dev-playbook {tag}")
                     if l.startswith("<!-- dev-playbook v") else l for l in lines[1:start]]
append.write_text("".join(head) + modes.rstrip("\n") + "\n\n" + "".join(lines[end:]))
PY
printf '==> dev-playbook pinned to %s. Run make test, then open a pull request.\n' "$tag"
