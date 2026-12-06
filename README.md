# Hardening

Hardening gives tools that check the coding rules of
`~/Documents/dev/CLAUDE.md`. It has one tool for each language. The
strategy is in [docs/strategy.md](docs/strategy.md).

## Rules

| Rule of CLAUDE.md | Dart | Kotlin |
|---|---|---|
| Comments: 1 or 2 lines | `short_comments` | `hardening:short-comments` |
| No `else` | `no_else` | `hardening:no-else` |
| Order: named arguments | `sorted_arguments` | `hardening:sorted-arguments` |
| Order: functions, public then private | `sorted_functions` | `hardening:sorted-functions` |
| Kotlin layout | `dart format` | [Layout rules](kotlin/README.md#layout-rules) |

Each rule has a fix, but the comment rule has no fix. The rules do not
check generated files.

## Use it

1. Add Hardening to the project as a git submodule:

   ```bash
   git submodule add git@github.com:kevin-lot/hardening.git tool/hardening
   ```

2. Do the steps in the guide of the language: [Dart](dart/README.md) or
   [Kotlin](kotlin/README.md).
3. To use Hardening in the CI, do the steps in [docs/ci.md](docs/ci.md).

## Development

1. Install the tools:

   ```bash
   mise install
   ```

2. Run all the checks:

   ```bash
   mise run check
   ```
