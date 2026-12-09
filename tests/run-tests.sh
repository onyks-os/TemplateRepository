#!/usr/bin/env bash
#
# run-tests.sh — end-to-end: scaffold through scripts/new.sh and inspect the result.
# OpenSSFTemplate tests its own output; this checks only what the layer adds.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

declare -i PASSED=0 FAILED=0
check() {
    local desc="$1"; shift
    if "$@" >/dev/null 2>&1; then
        PASSED+=1; printf '  ✔ %s\n' "$desc"
    else
        FAILED+=1; printf '  ✘ %s\n' "$desc"
    fi
}

new() {
    local dest="$1"; shift
    "${ROOT}/scripts/new.sh" --target "$dest" --non-interactive \
        --set PROJECT_NAME="Test Project" --set PROJECT_SHORT=TP --set PROJECT_DESC="A test" \
        --set CONTACT_EMAIL=t@example.invalid --set SECURITY_EMAIL=t@example.invalid \
        "$@" > "${WORK}/last.log" 2>&1
}
marker_count() { grep -cxF '<!-- onyks: working modes -->' "$1/AGENTS.md"; }

echo "Scaffold"
for profile in python node rust generic; do
    check "a ${profile} repository scaffolds" new "${WORK}/${profile}" --profile "$profile" --preset minimal
done
r="${WORK}/python"
check "the owner default is recorded" grep -qx 'GITHUB_OWNER="onyks-os"' "$r/.template/answers.env"
check "AGENTS.md keeps upstream's rules and gains the working modes" \
    bash -c "grep -q '## Definition of done' '$r/AGENTS.md' && grep -q '### Studio' '$r/AGENTS.md'"
check "CLAUDE.md imports AGENTS.md" grep -qx '@AGENTS.md' "$r/CLAUDE.md"
check ".claude/settings.json is valid JSON" python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$r/.claude/settings.json"
check "the learning notes are rendered with the project's name" grep -q 'building Test Project' "$r/docs/learning/README.md"
check "no placeholder is left in what the overlay wrote" \
    bash -c "! grep -rn '{{' '$r/AGENTS.md' '$r/docs/learning' '$r/.claude'"

echo "Re-runs and overrides"
new "$r" --profile python --preset minimal
check "a second run appends the working modes only once" test "$(marker_count "$r")" -eq 1
new "${WORK}/replay" --answers "$r/.template/answers.env"
check "a replay scaffolds" test -f "${WORK}/replay/AGENTS.md"
new "${WORK}/other" --profile python --preset minimal --set GITHUB_OWNER=someone-else
check "a --set on the command line beats defaults.env" \
    grep -qx 'GITHUB_OWNER="someone-else"' "${WORK}/other/.template/answers.env"
"${ROOT}/scripts/new.sh" --target "${WORK}/dry" --profile python --preset minimal --dry-run --non-interactive \
    --set PROJECT_NAME=X --set PROJECT_DESC=x --set CONTACT_EMAIL=t@example.invalid >/dev/null 2>&1
check "--dry-run writes no file" test -z "$(find "${WORK}/dry" -type f 2>/dev/null)"

echo "Lint"
if command -v shellcheck >/dev/null; then
    check "shellcheck is clean" shellcheck "${ROOT}/scripts/new.sh" "${ROOT}/tests/run-tests.sh"
fi

printf '\n%d passed, %d failed\n' "$PASSED" "$FAILED"
(( FAILED == 0 ))
