setup() {
  export BASHUMERATE_ROOT="$BATS_TEST_DIRNAME/.."
  ENUMERATE="$BASHUMERATE_ROOT/bin/enumerate"
}

# --- list source ---

@test "list source enumerates items" {
  run "$ENUMERATE" -L a b c
  [[ "$output" == $'a\nb\nc' ]]
}

@test "list source with single item" {
  run "$ENUMERATE" -L hello
  [[ "$output" == "hello" ]]
}

@test "list source with empty list" {
  run "$ENUMERATE" -L
  [[ -z "$output" ]]
}

# --- range source ---

@test "range source enumerates numbers" {
  run "$ENUMERATE" -r 1 5
  [[ "$output" == $'1\n2\n3\n4\n5' ]]
}

@test "range source single number" {
  run "$ENUMERATE" -r 5 5
  [[ "$output" == "5" ]]
}

@test "range source handles reverse" {
  run "$ENUMERATE" -r 3 1
  [[ -z "$output" ]]
}

# --- files source ---

@test "files source enumerates matching files" {
  run "$ENUMERATE" -f "$BASHUMERATE_ROOT/bin/*"
  [[ "$output" == "$BASHUMERATE_ROOT/bin/enumerate" ]]
}

@test "files source with no match yields empty" {
  run "$ENUMERATE" -f "$BASHUMERATE_ROOT/nonexistent_glob_xyzzy/*"
  [[ -z "$output" ]]
}

@test "files source with multiple globs" {
  run "$ENUMERATE" -f "$BASHUMERATE_ROOT/bin/enumerate" "$BASHUMERATE_ROOT/package.sh"
  [[ "$output" == "$BASHUMERATE_ROOT/bin/enumerate"$'\n'"$BASHUMERATE_ROOT/package.sh" ]]
}

# --- lines source ---

@test "lines source reads file" {
  run "$ENUMERATE" -l "$BASHUMERATE_ROOT/package.sh"
  [[ "${#lines[@]}" -gt 0 ]]
  [[ "${lines[0]}" == "#!/usr/bin/env bash" ]]
}

@test "lines source reads stdin" {
  result=$(echo -e "foo\nbar" | "$ENUMERATE" -l -)
  [[ "$result" == $'foo\nbar' ]]
}

@test "lines source errors on missing file" {
  run "$ENUMERATE" -l /tmp/nonexistent_file_xyzzy
  [[ "$status" -ne 0 ]]
}

# --- exec mode ---

@test "exec mode with multi-arg command" {
  result=$("$ENUMERATE" -L a b -- echo {} processed)
  [[ "$result" == $'a processed\nb processed' ]]
}

@test "exec mode with template string" {
  result=$("$ENUMERATE" -L a b -- 'echo "item: {}"')
  [[ "$result" == $'item: a\nitem: b' ]]
}

@test "exec mode preserves item with spaces" {
  result=$("$ENUMERATE" -L "hello world" -- 'echo "item: {}"')
  [[ "$result" == "item: hello world" ]]
}

@test "exec mode with range and command" {
  result=$("$ENUMERATE" -r 1 3 -- 'printf "n=%d\n" {}')
  [[ "$result" == $'n=1\nn=2\nn=3' ]]
}

@test "exec mode with files and command" {
  run "$ENUMERATE" -f "$BASHUMERATE_ROOT/package.sh" -- wc -l
  [[ "$status" -eq 0 ]]
  [[ "$output" =~ [0-9] ]]
}

@test "exec mode with lines and command" {
  result=$(echo -e "hello\nworld" | "$ENUMERATE" -l - -- 'echo {}!')
  [[ "$result" == $'hello!\nworld!' ]]
}

# --- pipe mode ---

@test "pipe mode lists items to stdout" {
  run "$ENUMERATE" -L x y z
  [[ "$output" == $'x\ny\nz' ]]
}

@test "pipe mode can be chained into xargs" {
  result=$("$ENUMERATE" -L a b c | xargs -I {} echo "got: {}")
  [[ "$result" == $'got: a\ngot: b\ngot: c' ]]
}

# --- filters ---

@test "--include filter includes only matching" {
  run "$ENUMERATE" --include "*.sh" -f "$BASHUMERATE_ROOT/package.sh" "$BASHUMERATE_ROOT/bin/enumerate"
  [[ "$output" == "$BASHUMERATE_ROOT/package.sh" ]]
}

@test "--exclude filter excludes matching" {
  run "$ENUMERATE" --exclude "*.sh" -f "$BASHUMERATE_ROOT/package.sh" "$BASHUMERATE_ROOT/bin/enumerate"
  [[ "$output" == "$BASHUMERATE_ROOT/bin/enumerate" ]]
}

@test "--include and --exclude together" {
  run "$ENUMERATE" --include "*.sh" --exclude "*/package*" -f "$BASHUMERATE_ROOT/"*.sh "$BASHUMERATE_ROOT/"*
  [[ -z "$output" ]]
}

# --- null delimiter ---

@test "--null outputs NUL-separated items" {
  result=$("$ENUMERATE" -0 -L a b | od -An -tc)
  [[ "$result" == *"a  \\0"* ]]
  [[ "$result" == *"b  \\0"* ]]
}

# --- quiet mode ---

