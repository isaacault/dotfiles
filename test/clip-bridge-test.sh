#!/bin/bash
# SPDX-License-Identifier: MIT
# clip-bridge without a clipboard or SSH: the Mac server runs against a stub
# osascript, behind a stand-in for launchd that hands it each connection on
# stdin/stdout, and the xclip stand-in asks it through that socket, as it
# would through an SSH-forwarded one. Needs python3. Prints CLIP-BRIDGE OK.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$SRC/clip-bridge/.local/share/clip-bridge"
W="$(mktemp -d "${TMPDIR:-/tmp}/cb.XXXXXX")"
server_pid=
cleanup() {
  if [ -n "$server_pid" ]; then { kill "$server_pid" && wait "$server_pid"; } 2>/dev/null || true; fi
  rm -rf "$W"
}
trap cleanup EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$W/stub" "$W/real"
python3 - "$W/image.png" <<'PY'
import struct, sys, zlib
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 0, 0, 0, 0)) \
    + chunk(b"IDAT", zlib.compress(b"\x00\x00")) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PY

# Stub osascript: "has an image" when $W/has-image exists; a write request
# copies the test PNG to the path in the script. Records each call.
cat >"$W/stub/osascript" <<STUB
#!/bin/bash
echo call >>"$W/osascript-calls"
script="\$*"
if [[ \$script == *'return "yes"'* ]]; then
  [ -e "$W/has-image" ] && echo yes || echo no
elif [[ \$script =~ POSIX\ file\ \"([^\"]+)\" ]]; then
  [ -e "$W/has-image" ] || exit 1
  cp "$W/image.png" "\${BASH_REMATCH[1]}"
else
  exit 1
fi
STUB
# Stand-in for the real xclip: records how it was called.
cat >"$W/real/xclip" <<STUB
#!/bin/sh
echo "real xclip \$*" >>"$W/real-calls"
echo "real-xclip-output"
STUB
chmod +x "$W/stub/osascript" "$W/real/xclip"

# The server end, as launchd runs it: one serve process per connection.
SOCK="$W/clip.sock"
PATH="$W/stub:$PATH" python3 - "$SOCK" "$PKG/serve" <<'PY' &
import os, socket, subprocess, sys
srv = socket.socket(socket.AF_UNIX)
srv.bind(sys.argv[1]); srv.listen(8)
while True:
    conn, _ = srv.accept()
    subprocess.Popen([sys.argv[2]], stdin=conn.fileno(), stdout=conn.fileno()).wait()
    conn.close()
PY
server_pid=$!
for _ in $(seq 50); do [ -S "$SOCK" ] && break; sleep 0.1; done
[ -S "$SOCK" ] || fail "test server did not start"

XCLIP="$PKG/bin/xclip"
run() { CLIP_BRIDGE_SOCK="$SOCK" PATH="$PKG/bin:$W/real:$PATH" "$XCLIP" "$@"; }

# 1. an image on the clipboard: both of Claude Code's reads come from the bridge
touch "$W/has-image"
[ "$(run -selection clipboard -t TARGETS -o)" = image/png ] || fail "TARGETS did not list image/png"
run -selection clipboard -t image/png -o >"$W/got.png"
cmp -s "$W/got.png" "$W/image.png" || fail "the PNG did not come through byte for byte"
[ ! -e "$W/real-calls" ] || fail "the real xclip was asked for an image the bridge had"

# 2. no image: the same reads go to the real xclip
rm -f "$W/has-image"
[ "$(run -selection clipboard -t TARGETS -o)" = real-xclip-output ] || fail "TARGETS without an image did not fall back"
[ "$(run -selection clipboard -t image/png -o)" = real-xclip-output ] || fail "image read without an image did not fall back"

# 3. anything else, copying included, never reaches the bridge
: >"$W/osascript-calls"
echo hi | run -in -selection clipboard >/dev/null
run -selection clipboard -t text/plain -o >/dev/null
run -selection primary -t TARGETS -o >/dev/null
[ ! -s "$W/osascript-calls" ] || fail "a copy or text read reached the clipboard"
grep -q -- 'real xclip -in -selection clipboard' "$W/real-calls" || fail "a copy was not passed to the real xclip"

# 4. no bridge forwarded here: straight to the real xclip
CLIP_BRIDGE_SOCK="$W/absent.sock" PATH="$PKG/bin:$W/real:$PATH" "$XCLIP" -selection clipboard -t TARGETS -o |
  grep -q real-xclip-output || fail "with no socket the real xclip was not used"

# 5. no real xclip installed either: a clean "not installed" failure
set +e
CLIP_BRIDGE_SOCK="$W/absent.sock" PATH="$PKG/bin:/usr/bin:/bin" "$XCLIP" -o >/dev/null 2>&1
rc=$?
set -e
[ "$rc" = 127 ] || fail "with no real xclip the exit status was $rc, not 127"

echo "CLIP-BRIDGE OK"
