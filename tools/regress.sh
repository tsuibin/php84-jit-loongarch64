#!/bin/bash
# PHP Zend JIT LoongArch64 regression harness.
# Bit cases compare actual numeric values between JIT on/off; prefix match is not enough.
PHP=${PHP:-/home/username/php84/install-jit/bin/php}
OPC=${OPC:-/home/username/php84/install-jit/lib/php/extensions/no-debug-non-zts-20240924/opcache.so}
BITFILE=${BITFILE:-/home/username/php84/repro-bit.php}
BASE="-d zend_extension=$OPC -d opcache.enable_cli=1"
fail=0
extract_r() { grep -oE 'r=[0-9]+' | head -1 | cut -d= -f2; }

run_bit_case() {
  local mode=$1 extra=$2 name=$3
  local off on
  off=$(timeout 20 $PHP $BASE -d opcache.jit=off "$BITFILE" 2>&1 | extract_r)
  on=$(timeout 20 $PHP $BASE -d opcache.jit=$mode -d opcache.jit_buffer_size=128M $extra "$BITFILE" 2>&1 | extract_r)
  if [ "$mode" = "function" ]; then
    if [ -z "$on" ]; then echo "FAIL $name: function mode produced no value (timeout/crash), off=$off"; fail=1; return; fi
  fi
  if [ -z "$off" ] || [ -z "$on" ]; then echo "FAIL $name: missing value off=$off on=$on"; fail=1; return; fi
  if [ "$off" != "$on" ]; then echo "FAIL $name: JIT off r=$off, JIT $mode r=$on"; fail=1; return; fi
  echo "PASS $name: off=$off $mode=$on"
}

run_bit_case tracing "" bit/tracing
run_bit_case function "-d max_execution_time=20" bit/function

exit $fail
