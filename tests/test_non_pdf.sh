#!/usr/bin/env bash
set -euo pipefail

IMAGE="${IMAGE:-pdf2john}"
TMPDIR_LOCAL=$(mktemp -d)
trap 'rm -rf "$TMPDIR_LOCAL"' EXIT

echo "not a pdf" > "$TMPDIR_LOCAL/notapdf.txt"
# mktemp makes an owner-only folder; the container user must be able to read it
chmod 755 "$TMPDIR_LOCAL"

echo "[test_non_pdf] running container against a plain text file..."
status=0
output=$(docker run --rm \
  -v "$TMPDIR_LOCAL:/mount/target" \
  "$IMAGE" /app/pdf2john.pl /mount/target/notapdf.txt 2>"$TMPDIR_LOCAL/err") || status=$?

# The script must reject the file itself: exit 1, no output, a message on stderr
if [[ $status -ne 1 || -n "$output" ]] || ! grep -q '^Error: .*notapdf\.txt' "$TMPDIR_LOCAL/err"; then
  echo "FAIL: non-PDF input was not rejected (exit $status)"
  echo "  stdout: $output"
  cat "$TMPDIR_LOCAL/err"
  exit 1
fi

echo "PASS: non-PDF input rejected"
