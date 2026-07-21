enumerate_version() {
  local ver="" date_str=""

  if git -C "$BASHUMERATE_ROOT" rev-parse --git-dir &>/dev/null; then
    ver=$(git -C "$BASHUMERATE_ROOT" describe --tags --match 'v*' 2>/dev/null)
    if [[ -z "$ver" ]]; then
      ver=$(git -C "$BASHUMERATE_ROOT" tag -l 'v*' 2>/dev/null | sort -V | tail -1)
    fi
    date_str=$(git -C "$BASHUMERATE_ROOT" log -1 --format=%cd --date=format:'%B %Y' 2>/dev/null)
  fi

  if [[ -z "$ver" && -f "$BASHUMERATE_ROOT/VERSION" ]]; then
    ver=$(<"$BASHUMERATE_ROOT/VERSION")
  fi

  ver="${ver#v}"
  : "${ver:=unknown}"
  : "${date_str:=$(date '+%B %Y')}"

  echo ' ⣇⡀ ⢀⣀ ⢀⣀ ⣇⡀ ⡀⢀ ⣀⣀  ⢀⡀ ⡀⣀ ⢀⣀ ⣰⡀ ⢀⡀'
  echo ' ⠧⠜ ⠣⠼ ⠭⠕ ⠇⠸ ⠣⠼ ⠇⠇⠇ ⠣⠭ ⠏  ⠣⠼ ⠘⠤ ⠣⠭'
  echo ''
  echo "bashumerate v$ver — $date_str"
  echo 'wallach-game'
}

enumerate_usage() {
  cat <<EOF
Usage: enumerate [options] -f <glob>... [--] [<command>]
       enumerate [options] -l <file|-|-> [--] [<command>]
       enumerate [options] -r <start> <end> [--] [<command>]
       enumerate [options] -L <item>... [--] [<command>]

Sources:
  -f, --files <glob>...   Enumerate files matching glob pattern(s)
  -l, --lines <file|-|->  Enumerate lines from a file (use "-" for stdin)
  -r, --range <start> <end> Enumerate integers from start to end (inclusive)
  -L, --list <item>...    Enumerate literal items

If <command> is given, it is executed for each item with {} replaced
by the item.  If omitted, items are printed to stdout, one per line.
Use -- to separate source args from the command.

Other options:
  --include <glob>  Only include items matching glob
  --exclude <glob>  Exclude items matching glob
  -0, --null        Use NUL delimiter for input/output
  -n, --dry-run     Print commands without executing them
  -p, --parallel    Execute commands in parallel
  -P, --max-procs N Limit parallel jobs (default: number of CPUs)
  -s, --speed       Speed mode — skip filters/dry-run/parallel, inline execution
  -v, --version     Show version
  -q, --quiet       Suppress error messages
  --help            Show this help

Examples:
  enumerate -f '*.sh' -- 'wc -l {}'
  enumerate -f '*.sh' -P 4 -p -- 'wc -l {}'
  enumerate -l /etc/hosts -- 'echo "Host: {}"'
  enumerate -r 1 10 -- 'echo "Number: {}"'
  enumerate -L apple banana cherry
  enumerate -n -L a b -- echo {} processed
  cat urls.txt | enumerate -l - -- 'curl -s {}'
EOF
}

enumerate_die() {
  [[ -z "$ENUMERATE_QUIET" ]] && echo "enumerate: $*" >&2
  exit 1
}

enumerate_warn() {
  [[ -z "$ENUMERATE_QUIET" ]] && echo "enumerate: $*" >&2
}

