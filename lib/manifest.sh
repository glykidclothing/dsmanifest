#!/usr/bin/env bash
# Shared helpers for dsmanifest. Sourced by bin/dsmanifest; not executed directly.

DSM_DEFAULT_CONFIG="config/dsmanifest.toml"
DSM_MANIFEST_HEADER="# dsmanifest 1"

dsm_log() {
  printf '%s\n' "$*" >&2
}

dsm_die() {
  dsm_log "error: $*"
  exit 1
}

dsm_trim() {
  local value=$1
  value=${value#"${value%%[![:space:]]*}"}
  value=${value%"${value##*[![:space:]]}"}
  printf '%s' "$value"
}

dsm_config_value() {
  local file=$1 key=$2 line value
  [ -r "$file" ] || dsm_die "cannot read config: $file"
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    case $line in
      "$key"*=*)
        value=$(dsm_trim "${line#*=}")
        value=${value#\"}
        value=${value%\"}
        printf '%s\n' "$value"
        return 0
        ;;
    esac
  done < "$file"
  return 1
}

dsm_resolve() {
  local config=$1 explicit=$2 key=$3 value
  if [ -n "$explicit" ]; then
    printf '%s\n' "$explicit"
    return 0
  fi
  value=$(dsm_config_value "$config" "$key") || dsm_die "missing key in config: $key"
  printf '%s\n' "$value"
}

dsm_hash() {
  local file=$1
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -- "$file" | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -- "$file" | cut -d' ' -f1
  else
    dsm_die "no sha256 tool on PATH"
  fi
}

dsm_size() {
  wc -c < "$1" | tr -d ' '
}

dsm_scan() {
  local config=$1 data=$2 out=$3
  local tmp count=0 rel
  [ -d "$data" ] || dsm_die "no such data dir: $data"
  tmp=$(mktemp "${TMPDIR:-/tmp}/dsmanifest.XXXXXX")
  printf '%s\n' "$DSM_MANIFEST_HEADER" > "$tmp"
  while IFS= read -r path; do
    rel=${path#"$data"/}
    printf '%s  %s  %s\n' "$(dsm_hash "$path")" "$(dsm_size "$path")" "$rel" >> "$tmp"
    count=$((count + 1))
  done < <(find "$data" -type f -not -path '*/.*' -print | LC_ALL=C sort)
  mv -- "$tmp" "$out"
  dsm_log "wrote $count entries to $out"
}

dsm_verify() {
  local data=$1 manifest=$2
  local expected size rel actual bad=0 total=0
  [ -r "$manifest" ] || dsm_die "manifest not found: $manifest"
  while read -r expected size rel; do
    case $expected in
      ''|'#'*) continue ;;
    esac
    total=$((total + 1))
    if [ ! -f "$data/$rel" ]; then
      dsm_log "missing $rel"
      bad=$((bad + 1))
      continue
    fi
    actual=$(dsm_hash "$data/$rel")
    if [ "$actual" != "$expected" ]; then
      dsm_log "drift $rel"
      bad=$((bad + 1))
    fi
  done < "$manifest"
  if [ "$bad" -gt 0 ]; then
    dsm_log "$bad of $total entries failed"
    return 1
  fi
  dsm_log "$total entries match"
  return 0
}

dsm_usage() {
  cat <<'EOF'
dsmanifest - hash dataset shards into a reproducible manifest

usage: dsmanifest <command> [options]

commands:
  scan     hash shards under data_dir and write the manifest
  verify   re-hash shards and compare them with the manifest
  help     print this text

options:
  --config PATH   config file (default: config/dsmanifest.toml)
  --data PATH     override data_dir
  --out PATH      override manifest (scan and verify)
EOF
}
