#!/bin/bash
# Compare test32.php JIT on/off hashes; non-zero exit on mismatch.
set -e
PHP=${PHP:-/home/username/php84/install-jit/bin/php}
OPC=${OPC:-/home/username/php84/install-jit/lib/php/extensions/no-debug-non-zts-20240924/opcache.so}
T=${1:-/home/username/php84/test32.php}
ON=$($PHP -d zend_extension="$OPC" -d opcache.enable_cli=1 -d opcache.jit=tracing -d opcache.jit_buffer_size=128M "$T" 2>&1)
OFF=$($PHP -d zend_extension="$OPC" -d opcache.enable_cli=1 -d opcache.jit=off "$T" 2>&1)
echo "JIT_ON=$ON"
echo "JIT_OFF=$OFF"
if [ "$ON" != "$OFF" ]; then echo "MISMATCH"; exit 1; fi
echo "MATCH"; exit 0