@test "--quiet suppresses errors" {
  run "$ENUMERATE" -q -l /tmp/nonexistent_xyzzy
  [[ "$status" -ne 0 ]]
  [[ -z "$output" ]]
}

# --- error handling ---

@test "errors on unknown flag" {
  run "$ENUMERATE" -Z 2>&1
  [[ "$status" -ne 0 ]]
  [[ "$output" =~ "unknown option" ]]
}

@test "errors on unknown long option" {
  run "$ENUMERATE" --bogus -L a 2>&1
  [[ "$status" -ne 0 ]]
  [[ "$output" =~ "unknown option" ]]
}

@test "errors when no source flag given" {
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
  result=$("$ENUMERATE" -L '$var' -- 'echo {}')
  [[ "$result" == '$var' ]]
}

@test "{} placeholder at start of argument" {
  result=$("$ENUMERATE" -L foo -- echo '{} bar')
  [[ "$result" == "foo bar" ]]
}

@test "{} placeholder in middle of argument" {
  result=$("$ENUMERATE" -L foo -- echo 'pre{}post')
  [[ "$result" == "prefoopost" ]]
}

@test "multiple {} placeholders in one command" {
  result=$("$ENUMERATE" -L X -- 'echo {} {} {}')
  [[ "$result" == "X X X" ]]
}

@test "command failure does not halt enumeration" {
  run "$ENUMERATE" -L a b -- 'false'
  [[ "$status" -eq 0 ]]
}

# --- dry-run mode ---

@test "--dry-run prints commands without executing" {
  run "$ENUMERATE" -n -L a b -- echo {} processed
  [[ "$status" -eq 0 ]]
  [[ "$output" == $'echo a processed\necho b processed' ]]
}

@test "--dry-run with single template" {
  run "$ENUMERATE" -n -L a -- 'echo "item: {}"'
  [[ "$output" == "echo \"item: a\"" ]]
}

@test "--dry-run short flag -n" {
  run "$ENUMERATE" -n -L x y -- 'echo {}'
  [[ "$output" == $'echo x\necho y' ]]
}

# --- parallel mode ---

@test "--parallel executes commands for all items" {
  result=$("$ENUMERATE" -p -P 4 -L a b c d -- echo {} processed 2>/dev/null | sort)
  [[ "$result" == $'a processed\nb processed\nc processed\nd processed' ]]
}

@test "--parallel with -P limiting concurrency" {
  result=$("$ENUMERATE" -p -P 2 -L w x y z -- echo {} done 2>/dev/null | sort)
  [[ "$result" == $'w done\nx done\ny done\nz done' ]]
}

@test "--parallel short flag -p" {
  result=$("$ENUMERATE" -p -L 1 2 -- echo {} 2>/dev/null | sort)
  [[ "$result" == $'1\n2' ]]
}

# --- filenames with leading - ---

@test "files source handles filenames starting with -" {
  touch /tmp/bashumerate-test-minus-file
  run "$ENUMERATE" -f /tmp/bashumerate-test-minus-file
  rm -f /tmp/bashumerate-test-minus-file
  [[ "$output" == "/tmp/bashumerate-test-minus-file" ]]
}

# --- filenames with spaces ---

@test "files source handles filenames with spaces" {
  touch "/tmp/bashumerate test space.txt"
  run "$ENUMERATE" -f "/tmp/bashumerate test space.txt"
  rm -f "/tmp/bashumerate test space.txt"
  [[ "$output" == "/tmp/bashumerate test space.txt" ]]
}

# --- NUL input for lines ---

@test "lines source reads NUL-delimited input with -0" {
  result=$(printf 'hello\0world\0' | "$ENUMERATE" -0 -l - -- 'echo {}!')
  [[ "$result" == $'hello!\nworld!' ]]
}

@test "lines source reads NUL-delimited input without command" {
  result=$(printf 'a\0b\0c\0' | "$ENUMERATE" -0 -l - | od -An -tc)
  [[ "$result" == *"a  \\0"* ]]
  [[ "$result" == *"b  \\0"* ]]
  [[ "$result" == *"c  \\0"* ]]
}

# --- stream behavior (no temp file needed, large input) ---

@test "stream handles large range without temp file" {
  result=$("$ENUMERATE" -r 1 5000 -- echo {} | wc -l)
  [[ "$result" == "5000" ]]
}

# --- speed mode ---

@test "--speed mode basic execution" {
  run "$ENUMERATE" -s -L a b c
  [[ "$output" == $'a\nb\nc' ]]
}

@test "--speed mode with command" {
  result=$("$ENUMERATE" -s -L x y z -- echo {} processed)
  [[ "$result" == $'x processed\ny processed\nz processed' ]]
}

@test "--speed mode short flag -s" {
  result=$("$ENUMERATE" -s -L 1 2 3 -- echo item {})
  [[ "$result" == $'item 1\nitem 2\nitem 3' ]]
}

@test "--speed mode with range source" {
  result=$("$ENUMERATE" -s -r 1 4 -- echo n{})
  [[ "$result" == $'n1\nn2\nn3\nn4' ]]
}

@test "--speed mode with template string" {
  result=$("$ENUMERATE" -s -L hello world -- 'echo "got: {}"')
  [[ "$result" == $'got: hello\ngot: world' ]]
}
