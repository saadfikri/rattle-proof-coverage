#!/bin/bash
# Color helpers with NO_COLOR support (https://no-color.org)

if [ -n "${NO_COLOR:-}" ] || [ "${TERM:-}" = "dumb" ]; then
    RED='' GREEN='' YELLOW='' BLUE='' BOLD='' NC=''
else
    RED=$'\033[0;31m'
    GREEN=$'\033[0;32m'
    YELLOW=$'\033[1;33m'
    BLUE=$'\033[0;34m'
    BOLD=$'\033[1m'
    NC=$'\033[0m'
fi
# shellcheck disable=SC2034
readonly RED GREEN YELLOW BLUE BOLD NC

say()  { printf '%s\n' "$*"; }
info() { printf '%s=>%s %s\n' "$BLUE" "$NC" "$*"; }
warn() { printf '%swarn%s: %s\n' "$YELLOW" "$NC" "$*"; }
err()  { printf '%serror%s: %s\n' "$RED" "$NC" "$*" >&2; }
ok()   { printf '  %sOK%s  %s\n' "$GREEN" "$NC" "$*"; }
die()  { err "$*"; exit 1; }
