#!/usr/bin/env bash
set -euo pipefail

scope=$1
shift
build=(docker buildx build --builder ci --cache-to "type=gha,scope=$scope,mode=max,ignore-error=true")
imports=(--cache-from "type=gha,scope=$scope")

# Forgejo Runner #1741: GC can remove a layer between lookup and download.
log=$(mktemp)
trap 'rm -f "$log"' EXIT
run() {
  # The proxy URL includes a per-job credential.
  "${build[@]}" "$@" 2>&1 | sed -uE 's@https?://[^[:space:]]*/_apis/artifactcache/@[cache]/_apis/artifactcache/@g'
}

if run "${imports[@]}" "$@" | tee "$log"; then
  exit 0
else
  status=$?
fi
if ! grep -Eq '^ERROR: .*404 .*/_apis/artifactcache/artifacts/[0-9]+' "$log"; then
  exit "$status"
fi
echo '::warning::Forgejo evicted a cache layer. Retrying once without cache imports.'
run --no-cache "$@"
