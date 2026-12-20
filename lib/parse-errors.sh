#!/bin/bash
# Parse rattle compiler stderr for proof-related errors.
# Output format: FILE:LINE:SEVERITY:MESSAGE

# Patterns that indicate proof/verification failures
readonly PROOF_PATTERNS=(
    "requires clause"
    "ensures clause"
    "verification failed"
    "contract not satisfied"
    "proof failed"
    "assertion failed"
    "invariant"
)

parse_compiler_errors() {
    local stderr_file="$1"
    [ -f "$stderr_file" ] || return 0

    # Match: file.rt:line:col: severity[CODE]: message
    # or:    file.rt:line: severity: message
    while IFS= read -r line; do
        if [[ "$line" =~ ^(.+\.rt):([0-9]+):([0-9]+)?:?[[:space:]]*(error|warning|note)(\[[A-Za-z0-9]+\])?:?[[:space:]]*(.+)$ ]]; then
            local file="${BASH_REMATCH[1]}"
            local lineno="${BASH_REMATCH[2]}"
            local severity="${BASH_REMATCH[4]}"
            local message="${BASH_REMATCH[6]}"
            printf '%s:%s:%s:%s\n' "$file" "$lineno" "$severity" "$message"
        fi
    done < "$stderr_file"
}

# Filter errors to only proof-related ones
parse_proof_errors() {
    local stderr_file="$1"
    parse_compiler_errors "$stderr_file" | while IFS= read -r line; do
        local msg="${line##*:}"
        for pattern in "${PROOF_PATTERNS[@]}"; do
            if [[ "$msg" == *"$pattern"* ]]; then
                printf '%s\n' "$line"
                break
            fi
        done
    done
}

# Map errors back to functions using parse-source output
# Args: $1 = parsed functions file, $2 = parsed errors file
map_errors_to_functions() {
    local functions_file="$1"
    local errors_file="$2"

    while IFS=: read -r efile eline _esev emsg; do
        local best_name="" best_file=""
        # Find the closest function that contains this error line
        while IFS=: read -r ffile fline fname _freq _fens; do
            if [ "$efile" = "$ffile" ] && [ "$eline" -ge "$fline" ]; then
                best_name="$fname"
                best_file="$ffile"
            fi
        done < "$functions_file"
        if [ -n "$best_name" ]; then
            printf '%s:%s:failed:%s\n' "$best_name" "$best_file" "$emsg"
        else
            printf 'unknown:%s:failed:%s\n' "$efile" "$emsg"
        fi
    done < "$errors_file"
}
