#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TOOL="$ROOT/bin/dsmanifest"
work=$(mktemp -d "${TMPDIR:-/tmp}/dsmanifest-test.XXXXXX")
trap 'rm -rf "$work"' EXIT

fails=0
check() {
  local name=$1 want=$2 got=$3
  if [ "$want" = "$got" ]; then
    printf 'ok   %s\n' "$name"
  else
    printf 'FAIL %s want=%s got=%s\n' "$name" "$want" "$got"
    fails=$((fails + 1))
  fi
}

mkdir -p "$work/data/sub"
printf 'alpha\n' > "$work/data/a.txt"
printf 'beta\n' > "$work/data/sub/b.bin"

cat > "$work/dsmanifest.toml" <<EOF
data_dir = "$work/data"
manifest = "$work/manifest.txt"
EOF

"$TOOL" scan --config "$work/dsmanifest.toml" 2>/dev/null
check "manifest written" yes "$([ -s "$work/manifest.txt" ] && echo yes || echo no)"
check "entry count" 2 "$(grep -vc '^#' "$work/manifest.txt")"

rc=0
"$TOOL" verify --config "$work/dsmanifest.toml" 2>/dev/null || rc=$?
check "clean verify" 0 "$rc"

printf 'tampered\n' >> "$work/data/a.txt"
rc=0
"$TOOL" verify --config "$work/dsmanifest.toml" 2>/dev/null || rc=$?
check "drift detected" 1 "$rc"

rm -f "$work/data/sub/b.bin"
rc=0
"$TOOL" verify --config "$work/dsmanifest.toml" 2>/dev/null || rc=$?
check "missing shard" 1 "$rc"

if [ "$fails" -gt 0 ]; then
  printf '%d check(s) failed\n' "$fails" >&2
  exit 1
fi
printf 'all checks passed\n'
