#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/../bin:$PATH"
    export FIXTURES="$BATS_TEST_DIRNAME/fixtures"
    TMPDIR_TEST=$(mktemp -d)
    export TMPDIR_TEST
}

teardown() {
    rm -rf "$TMPDIR_TEST"
}

# Helper: scan a single fixture file
scan_fixture() {
    local name="$1"
    mkdir -p "$TMPDIR_TEST/$name"
    cp "$FIXTURES/$name.rt" "$TMPDIR_TEST/$name/"
    rattle-proof-coverage scan "$TMPDIR_TEST/$name" --no-verify -o "$TMPDIR_TEST/out.json"
}

# --- CLI tests ---

@test "version prints version number" {
    expected_version=$(grep '^readonly VERSION=' "$BATS_TEST_DIRNAME/../bin/rattle-proof-coverage" | cut -d'"' -f2)
    run rattle-proof-coverage version
    [ "$status" -eq 0 ]
    [[ "$output" == *"$expected_version"* ]]
}

@test "help prints usage" {
    run rattle-proof-coverage help
    [ "$status" -eq 0 ]
    [[ "$output" == *"USAGE"* ]]
    [[ "$output" == *"COMMANDS"* ]]
}

@test "unknown command fails" {
    run rattle-proof-coverage foobar
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown"* ]]
}

@test "scan missing directory fails" {
    run rattle-proof-coverage scan /nonexistent/path
    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]]
}

@test "scan empty directory fails" {
    mkdir -p "$TMPDIR_TEST/empty"
    run rattle-proof-coverage scan "$TMPDIR_TEST/empty" --no-verify
    [ "$status" -eq 1 ]
    [[ "$output" == *"No .rt files"* ]]
}

@test "invalid --format value is rejected" {
    mkdir -p "$TMPDIR_TEST/fmt"
    cp "$FIXTURES/no-contracts.rt" "$TMPDIR_TEST/fmt/"
    run rattle-proof-coverage scan "$TMPDIR_TEST/fmt" --no-verify --format xml
    [ "$status" -eq 1 ]
    [[ "$output" == *"Invalid format"* ]]
}

# --- Source parsing: fully-proved fixture ---

@test "fully-proved: finds 3 functions" {
    scan_fixture "fully-proved"
    local total
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 3 ]
}

@test "fully-proved: all 3 have contracts" {
    scan_fixture "fully-proved"
    local wc
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$wc" -eq 3 ]
}

@test "fully-proved: 100% coverage" {
    scan_fixture "fully-proved"
    local pct
    pct=$(jq -r '.summary.coverage_percent' "$TMPDIR_TEST/out.json")
    [ "$pct" = "100" ] || [ "$pct" = "100.0" ]
}

# --- Source parsing: no-contracts fixture ---

@test "no-contracts: finds 3 functions with 0 contracts" {
    scan_fixture "no-contracts"
    local total wc
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 3 ]
    [ "$wc" -eq 0 ]
}

@test "no-contracts: 0% coverage" {
    scan_fixture "no-contracts"
    local pct
    pct=$(jq -r '.summary.coverage_percent' "$TMPDIR_TEST/out.json")
    [ "$pct" = "0.0" ]
}

# --- Source parsing: mixed fixture ---

@test "mixed: finds 5 functions, 4 with contracts" {
    scan_fixture "mixed"
    local total wc
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 5 ]
    [ "$wc" -eq 4 ]
}

# --- Source parsing: partially-proved fixture ---

@test "partially-proved: finds 3 functions, 2 with contracts" {
    scan_fixture "partially-proved"
    local total wc
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 3 ]
    [ "$wc" -eq 2 ]
}

# --- Source parsing: traits fixture ---

@test "traits: detects ensures on trait functions" {
    scan_fixture "traits-with-contracts"
    local wc
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$wc" -eq 2 ]
}

# --- Source parsing: ghost-fields fixture ---

@test "ghost-fields: finds 2 functions with contracts" {
    scan_fixture "ghost-fields"
    local total wc
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 2 ]
    [ "$wc" -eq 2 ]
}

# --- Source parsing: multiline contracts ---

@test "multiline: detects multi-line requires and ensures" {
    scan_fixture "multiline-contracts"
    local total wc
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 2 ]
    [ "$wc" -eq 1 ]
}

# --- Source parsing: width example ---

@test "width example: finds 6 functions, 4 with contracts" {
    run rattle-proof-coverage scan "$BATS_TEST_DIRNAME/../examples/width" --no-verify -o "$TMPDIR_TEST/out.json"
    [ "$status" -eq 0 ]
    local total wc
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/out.json")
    wc=$(jq '.summary.with_contracts' "$TMPDIR_TEST/out.json")
    [ "$total" -eq 6 ]
    [ "$wc" -eq 4 ]
}

# --- Badge color tests ---

