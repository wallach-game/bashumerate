enumerate_source_files() {
  if [[ $# -eq 0 ]]; then
    set -- "*"
  fi

  shopt -s nullglob
  local pattern f
  for pattern in "$@"; do
    if [[ -e "$pattern" || -L "$pattern" ]]; then
      printf '%s\0' "$pattern"
    else
      for f in $pattern; do
        printf '%s\0' "$f"
      done
    fi
  done
}
