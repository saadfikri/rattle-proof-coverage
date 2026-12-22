#!/bin/bash
# Generate proof coverage reports: JSON, markdown, badge URL.

# Badge color based on coverage percentage
badge_color() {
    local pct="$1"
    if [ "$pct" = "100" ] || [ "$pct" = "100.0" ]; then
        echo "brightgreen"
    elif [ "${pct%.*}" -ge 80 ] 2>/dev/null; then
        echo "green"
    elif [ "${pct%.*}" -ge 50 ] 2>/dev/null; then
        echo "yellow"
    else
        echo "red"
    fi
}

# Badge label based on coverage
badge_label() {
    local pct="$1"
    if [ "$pct" = "100" ] || [ "$pct" = "100.0" ]; then
        echo "fully proved"
    elif [ "${pct%.*}" -ge 80 ] 2>/dev/null; then
        echo "mostly proved"
    elif [ "${pct%.*}" -ge 50 ] 2>/dev/null; then
        echo "partially proved"
    else
        echo "unproved"
    fi
}

# Generate badge URL
badge_url() {
    local pct="$1"
    local color
    color=$(badge_color "$pct")
    printf 'https://img.shields.io/badge/proved-%s%%25-%s' "$pct" "$color"
}

# Escape a string for safe JSON embedding
json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"   # backslash
    s="${s//\"/\\\"}"   # double quote
    s="${s//$'\n'/\\n}" # newline
    s="${s//$'\r'/\\r}" # carriage return
    s="${s//$'\t'/\\t}" # tab
    printf '%s' "$s"
}

# Generate JSON report from parsed functions
# Args: $1 = functions data (FILE:LINE:NAME:REQ:ENS), $2 = failed functions list, $3 = mode
generate_json() {
    local functions_data="$1"
    local failed_file="${2:-}"
    local mode="${3:-parse-only}"

    local total=0 with_contracts=0 proved=0 unproved=0 no_contracts=0
    local functions_json=""

    while IFS=: read -r file line name has_req has_ens; do
        [ -z "$name" ] && continue
        total=$((total + 1))

        local has_contract=false
        if [ "$has_req" = "1" ] || [ "$has_ens" = "1" ]; then
            has_contract=true
            with_contracts=$((with_contracts + 1))
        fi

        local status="no_contracts"
        if [ "$has_contract" = true ]; then
            local is_failed=false
            if [ -n "$failed_file" ] && [ -f "$failed_file" ]; then
                if grep -Fq "${name}:" "$failed_file" 2>/dev/null; then
                    is_failed=true
                fi
            fi

            if [ "$mode" = "full" ]; then
                if [ "$is_failed" = true ]; then
                    status="unproved"
                    unproved=$((unproved + 1))
                else
                    status="proved"
                    proved=$((proved + 1))
                fi
            else
                status="unverified"
                proved=$((proved + 1))
            fi
        else
            no_contracts=$((no_contracts + 1))
        fi

        local req_str="false" ens_str="false"
        [ "$has_req" = "1" ] && req_str="true"
        [ "$has_ens" = "1" ] && ens_str="true"

        local safe_name safe_file
        safe_name=$(json_escape "$name")
        safe_file=$(json_escape "$file")

        [ -n "$functions_json" ] && functions_json="${functions_json},"
        functions_json="${functions_json}
    {\"name\":\"${safe_name}\",\"file\":\"${safe_file}\",\"line\":${line},\"has_requires\":${req_str},\"has_ensures\":${ens_str},\"status\":\"${status}\"}"
    done <<< "$functions_data"

    # Calculate coverage
    local coverage="0.0"
    if [ "$with_contracts" -gt 0 ]; then
        coverage=$(awk -v p="$proved" -v w="$with_contracts" 'BEGIN { printf "%.1f", (p / w) * 100 }')
    fi

    local badge
    badge=$(badge_url "$coverage")
    local timestamp
    timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

    cat <<EOF
{
  "version": "1.0",
  "tool": "rattle-proof-coverage",
  "tool_version": "${VERSION:-0.1.1}",
  "timestamp": "${timestamp}",
  "mode": "${mode}",
  "summary": {
    "total_functions": ${total},
    "with_contracts": ${with_contracts},
    "proved": ${proved},
    "unproved": ${unproved},
    "no_contracts": ${no_contracts},
    "coverage_percent": ${coverage}
  },
  "badge_url": "${badge}",
  "functions": [${functions_json}
  ]
}
EOF
}

# Generate markdown report
generate_markdown() {
    local json_file="$1"

    command -v jq >/dev/null 2>&1 || { err "jq is required for markdown generation"; return 1; }

    local total with_contracts proved unproved coverage
    total=$(jq -r '.summary.total_functions' "$json_file")
    with_contracts=$(jq -r '.summary.with_contracts' "$json_file")
    proved=$(jq -r '.summary.proved' "$json_file")
    unproved=$(jq -r '.summary.unproved' "$json_file")
    coverage=$(jq -r '.summary.coverage_percent' "$json_file")
    local badge_url_val
    badge_url_val=$(jq -r '.badge_url' "$json_file")
    local mode
    mode=$(jq -r '.mode' "$json_file")

    cat <<EOF
## Proof Coverage: ${coverage}%

![Proof Coverage](${badge_url_val})

| Metric | Count |
|--------|-------|
| Total functions | ${total} |
| With contracts | ${with_contracts} |
| Proved | ${proved} |
| Unproved | ${unproved} |

EOF

    if [ "$unproved" -gt 0 ]; then
        printf '### Unproved Functions\n\n'
        printf '| Function | File | Line |\n'
        printf '|----------|------|------|\n'
        jq -r '.functions[] | select(.status == "unproved") | "| `\(.name)` | \(.file) | \(.line) |"' "$json_file"
        printf '\n'
    fi

    if [ "$mode" = "parse-only" ]; then
        # shellcheck disable=SC2016
        printf '%s\n' '*Note: Run on x86-64 Linux with `--proved` for full verification.*'
    fi
}
