# bashumerate

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![GitHub release](https://img.shields.io/github/v/release/wallach-game/bashumerate)](https://github.com/wallach-game/bashumerate/releases)
[![Tests](https://img.shields.io/badge/tests-34%2F34-passing-green)]()

A programmable iterator for bash — enumerate files, lines, ranges, and lists, then pipe or exec commands on each item.

## Install

```bash
# bpkg
bpkg install wallach-game/bashumerate

# basher
basher install wallach-game/bashumerate

# manual
git clone https://github.com/wallach-game/bashumerate.git
ln -s "$PWD/bashumerate/bin/enumerate" ~/.local/bin/
```

## Usage

```bash
enumerate files <glob>...   -- <command>
enumerate lines <file>      -- <command>
enumerate range <start> <end> -- <command>
enumerate list <item>...    -- <command>
```

### Examples

```bash
# List files
enumerate files '*.sh'

# Count lines per file
enumerate files '*.sh' -- 'wc -l {}'

# Iterate over lines from stdin
cat urls.txt | enumerate lines - -- 'curl -s {}'

# Numeric range
enumerate range 1 10 -- 'printf "%02d\n" {}'

# Pipe to xargs
enumerate files '*.log' | xargs rm

# Filter results
enumerate --include '*.md' --exclude 'README*' files .
```

The `{}` placeholder is replaced with each item.  
Use `--` to separate source args from the command.

## Sources

| Source | Args | Description |
|--------|------|-------------|
| `files` | `glob...` | Enumerate files matching glob pattern(s) |
| `lines` | `file` or `-` | Enumerate lines from a file or stdin |
| `range` | `start end` | Enumerate integers from start to end |
| `list` | `item...` | Enumerate literal items |

## Options

| Flag | Description |
|------|-------------|
| `--include <glob>` | Only include items matching glob |
| `--exclude <glob>` | Exclude items matching glob |
| `-0`, `--null` | NUL-delimited input/output |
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
