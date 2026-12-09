#!/usr/bin/env bash
#
# new.sh — scaffold a repository with OpenSSFTemplate, then add onyks's layer.
#
#   scripts/new.sh --target ../Tool --profile python [any OpenSSFTemplate bootstrap.sh option]
#
# Everything generic (governance, CI, release, AGENTS.md) comes from upstream/,
# pinned as a git submodule. This script only adds what is personal: the owner
# defaults in defaults.env and the files under overlay/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly UPSTREAM="${ROOT}/upstream"
readonly OVERLAY="${ROOT}/overlay"

die() { printf '!!! %s\n' "$*" >&2; exit 1; }

[[ -x "${UPSTREAM}/scripts/bootstrap.sh" ]] \
    || die "upstream/ is empty. Run: git submodule update --init"

target="" replay=0 dry_run=0
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    case "${args[i]}" in
        --target) target="${args[i + 1]:-}" ;;
        --answers | --add-feature) replay=1 ;;
        --dry-run) dry_run=1 ;;
        -h | --help) exec "${UPSTREAM}/scripts/bootstrap.sh" --help ;;
    esac
done
[[ -n "$target" ]] || die "usage: scripts/new.sh --target <dir> [bootstrap.sh options]"

# Defaults go first, so a --set on the command line still wins. A replay already
# carries its recorded values, which the defaults must not overwrite.
defaults=()
if (( ! replay )); then
    while IFS= read -r line; do
        [[ "$line" =~ ^[A-Z_]+= ]] && defaults+=(--set "$line")
    done < "${ROOT}/defaults.env"
fi

"${UPSTREAM}/scripts/bootstrap.sh" "${defaults[@]}" "$@"
(( dry_run )) && exit 0

# --- Overlay ------------------------------------------------------------------
# Rendered with the values upstream just recorded, through upstream's own engine.
answers="${target}/.template/answers.env"
[[ -f "$answers" ]] || die "No ${answers}: did bootstrap.sh fail?"

declare -A VARS=()
# shellcheck disable=SC2034  # VARS is read by render_string in the sourced render.sh
while IFS= read -r line; do
    [[ "$line" =~ ^[A-Z_]+= ]] || continue
    value="${line#*=}"; value="${value%\"}"; value="${value#\"}"
    VARS["${line%%=*}"]="$value"
done < "$answers"
# shellcheck source=/dev/null
source "${UPSTREAM}/scripts/lib/render.sh"

written=0
while IFS= read -r -d '' src; do
    rel="${src#"${OVERLAY}"/}"
    if [[ "$rel" == *.append ]]; then
        # Appended once: the block's first line is its marker.
        dst="${target}/${rel%.append}"
        marker="$(head -n 1 "$src")"
        [[ -f "$dst" ]] && grep -qxF "$marker" "$dst" && continue
        { printf '\n'; render_string "$(cat "$src")"; printf '\n'; } >> "$dst"
    else
        dst="${target}/${rel}"
        [[ -e "$dst" ]] && continue          # like upstream: never overwrite
        render_file "$src" "$dst"
    fi
    written=$((written + 1))
done < <(find "$OVERLAY" -type f -print0 | sort -z)

printf '==> onyks overlay: %d file(s) written or extended.\n' "$written"
