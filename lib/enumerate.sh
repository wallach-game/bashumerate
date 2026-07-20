enumerate_usage() {
  cat <<EOF
Usage: enumerate [options] -f <glob>... [-- <command>]
       enumerate [options] -l <file|-|-> [-- <command>]
       enumerate [options] -r <start> <end> [-- <command>]
       enumerate [options] -L <item>... [-- <command>]

Sources:
  -f, --files <glob>...   Enumerate files matching glob pattern(s)
  -l, --lines <file|-|->  Enumerate lines from a file (use "-" for stdin)
  -r, --range <start> <end> Enumerate integers from start to end (inclusive)
  -L, --list <item>...    Enumerate literal items

If <command> is given, it is executed for each item with {} replaced
by the item.  If omitted, items are printed to stdout, one per line.

Other options:
  --include <glob>  Only include items matching glob
  --exclude <glob>  Exclude items matching glob
  -0, --null        Use NUL delimiter for input/output
  -q, --quiet       Suppress error messages
  --help            Show this help

Examples:
  enumerate -f '*.sh' -- 'wc -l {}'
  enumerate -l /etc/hosts -- 'echo "Host: {}"'
  enumerate -r 1 10 -- 'echo "Number: {}"'
  enumerate -L apple banana cherry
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

enumerate_main() {
  local command=()
  local source_type=""
  local source_args=()
  local include_glob=""
  local exclude_glob=""
  local null_delim=""
  ENUMERATE_QUIET=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --help|-h)
        enumerate_usage
        exit 0
        ;;
      -f|--files)
        source_type="files"; shift
        while [[ $# -gt 0 && "$1" != "--" && "$1" != -* ]]; do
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

  local tmpfile
  tmpfile=$(mktemp) || enumerate_die "failed to create temp file"

  if ! "$fn" "${source_args[@]}" > "$tmpfile"; then
    rm -f "$tmpfile"
    exit $?
  fi

  local item
  while IFS= read -r -d '' item || [[ -n "$item" ]]; do
    if [[ -n "$include_glob" ]]; then
      case "$item" in
        $include_glob) ;;
        *) continue ;;
      esac
    fi
    if [[ -n "$exclude_glob" ]]; then
      case "$item" in
        $exclude_glob) continue ;;
      esac
    fi
    if [[ ${#command[@]} -eq 0 ]]; then
      if [[ -n "$null_delim" ]]; then
        printf '%s\0' "$item"
      else
        printf '%s\n' "$item"
      fi
    elif [[ ${#command[@]} -eq 1 ]]; then
      local script="${command[0]}"
      script="${script//\{\}/\"\$1\"}"
      bash -c "$script" enumerate "$item" || true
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
  done < "$tmpfile"
  rm -f "$tmpfile"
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
