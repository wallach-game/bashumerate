enumerate_source_range() {
  local start="${1:?missing start}"
  local end="${2:?missing end}"

  local i
  for ((i = start; i <= end; i++)); do
    printf '%s\0' "$i"
  done
}
