#!/bin/bash
# Verify that a DynASM LoongArch instruction sequence encodes identically to GNU as.
# Usage: verify-encoding.sh "<dasm lines>" "<as lines>"
set -e
DASM="$1"
AS="$2"
IR=/home/username/php84/php-8.4.28/ext/opcache/jit/ir

cat > /tmp/verify.dasc << EOF
|.arch loongarch64
|.actionlist actions
|.globals labels
|.section code
$DASM
EOF
/tmp/php-minilua "$IR/dynasm/dynasm.lua" -o /tmp/verify.h /tmp/verify.dasc 2>&1

cat > /tmp/verify.s << EOF
.text
$AS
EOF
as -o /tmp/verify.o /tmp/verify.s 2>&1
echo "=== GNU as encoding ==="
objdump -d /tmp/verify.o | grep -E '^   [0-9a-f]' | awk '{print $2}' | tr '\n' ' '
echo
echo "=== DynASM action words (first bytes) ==="
grep -oE '0x[0-9a-f]{8}' /tmp/verify.h | head -20 | tr '\n' ' '
echo
