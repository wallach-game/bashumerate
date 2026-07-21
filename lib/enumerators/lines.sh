enumerate_source_lines() {
  local file="${1:--}"

  if [[ "$file" == "-" ]]; then
    file="/dev/stdin"
  elif [[ ! -f "$file" ]]; then
    enumerate_die "file not found: $file"
  fi

  if [[ -n "$ENUMERATE_NULL_INPUT" ]]; then
    while IFS= read -r -d '' line; do
      printf '%s\0' "$line"
    done < "$file"
  else
    while IFS= read -r line; do
      printf '%s\0' "$line"
    done < "$file"
  fi
}
