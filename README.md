# bashumerate

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![GitHub release](https://img.shields.io/github/v/release/wallach-game/bashumerate)](https://github.com/wallach-game/bashumerate/releases)
[![Tests](https://img.shields.io/badge/tests-45%2F45-passing-green)]()

A programmable iterator for bash — enumerate files, lines, ranges, and lists, then pipe or exec commands on each item.

<p align="center">
  <img src="demo/demo.svg" alt="bashumerate demo" width="100%">
</p>

## Install

```bash
# basher
basher install wallach-game/bashumerate

# manual
git clone https://github.com/wallach-game/bashumerate.git
ln -s "$PWD/bashumerate/bin/enumerate" ~/.local/bin/
```

## Usage

```bash
enumerate -f <glob>...   -- <command>
enumerate -l <file>      -- <command>
enumerate -r <start> <end> -- <command>
enumerate -L <item>...   -- <command>
```

### Examples

```bash
# List files
enumerate -f '*.sh'

# Count lines per file
enumerate -f '*.sh' -- 'wc -l {}'

# Iterate over lines from stdin
cat urls.txt | enumerate -l - -- 'curl -s {}'

# Numeric range
enumerate -r 1 10 -- 'printf "%02d\n" {}'

# Pipe to xargs
enumerate -f '*.log' | xargs rm

# Filter results
enumerate --include '*.md' --exclude 'README*' -f .
```

The `{}` placeholder is replaced with each item.  
Use `--` to separate source args from the command.

## Sources

| Flag | Source | Args | Description |
|------|--------|------|-------------|
| `-f`, `--files` | files | `glob...` | Enumerate files matching glob pattern(s) |
| `-l`, `--lines` | lines | `file` or `-` | Enumerate lines from a file or stdin |
| `-r`, `--range` | range | `start end` | Enumerate integers from start to end |
| `-L`, `--list` | list | `item...` | Enumerate literal items |

## Other options

| Flag | Description |
|------|-------------|
| `--include <glob>` | Only include items matching glob |
| `--exclude <glob>` | Exclude items matching glob |
| `-0`, `--null` | NUL-delimited input/output |
| `-n`, `--dry-run` | Print commands without executing them |
| `-p`, `--parallel` | Execute commands in parallel |
| `-P`, `--max-procs N` | Limit parallel jobs (default: number of CPUs) |
| `-q`, `--quiet` | Suppress error messages |
| `--help` | Show help |

## Adding a source

Drop a file in `lib/enumerators/foo.sh` containing `enumerate_source_foo()`:

```bash
# lib/enumerators/docker.sh
enumerate_source_docker() {
  docker ps --format '{{.Names}}' | while read -r name; do
    printf '%s\0' "$name"
  done
}
```

```bash
enumerate docker -- 'docker restart {}'
```

## Test

```bash
basher install bats-core/bats-core
bats test/
```

## License

MIT
