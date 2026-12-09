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
    bash -c "grep -q '## Definition of done' '$r/AGENTS.md' && grep -q '### Study' '$r/AGENTS.md' && grep -q '### This maintainer' '$r/AGENTS.md'"
check "CLAUDE.md imports AGENTS.md" grep -qx '@AGENTS.md' "$r/CLAUDE.md"
check ".claude/settings.json is valid JSON" python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$r/.claude/settings.json"
check "dev-playbook's marketplace is pinned to a release tag and its plugin enabled" \
    python3 -c 'import json,re,sys; s=json.load(open(sys.argv[1])); src=s["extraKnownMarketplaces"]["dev-playbook"]["source"]
assert src["source"] == "github" and src["repo"] == "onyks-os/dev-playbook", src
assert re.fullmatch(r"v\d+\.\d+\.\d+", src["ref"]), src["ref"]
assert s["enabledPlugins"]["dev-playbook@dev-playbook"] is True' "$r/.claude/settings.json"
check "the working modes say which dev-playbook release they come from, and it is the pinned one" \
    bash -c "ref=\$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[\"extraKnownMarketplaces\"][\"dev-playbook\"][\"source\"][\"ref\"])' '${ROOT}/overlay/.claude/settings.json') && grep -qF \"dev-playbook \$ref:\" '${ROOT}/overlay/AGENTS.md.append'"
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

echo "Bumping dev-playbook"
bump_root="${WORK}/bump"
mkdir -p "${bump_root}/raw/v9.9.9/skills/kickoff"
cp -r "${ROOT}/scripts" "${ROOT}/overlay" "${ROOT}/defaults.env" "$bump_root/"
ln -s "${ROOT}/upstream" "${bump_root}/upstream"
printf '## Working modes\n\nNEW MODES TEXT\n' > "${bump_root}/raw/v9.9.9/skills/kickoff/working-modes.md"
bump() { PLAYBOOK_RAW="file://${bump_root}/raw" "${bump_root}/scripts/bump-playbook.sh" "$@" > "${WORK}/last.log" 2>&1; }
refuses() { ! bump "$@"; }
check "the bump script refuses a ref that is not a release tag" refuses main
bump v9.9.9
check "the bump script moves the pinned ref" \
    grep -qF '"ref": "v9.9.9"' "${bump_root}/overlay/.claude/settings.json"
check "and replaces the working modes with that release's text, keeping the marker and my own section" \
    bash -c "f='${bump_root}/overlay/AGENTS.md.append'; head -n1 \"\$f\" | grep -qxF '<!-- onyks: working modes -->' && grep -qF 'NEW MODES TEXT' \"\$f\" && grep -qF 'dev-playbook v9.9.9:' \"\$f\" && grep -q '^### This maintainer' \"\$f\" && ! grep -q '^### Study' \"\$f\""
check "and still scaffolds" "${bump_root}/scripts/new.sh" --target "${WORK}/bumped" --profile generic --preset minimal --non-interactive \
    --set PROJECT_NAME=B --set PROJECT_DESC=b --set CONTACT_EMAIL=t@example.invalid --set SECURITY_EMAIL=t@example.invalid

echo "Lint"
if command -v shellcheck >/dev/null; then
    check "shellcheck is clean" shellcheck "${ROOT}/scripts/new.sh" "${ROOT}/scripts/bump-playbook.sh" "${ROOT}/tests/run-tests.sh"
fi

printf '\n%d passed, %d failed\n' "$PASSED" "$FAILED"
(( FAILED == 0 ))