enumerate_exec_item() {
  local item="$1"
  local null_delim="$2"
  local dry_run="$3"
  shift 3
  local command=("$@")

  if [[ ${#command[@]} -eq 0 ]]; then
    if [[ -n "$null_delim" ]]; then
      printf '%s\0' "$item"
    else
      printf '%s\n' "$item"
    fi
    return 0
  fi

  if [[ -n "$dry_run" ]]; then
    if [[ ${#command[@]} -eq 1 ]]; then
      echo "${command[0]//\{\}/$item}"
    else
      local buf=()
      for token in "${command[@]}"; do
        buf+=("${token/\{\}/$item}")
      done
      echo "${buf[*]}"
    fi
    return 0
  fi

  if [[ ${#command[@]} -eq 1 ]]; then
    local script="${command[0]}"
    if [[ "$script" == ":" || "$script" == "true" ]]; then
      return 0
    fi
    if [[ "$script" != *\{\}* ]]; then
      eval "$script" || true
    else
      local _item="$item"
      script="${script//\{\}/\"\$_item\"}"
      eval "$script" || true
    fi
  else
    local cmd=()
    for token in "${command[@]}"; do
      if [[ "$token" == "{}" ]]; then
        cmd+=("$item")
      else
        cmd+=("${token/\{\}/$item}")
      fi
    done
    "${cmd[@]}" || true
  fi
}

enumerate_main() {
  local command=()
  local source_type=""
  local source_args=()
  local include_glob=""
  local exclude_glob=""
  local null_delim=""
  local dry_run=""
  local speed=""
  local parallel=""
  local max_procs=""
  ENUMERATE_QUIET=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --help|-h)
        enumerate_usage
        exit 0
        ;;
      -f|--files)
        source_type="files"; shift
        while [[ $# -gt 0 && "$1" != "--" ]]; do
          source_args+=("$1"); shift
        done
        ;;
      -l|--lines)
        source_type="lines"; shift
        source_args+=("${1:--}"); shift
        ;;
      -r|--range)
        source_type="range"; shift
        source_args+=("$1"); shift
        source_args+=("$1"); shift
        ;;
      -L|--list)
        source_type="list"; shift
        while [[ $# -gt 0 && "$1" != "--" ]]; do
          source_args+=("$1"); shift
        done
        ;;
      --include)
        shift; include_glob="$1"; shift
        ;;
      --exclude)
        shift; exclude_glob="$1"; shift
        ;;
      -0|--null)
        null_delim=1; shift
        ;;
      -n|--dry-run)
        dry_run=1; shift
        ;;
      -p|--parallel)
        parallel=1; shift
        ;;
      -P|--max-procs)
        parallel=1; shift
        if [[ $# -gt 0 && "$1" =~ ^[0-9]+$ ]]; then
          max_procs="$1"; shift
        fi
        ;;
      -s|--speed)
        speed=1; shift
        ;;
      -v|--version)
        enumerate_version
        exit 0
        ;;
      -q|--quiet)
        ENUMERATE_QUIET=1; shift
        ;;
      --)
        shift
        command=("$@")
        break
        ;;
      *)
        enumerate_die "unknown option or missing source flag: $1"
        ;;
    esac
  done

  if [[ -z "$source_type" ]]; then
    enumerate_usage >&2
    exit 1
  fi

  local fn="enumerate_source_${source_type}"
  if ! declare -F "$fn" &>/dev/null; then
    enumerate_die "unknown source type: $source_type"
  fi

  if [[ "$source_type" == "lines" && "${source_args[0]}" != "-" ]]; then
    if [[ ! -f "${source_args[0]}" ]]; then
      enumerate_die "file not found: ${source_args[0]}"
    fi
  fi

  ENUMERATE_NULL_INPUT="$null_delim"

  local item
  local failures=0
  local running=0

  if [[ -n "$speed" ]]; then
    # Speed mode: no function calls, no filters, no dry-run, no parallel
    if [[ "$source_type" == "list" ]]; then
      for item in "${source_args[@]}"; do
        if [[ ${#command[@]} -eq 0 ]]; then
          if [[ -n "$null_delim" ]]; then printf '%s\0' "$item"; else printf '%s\n' "$item"; fi
        elif [[ ${#command[@]} -eq 1 ]]; then
          local script="${command[0]}"
          if [[ "$script" != *\{\}* ]]; then
            eval "$script" || true
          else
            local _item="$item"
            eval "${script//\{\}/\"\$_item\"}" || true
          fi
        else
          local cmd=()
          for token in "${command[@]}"; do
            if [[ "$token" == "{}" ]]; then cmd+=("$item"); else cmd+=("${token/\{\}/$item}"); fi
          done
          "${cmd[@]}" || true
        fi
      done
    else
      while IFS= read -r -d '' item || [[ -n "$item" ]]; do
        if [[ ${#command[@]} -eq 0 ]]; then
          if [[ -n "$null_delim" ]]; then printf '%s\0' "$item"; else printf '%s\n' "$item"; fi
        elif [[ ${#command[@]} -eq 1 ]]; then
          local script="${command[0]}"
          if [[ "$script" != *\{\}* ]]; then
            eval "$script" || true
          else
            local _item="$item"
            eval "${script//\{\}/\"\$_item\"}" || true
          fi
        else
          local cmd=()
          for token in "${command[@]}"; do
            if [[ "$token" == "{}" ]]; then cmd+=("$item"); else cmd+=("${token/\{\}/$item}"); fi
          done
          "${cmd[@]}" || true
        fi
      done < <("$fn" "${source_args[@]}")
    fi
    return 0
  fi

  local process_item
  process_item() {
    local item="$1"
    if [[ -n "$include_glob" ]]; then
      case "$item" in
        $include_glob) ;;
        *) return ;;
      esac
    fi
    if [[ -n "$exclude_glob" ]]; then
      case "$item" in
        $exclude_glob) return ;;
      esac
    fi

    if [[ -n "$parallel" ]]; then
      (
        enumerate_exec_item "$item" "$null_delim" "$dry_run" "${command[@]}"
      ) &
      running=$((running + 1))

      if [[ $running -ge ${max_procs:-$(nproc)} ]]; then
        if ! wait -n 2>/dev/null; then
          failures=$((failures + 1))
        fi
        running=$((running - 1))
      fi
    else
      enumerate_exec_item "$item" "$null_delim" "$dry_run" "${command[@]}"
    fi
  }

  if [[ "$source_type" == "list" ]]; then
    for item in "${source_args[@]}"; do
      process_item "$item"
    done
  else
    while IFS= read -r -d '' item || [[ -n "$item" ]]; do
      process_item "$item"
    done < <("$fn" "${source_args[@]}")
  fi

  while [[ $running -gt 0 ]]; do
    if ! wait -n 2>/dev/null; then
      failures=$((failures + 1))
    fi
    running=$((running - 1))
  done

  return $failures
}

enumerate_source() {
  local type="$1"; shift
  local fn="enumerate_source_${type}"

  if declare -F "$fn" &>/dev/null; then
    "$fn" "$@"
  else
    enumerate_die "unknown source type: $type (try: files, lines, range, list)"
  fi
}

for _f in "$BASHUMERATE_ROOT/lib/enumerators/"*.sh; do
  [[ -f "$_f" ]] && source "$_f"
done
unset _f
