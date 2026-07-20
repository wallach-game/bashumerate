enumerate_source_lines() {
  local file="${1:--}"

  if [[ "$file" == "-" ]]; then
    file="/dev/stdin"
  elif [[ ! -f "$file" ]]; then
    enumerate_die "file not found: $file"
  fi

  while IFS= read -r line; do
    printf '%s\0' "$line"
  done < "$file"
}
