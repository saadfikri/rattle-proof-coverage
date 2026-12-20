#!/bin/bash
# Run rattle compiler with --proved mode for verification.
# Falls back to parse-only mode on macOS ARM64.

find_rattle() {
    # Check PATH first
    if command -v rattle-mac >/dev/null 2>&1; then
        RATTLE_CMD="rattle-mac"
        # rattle-mac mode
        return 0
    fi
    # Check ~/.rattle-mac
    if [ -x "$HOME/.rattle-mac/bin/rattle-mac" ]; then
        RATTLE_CMD="$HOME/.rattle-mac/bin/rattle-mac"
        return 0
    fi
    # Check Homebrew
    local brew_prefix
    brew_prefix="$(brew --prefix 2>/dev/null)" || true
    if [ -n "$brew_prefix" ] && [ -x "$brew_prefix/bin/rattle-mac" ]; then
        RATTLE_CMD="$brew_prefix/bin/rattle-mac"
        # rattle-mac mode
        return 0
    fi
    # Check rattleup (Linux)
    if [ -x "$HOME/.rattleup/bin/rattle" ]; then
        RATTLE_CMD="$HOME/.rattleup/bin/rattle"
        return 0
    fi
    # Direct rattle in PATH
    if command -v rattle >/dev/null 2>&1; then
        RATTLE_CMD="rattle"
        return 0
    fi
    return 1
}

# Check if --proved mode is available (x86-64 Linux only)
can_prove() {
    local arch
    arch="$(uname -m)"
    local os
    os="$(uname -s)"

    # --proved only works on x86-64 Linux
    if [ "$os" = "Linux" ] && [ "$arch" = "x86_64" ]; then
        return 0
    fi
    return 1
}

# Run verification on a single .rt file
# Args: $1 = file, $2 = stderr output file
run_verification() {
    local file="$1"
    local stderr_out="$2"

    if ! find_rattle; then
        warn "No rattle compiler found — using parse-only mode"
        return 2
    fi

    if ! can_prove; then
        warn "Proof verification requires x86-64 Linux — using parse-only mode"
        return 2
    fi

    # Run with --proved on Linux x86-64
    "$RATTLE_CMD" build "$file" --proved 2>"$stderr_out" || return 1
    return 0
}

# Run verification on a directory
# Args: $1 = directory, $2 = stderr output file
run_verification_dir() {
    local dir="$1"
    local stderr_out="$2"
    local failed=0

    while IFS= read -r -d '' file; do
        local tmp_stderr
        tmp_stderr="${stderr_out}.part.$$"
        run_verification "$file" "$tmp_stderr"
        local rc=$?
        if [ "$rc" -eq 1 ]; then
            failed=1
            cat "$tmp_stderr" >> "$stderr_out"
        fi
        rm -f "$tmp_stderr"
    done < <(find "$dir" -name '*.rt' -type f -print0 | sort -z)

    return "$failed"
}
