#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cc -std=c11 -Wall -Wextra -Werror -pedantic -IShared Shared/Rules.c Tests/RulesTests.c -o "$out/test"
"$out/test"
cc -std=c11 -Wall -Wextra -Werror -pedantic -IShared Shared/Rules.c Tests/SequenceTests.c -o "$out/seq"
"$out/seq"
