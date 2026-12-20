#!/bin/bash
# Parse .rt source files to extract functions and their contract status.
# Output format: FILE:LINE:FUNC_NAME:HAS_REQUIRES:HAS_ENSURES

parse_rt_file() {
    local file="$1"
    awk '
    BEGIN { in_sig = 0; fname = ""; fline = 0; has_req = 0; has_ens = 0; depth = 0 }

    # Skip line comments
    /^[[:space:]]*\/\// { next }

    # Detect function declaration
    /^[[:space:]]*(pub[[:space:]]+)?fn[[:space:]]+[a-zA-Z_]/ {
        # If we were tracking a previous function signature, flush it
        if (in_sig && fname != "") {
            printf "%s:%d:%s:%d:%d\n", FILENAME, fline, fname, has_req, has_ens
        }

        # Extract function name
        line = $0
        sub(/^[[:space:]]*(pub[[:space:]]+)?fn[[:space:]]+/, "", line)
        sub(/[^a-zA-Z0-9_].*/, "", line)
        fname = line
        fline = NR
        has_req = 0
        has_ens = 0
        in_sig = 1
        depth = 0
        next
    }

    # While in function signature (before body opens)
    in_sig {
        # Detect requires clause
        if ($0 ~ /[[:space:]]*requires[[:space:]]*\{/) {
            has_req = 1
        }
        # Detect ensures clause
        if ($0 ~ /[[:space:]]*ensures[[:space:]]*\{/) {
            has_ens = 1
        }

        # Count braces to detect when function body starts
        for (i = 1; i <= length($0); i++) {
            c = substr($0, i, 1)
            if (c == "{") depth++
            if (c == "}") depth--
        }

        # If we see a top-level opening brace that is NOT part of requires/ensures,
        # the function body has started. But requires/ensures also use braces.
        # Strategy: once depth returns to 0 or we hit a line with just "{",
        # the signature is done.

        # A line that is just "{" (optionally with whitespace) means body start
        if ($0 ~ /^[[:space:]]*\{[[:space:]]*$/ && depth > 0) {
            printf "%s:%d:%s:%d:%d\n", FILENAME, fline, fname, has_req, has_ens
            in_sig = 0
            fname = ""
            next
        }

        # Trait function without body (ends with ;)
        if ($0 ~ /;[[:space:]]*$/) {
            printf "%s:%d:%s:%d:%d\n", FILENAME, fline, fname, has_req, has_ens
            in_sig = 0
            fname = ""
            next
        }

        # If depth is positive and this line has code after {, body started inline
        if (depth > 0 && $0 ~ /\{[^}]/) {
            # Check if this is a requires/ensures brace
            if ($0 !~ /requires[[:space:]]*\{/ && $0 !~ /ensures[[:space:]]*\{/ && $0 !~ /ghost/) {
                printf "%s:%d:%s:%d:%d\n", FILENAME, fline, fname, has_req, has_ens
                in_sig = 0
                fname = ""
                next
            }
        }
    }

    END {
        # Flush last function if file ends during signature
        if (in_sig && fname != "") {
            printf "%s:%d:%s:%d:%d\n", FILENAME, fline, fname, has_req, has_ens
        }
    }
    ' "$file"
}

# Scan a directory for .rt files and parse all of them
parse_directory() {
    local dir="$1"
    local count=0

    while IFS= read -r -d '' file; do
        parse_rt_file "$file"
        count=$((count + 1))
    done < <(find "$dir" -name '*.rt' -type f -print0 | sort -z)

    if [ "$count" -eq 0 ]; then
        return 1
    fi
}