@test "badge color: 100% is brightgreen" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "100.0"
    [ "$output" = "brightgreen" ]
}

@test "badge color: 100 is brightgreen" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "100"
    [ "$output" = "brightgreen" ]
}

@test "badge color: 85 is green" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "85"
    [ "$output" = "green" ]
}

@test "badge color: 80 is green" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "80"
    [ "$output" = "green" ]
}

@test "badge color: 60 is yellow" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "60"
    [ "$output" = "yellow" ]
}

@test "badge color: 50 is yellow" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "50"
    [ "$output" = "yellow" ]
}

@test "badge color: 30 is red" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "30"
    [ "$output" = "red" ]
}

@test "badge color: 0 is red" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "0"
    [ "$output" = "red" ]
}

# --- JSON output validation ---

@test "JSON output is valid JSON" {
    scan_fixture "mixed"
    run jq '.' "$TMPDIR_TEST/out.json"
    [ "$status" -eq 0 ]
}

@test "JSON has required top-level fields" {
    scan_fixture "mixed"
    jq -e '.version' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.summary' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.functions' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.badge_url' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.timestamp' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.mode' "$TMPDIR_TEST/out.json" >/dev/null
}

@test "JSON summary has required fields" {
    scan_fixture "mixed"
    jq -e '.summary.total_functions' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.summary.with_contracts' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.summary.proved' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.summary.unproved' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.summary.coverage_percent' "$TMPDIR_TEST/out.json" >/dev/null
}

@test "JSON functions have correct structure" {
    scan_fixture "fully-proved"
    local name
    name=$(jq -r '.functions[0].name' "$TMPDIR_TEST/out.json")
    [ -n "$name" ]
    jq -e '.functions[0].file' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.functions[0].line' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.functions[0].has_requires' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.functions[0].has_ensures' "$TMPDIR_TEST/out.json" >/dev/null
    jq -e '.functions[0].status' "$TMPDIR_TEST/out.json" >/dev/null
}

# --- JSON string escaping ---

@test "JSON handles special characters in paths" {
    # Create a file in a directory with special chars
    mkdir -p "$TMPDIR_TEST/special dir"
    cp "$FIXTURES/fully-proved.rt" "$TMPDIR_TEST/special dir/"
    run rattle-proof-coverage scan "$TMPDIR_TEST/special dir" --no-verify -o "$TMPDIR_TEST/out.json"
    [ "$status" -eq 0 ]
    # Verify JSON is still valid
    run jq '.' "$TMPDIR_TEST/out.json"
    [ "$status" -eq 0 ]
}

# --- Badge URL ---

@test "badge URL is valid shields.io URL" {
    scan_fixture "mixed"
    local url
    url=$(jq -r '.badge_url' "$TMPDIR_TEST/out.json")
    [[ "$url" == "https://img.shields.io/badge/proved-"* ]]
}

# --- badge command ---

@test "badge command outputs URL from JSON" {
    scan_fixture "mixed"
    run rattle-proof-coverage badge "$TMPDIR_TEST/out.json"
    [ "$status" -eq 0 ]
    [[ "$output" == "https://img.shields.io/badge/proved-"* ]]
}

@test "badge command fails on missing file" {
    run rattle-proof-coverage badge /nonexistent.json
    [ "$status" -eq 1 ]
}

# --- Markdown generation ---

@test "markdown output is generated with --format both" {
    mkdir -p "$TMPDIR_TEST/md"
    cp "$FIXTURES/mixed.rt" "$TMPDIR_TEST/md/"
    rattle-proof-coverage scan "$TMPDIR_TEST/md" --no-verify -o "$TMPDIR_TEST/out.json" --format both
    [ -f "$TMPDIR_TEST/out.md" ]
}

@test "markdown contains coverage heading" {
    mkdir -p "$TMPDIR_TEST/md2"
    cp "$FIXTURES/mixed.rt" "$TMPDIR_TEST/md2/"
    rattle-proof-coverage scan "$TMPDIR_TEST/md2" --no-verify -o "$TMPDIR_TEST/out.json" --format both
    grep -q "## Proof Coverage" "$TMPDIR_TEST/out.md"
}

@test "markdown contains metrics table" {
    mkdir -p "$TMPDIR_TEST/md3"
    cp "$FIXTURES/mixed.rt" "$TMPDIR_TEST/md3/"
    rattle-proof-coverage scan "$TMPDIR_TEST/md3" --no-verify -o "$TMPDIR_TEST/out.json" --format both
    grep -q "Total functions" "$TMPDIR_TEST/out.md"
    grep -q "With contracts" "$TMPDIR_TEST/out.md"
}

