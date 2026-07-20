enumerate_source_files() {
  local glob
  if [[ $# -eq 0 ]]; then
    glob="*"
  fi

  shopt -s nullglob
  local pattern f
  for pattern in "$@"; do
    for f in $pattern; do
      printf '%s\0' "$f"
    done
  done
}
