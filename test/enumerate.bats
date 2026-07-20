setup() {
  export BASHUMERATE_ROOT="$BATS_TEST_DIRNAME/.."
  ENUMERATE="$BASHUMERATE_ROOT/bin/enumerate"
}

# --- list source ---

@test "list source enumerates items" {
  run "$ENUMERATE" list a b c
  [[ "$output" == $'a\nb\nc' ]]
}

@test "list source with single item" {
  run "$ENUMERATE" list hello
  [[ "$output" == "hello" ]]
}

@test "list source with empty list" {
  run "$ENUMERATE" list
  [[ -z "$output" ]]
}

# --- range source ---

@test "range source enumerates numbers" {
  run "$ENUMERATE" range 1 5
  [[ "$output" == $'1\n2\n3\n4\n5' ]]
}

@test "range source single number" {
  run "$ENUMERATE" range 5 5
  [[ "$output" == "5" ]]
}

@test "range source handles reverse" {
  run "$ENUMERATE" range 3 1
  [[ -z "$output" ]]
}

# --- files source ---

@test "files source enumerates matching files" {
  run "$ENUMERATE" files "$BASHUMERATE_ROOT/bin/*"
  [[ "$output" == "$BASHUMERATE_ROOT/bin/enumerate" ]]
}

@test "files source with no match yields empty" {
  run "$ENUMERATE" files "$BASHUMERATE_ROOT/nonexistent_glob_xyzzy/*"
  [[ -z "$output" ]]
}

@test "files source with multiple globs" {
  run "$ENUMERATE" files "$BASHUMERATE_ROOT/bin/enumerate" "$BASHUMERATE_ROOT/package.sh"
  [[ "$output" == "$BASHUMERATE_ROOT/bin/enumerate"$'\n'"$BASHUMERATE_ROOT/package.sh" ]]
}

# --- lines source ---

@test "lines source reads file" {
  run "$ENUMERATE" lines "$BASHUMERATE_ROOT/package.sh"
  [[ "${#lines[@]}" -gt 0 ]]
  [[ "${lines[0]}" == "#!/usr/bin/env bash" ]]
}

@test "lines source reads stdin" {
  result=$(echo -e "foo\nbar" | "$ENUMERATE" lines -)
  [[ "$result" == $'foo\nbar' ]]
}

@test "lines source errors on missing file" {
  run "$ENUMERATE" lines /tmp/nonexistent_file_xyzzy
  [[ "$status" -ne 0 ]]
}

# --- exec mode ---

@test "exec mode with multi-arg command" {
  result=$("$ENUMERATE" list a b -- echo {} processed)
  [[ "$result" == $'a processed\nb processed' ]]
}

@test "exec mode with template string" {
  result=$("$ENUMERATE" list a b -- 'echo "item: {}"')
  [[ "$result" == $'item: a\nitem: b' ]]
}

@test "exec mode preserves item with spaces" {
  result=$("$ENUMERATE" list "hello world" -- 'echo "item: {}"')
  [[ "$result" == "item: hello world" ]]
}

@test "exec mode with range and command" {
  result=$("$ENUMERATE" range 1 3 -- 'printf "n=%d\n" {}')
  [[ "$result" == $'n=1\nn=2\nn=3' ]]
}

@test "exec mode with files and command" {
  run "$ENUMERATE" files "$BASHUMERATE_ROOT/package.sh" -- wc -l
  [[ "$status" -eq 0 ]]
  [[ "$output" =~ [0-9] ]]
}

@test "exec mode with lines and command" {
  result=$(echo -e "hello\nworld" | "$ENUMERATE" lines - -- 'echo {}!')
  [[ "$result" == $'hello!\nworld!' ]]
}

# --- pipe mode ---

@test "pipe mode lists items to stdout" {
  run "$ENUMERATE" list x y z
  [[ "$output" == $'x\ny\nz' ]]
}

@test "pipe mode can be chained into xargs" {
  result=$("$ENUMERATE" list a b c | xargs -I {} echo "got: {}")
  [[ "$result" == $'got: a\ngot: b\ngot: c' ]]
}

# --- filters ---

@test "--include filter includes only matching" {
  run "$ENUMERATE" --include "*.sh" files "$BASHUMERATE_ROOT/package.sh" "$BASHUMERATE_ROOT/bin/enumerate"
  [[ "$output" == "$BASHUMERATE_ROOT/package.sh" ]]
}

@test "--exclude filter excludes matching" {
  run "$ENUMERATE" --exclude "*.sh" files "$BASHUMERATE_ROOT/package.sh" "$BASHUMERATE_ROOT/bin/enumerate"
  [[ "$output" == "$BASHUMERATE_ROOT/bin/enumerate" ]]
}

@test "--include and --exclude together" {
  run "$ENUMERATE" --include "*.sh" --exclude "*/package*" files "$BASHUMERATE_ROOT/"*.sh "$BASHUMERATE_ROOT/"*
  [[ -z "$output" ]]
}

# --- null delimiter ---

@test "--null outputs NUL-separated items" {
  result=$("$ENUMERATE" -0 list a b | od -An -tc)
  [[ "$result" == *"a  \\0"* ]]
  [[ "$result" == *"b  \\0"* ]]
}

# --- quiet mode ---

@test "--quiet suppresses errors" {
  run "$ENUMERATE" -q lines /tmp/nonexistent_xyzzy
  [[ "$status" -ne 0 ]]
  [[ -z "$output" ]]
}

# --- error handling ---

@test "errors on unknown source type" {
  run "$ENUMERATE" nonexistent 2>&1
  [[ "$status" -ne 0 ]]
  [[ "$output" =~ "unknown source type" ]]
}

@test "errors on unknown option" {
  run "$ENUMERATE" --bogus list a 2>&1
  [[ "$status" -ne 0 ]]
  [[ "$output" =~ "unknown option" ]]
}

@test "errors when no arguments" {
  run "$ENUMERATE" 2>&1
  [[ "$status" -ne 0 ]]
  [[ "$output" =~ "Usage" ]]
}

@test "--help prints usage" {
  run "$ENUMERATE" --help
  [[ "$status" -eq 0 ]]
  [[ "$output" =~ "Usage" ]]
}

# --- edge cases ---

@test "items with special characters in template" {
  result=$("$ENUMERATE" list '$var' -- 'echo {}')
  [[ "$result" == '$var' ]]
}

@test "{} placeholder at start of argument" {
  result=$("$ENUMERATE" list foo -- echo '{} bar')
  [[ "$result" == "foo bar" ]]
}

@test "{} placeholder in middle of argument" {
  result=$("$ENUMERATE" list foo -- echo 'pre{}post')
  [[ "$result" == "prefoopost" ]]
}

@test "multiple {} placeholders in one command" {
  result=$("$ENUMERATE" list X -- 'echo {} {} {}')
  [[ "$result" == "X X X" ]]
}

@test "command failure does not halt enumeration" {
  run "$ENUMERATE" list a b -- 'false'
  [[ "$status" -eq 0 ]]
}
