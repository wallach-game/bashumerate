enumerate_source_list() {
  local item
  for item in "$@"; do
    printf '%s\0' "$item"
  done
}
