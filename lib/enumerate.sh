enumerate_usage() {
  cat <<EOF
Usage: enumerate <source> [source-args...] [-- <command>]

Sources:
  files <glob>...     Enumerate files matching glob pattern(s)
  lines <file>        Enumerate lines from a file (use "-" for stdin)
  range <start> <end> Enumerate integers from start to end (inclusive)
  list <item>...      Enumerate literal items

If <command> is given, it is executed for each item with {} replaced
by the item.  If omitted, items are printed to stdout, one per line.

Options:
  --include <glob>  Only include items matching glob
  --exclude <glob>  Exclude items matching glob
  -0, --null        Use NUL delimiter for input/output
  -q, --quiet       Suppress error messages
  --help            Show this help

Examples:
  enumerate files src/ -- 'wc -l {}'
  enumerate lines /etc/hosts -- 'echo "Host: {}"'
  enumerate range 1 10 -- 'echo "Number: {}"'
  enumerate list apple banana cherry
  cat urls.txt | enumerate lines - -- 'curl -s {}'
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
  local sources=()
  local include_glob=""
  local exclude_glob=""
  local null_delim=""
  local opts_done=""
  ENUMERATE_QUIET=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --help|-h)
        enumerate_usage
        exit 0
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
      -*)
        if [[ -n "$opts_done" ]]; then
          sources+=("$1"); shift
        else
          enumerate_die "unknown option: $1"
        fi
        ;;
      *)
        sources+=("$1"); shift
        opts_done=1
        ;;
    esac
  done

  [[ ${#sources[@]} -eq 0 ]] && { enumerate_usage >&2; exit 1; }

  local source_type="${sources[0]}"
  local source_args=("${sources[@]:1}")

  local fn="enumerate_source_${source_type}"
  if ! declare -F "$fn" &>/dev/null; then
    enumerate_die "unknown source type: $source_type (try: files, lines, range, list)"
  fi

  if [[ "$source_type" == "lines" && ${#source_args[@]} -gt 0 && "${source_args[0]}" != "-" ]]; then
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
