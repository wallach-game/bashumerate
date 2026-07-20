#!/usr/bin/env bash
BINS=bin/enumerate
DEPS='bats-core/bats-core'
BASH_COMPLETIONS=completions/enumerate
ZSH_COMPLETIONS=completions/_enumerate
LIBS=(
  lib/enumerate.sh
  lib/enumerators/files.sh
  lib/enumerators/lines.sh
  lib/enumerators/range.sh
  lib/enumerators/list.sh
)