@test "markdown contains parse-only note" {
    mkdir -p "$TMPDIR_TEST/md4"
    cp "$FIXTURES/mixed.rt" "$TMPDIR_TEST/md4/"
    rattle-proof-coverage scan "$TMPDIR_TEST/md4" --no-verify -o "$TMPDIR_TEST/out.json" --format both
    grep -q "parse-only" "$TMPDIR_TEST/out.md" || grep -q "x86-64 Linux" "$TMPDIR_TEST/out.md"
}

# --- Error parsing ---

@test "parse_compiler_errors extracts errors from stderr" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/parse-errors.sh"
    local tmpf
    tmpf=$(mktemp)
    echo 'main.rt:10:5: error[E0001]: requires clause not satisfied' > "$tmpf"
    echo 'lib.rt:3:1: warning: unused variable' >> "$tmpf"
    local result
    result=$(parse_compiler_errors "$tmpf")
    rm -f "$tmpf"
    local count
    count=$(echo "$result" | wc -l | tr -d ' ')
    [ "$count" -eq 2 ]
}

@test "parse_proof_errors filters proof-related errors" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/parse-errors.sh"
    local tmpf
    tmpf=$(mktemp)
    echo 'main.rt:10:5: error[E0001]: requires clause not satisfied' > "$tmpf"
    echo 'lib.rt:3:1: warning: unused variable' >> "$tmpf"
    echo 'test.rt:7:2: error: ensures clause might not hold' >> "$tmpf"
    local result
    result=$(parse_proof_errors "$tmpf")
    rm -f "$tmpf"
    local count
    count=$(echo "$result" | wc -l | tr -d ' ')
    [ "$count" -eq 2 ]
}

@test "parse_compiler_errors handles empty file" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/parse-errors.sh"
    local tmpf
    tmpf=$(mktemp)
    local result
    result=$(parse_compiler_errors "$tmpf")
    rm -f "$tmpf"
    [ -z "$result" ]
}

# --- parse-only mode ---

@test "scan reports parse-only mode" {
    scan_fixture "mixed"
    local mode
    mode=$(jq -r '.mode' "$TMPDIR_TEST/out.json")
    [ "$mode" = "parse-only" ]
}

# --- Scan all fixtures at once ---

@test "scanning all fixtures together produces valid JSON" {
    run rattle-proof-coverage scan "$FIXTURES" --no-verify -o "$TMPDIR_TEST/all.json"
    [ "$status" -eq 0 ]
    run jq '.' "$TMPDIR_TEST/all.json"
    [ "$status" -eq 0 ]
    local total
    total=$(jq '.summary.total_functions' "$TMPDIR_TEST/all.json")
    [ "$total" -gt 10 ]
}

# --- json_escape unit tests ---

@test "json_escape: passes clean string" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run json_escape "hello world"
    [ "$output" = "hello world" ]
}

@test "json_escape: escapes double quotes" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run json_escape 'say "hello"'
    [ "$output" = 'say \"hello\"' ]
}

@test "json_escape: escapes backslashes" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run json_escape 'path\to\file'
    [ "$output" = 'path\\to\\file' ]
}

@test "json_escape: escapes newlines" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    local input=$'line1\nline2'
    run json_escape "$input"
    [ "$output" = 'line1\nline2' ]
}

@test "json_escape: escapes tabs" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    local input=$'col1\tcol2'
    run json_escape "$input"
    [ "$output" = 'col1\tcol2' ]
}

# --- Badge color boundary tests ---

@test "badge color: 49 is red" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "49"
    [ "$output" = "red" ]
}

@test "badge color: 79 is yellow" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    run badge_color "79"
    [ "$output" = "yellow" ]
}

# --- Markdown with unproved functions ---

@test "markdown shows unproved functions table" {
    source "$BATS_TEST_DIRNAME/../lib/colors.sh"
    source "$BATS_TEST_DIRNAME/../lib/report.sh"
    cat > "$TMPDIR_TEST/unproved.json" <<'ENDJSON'
{
  "version": "1.0",
  "tool": "rattle-proof-coverage",
  "mode": "full",
  "summary": {
    "total_functions": 3,
    "with_contracts": 2,
    "proved": 1,
    "unproved": 1,
    "no_contracts": 1,
    "coverage_percent": 50.0
  },
  "badge_url": "https://img.shields.io/badge/proved-50.0%25-yellow",
  "functions": [
    {"name": "good_fn", "file": "lib.rt", "line": 1, "has_requires": true, "has_ensures": true, "status": "proved"},
    {"name": "bad_fn", "file": "lib.rt", "line": 10, "has_requires": true, "has_ensures": false, "status": "unproved"},
    {"name": "plain_fn", "file": "lib.rt", "line": 20, "has_requires": false, "has_ensures": false, "status": "no_contracts"}
  ]
}
ENDJSON
    local md
    md=$(generate_markdown "$TMPDIR_TEST/unproved.json")
    [[ "$md" == *"Unproved Functions"* ]]
    [[ "$md" == *"bad_fn"* ]]
}
