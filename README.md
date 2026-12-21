# rattle-proof-coverage

![Proof Coverage](https://img.shields.io/badge/proved-100%25-brightgreen)
[![License](https://img.shields.io/badge/license-Apache_2.0-blue)](LICENSE)

Proof coverage badges for [Rattle](https://github.com/anthropics/rattle) projects. Scan your `.rt` files, count functions with verified contracts, generate shields.io badges.

The first proof coverage gamification tool for Rattle.

## Install

```bash
brew install saadfikri/tap/rattle-proof-coverage
```

Or clone and run directly (bash only, zero dependencies):

```bash
git clone https://github.com/saadfikri/rattle-proof-coverage
chmod +x rattle-proof-coverage/bin/rattle-proof-coverage
```

## Quick Start

```bash
# Scan a project
rattle-proof-coverage scan src/

# Output:
#   83.3% proved — mostly proved
#   12 functions with contracts, 10 proved
#   Badge: https://img.shields.io/badge/proved-83%25-green
```

Add to your README:

```markdown
![Proof Coverage](https://img.shields.io/badge/proved-83%25-green)
```

## Commands

```
rattle-proof-coverage scan [DIR]     Scan .rt files and generate report
rattle-proof-coverage badge [JSON]   Generate badge URL from existing report
rattle-proof-coverage version        Show version
rattle-proof-coverage help           Usage
```

### Scan Options

| Flag | Description | Default |
|------|-------------|---------|
| `-o, --output FILE` | JSON report output path | `proof-coverage.json` |
| `--format FORMAT` | `json`, `md`, or `both` | `json` |
| `--no-verify` | Parse-only mode (skip compiler verification) | off |
| `--dir DIR` | Directory to scan | `.` |

## How It Works

1. **Parse** — Scans `.rt` files for function declarations with `requires` and `ensures` contracts
2. **Verify** — On x86-64 Linux, runs the Rattle compiler with `--proved` to verify contracts
3. **Report** — Generates JSON report, shields.io badge URL, and optional markdown summary

### Parse-Only Mode

On macOS (ARM64), `--proved` mode is not available. The tool runs in parse-only mode: it identifies which functions have contracts but cannot verify them. Use the GitHub Action on `ubuntu-latest` for full verification.

## GitHub Action

```yaml
# .github/workflows/proof-coverage.yml
name: Proof Coverage
on: [pull_request]

jobs:
  coverage:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: saadfikri/rattle-proof-coverage@v1
        with:
          path: 'src/'
          comment: 'true'
```

### Action Inputs

| Input | Description | Default |
|-------|-------------|---------|
| `path` | Directory to scan | `.` |
| `output` | JSON report path | `proof-coverage.json` |
| `format` | Output format | `both` |
| `comment` | Post PR comment | `true` |
| `badge-artifact` | Upload report artifact | `true` |
| `no-verify` | Parse-only mode | `false` |

### Action Outputs

| Output | Description |
|--------|-------------|
| `coverage_percent` | Coverage percentage (e.g., `83.3`) |
| `badge_url` | shields.io badge URL |
| `json_path` | Path to JSON report |

## Badge Colors

| Coverage | Color | Label |
|----------|-------|-------|
| 100% | ![](https://img.shields.io/badge/proved-100%25-brightgreen) | fully proved |
| 80-99% | ![](https://img.shields.io/badge/proved-85%25-green) | mostly proved |
| 50-79% | ![](https://img.shields.io/badge/proved-62%25-yellow) | partially proved |
| <50% | ![](https://img.shields.io/badge/proved-25%25-red) | unproved |

## JSON Output

```json
{
  "version": "1.0",
  "tool": "rattle-proof-coverage",
  "summary": {
    "total_functions": 15,
    "with_contracts": 12,
    "proved": 10,
    "unproved": 2,
    "no_contracts": 3,
    "coverage_percent": 83.3
  },
  "badge_url": "https://img.shields.io/badge/proved-83%25-green",
  "functions": [
    {"name": "add", "file": "src/math.rt", "line": 5, "has_requires": true, "has_ensures": true, "status": "proved"},
    {"name": "validate", "file": "src/auth.rt", "line": 42, "has_requires": true, "has_ensures": true, "status": "unproved"}
  ]
}
```

## What It Parses

The source parser detects:

- `fn` declarations (including `pub fn`, trait functions, generic functions)
- `requires { ... }` precondition blocks (single and multi-line)
- `ensures { ... }` postcondition blocks

Coverage is calculated as: `(proved / with_contracts) * 100`. Functions without contracts are reported separately.

## Related Projects

- [rattle-mac](https://github.com/saadfikri/rattle-mac) — Rattle on macOS Apple Silicon
- [rattle-fmt](https://github.com/saadfikri/rattle-fmt) — Code formatter for Rattle (PyPI)
- [rattle-vscode](https://github.com/saadfikri/rattle-vscode) — VS Code extension for Rattle
- [Rattle](https://github.com/anthropics/rattle) — The Rattle programming language by Anthropic

## License

Apache 2.0
