#!/bin/bash
# Apply LoongArch64 JIT build-system patches to PHP 8.4 source tree.
# Idempotent: safe to re-run (backups .bak-loongarch made once).
set -e
PHP=/home/username/php84/php-8.4.28
cd "$PHP"

bak() { local f=$1; [ -f "$f.bak-loongarch" ] || cp "$f" "$f.bak-loongarch"; }

# 1) config.m4: add loongarch64 to JIT arch whitelist + DASM_ARCH mapping
bak ext/opcache/config.m4
python3 << 'PY'
f='/home/username/php84/php-8.4.28/ext/opcache/config.m4'
s=open(f).read()
# JIT whitelist: i[34567]86*|x86*|aarch64|amd64 -> add loongarch64
old='[[i[34567]86*|x86*|aarch64|amd64]],'
new='[[i[34567]86*|x86*|aarch64|amd64|loongarch64]],'
if old in s and 'loongarch64]],' not in s:
    s=s.replace(old,new,1)
# DASM_ARCH case: add loongarch64 branch after aarch64
old='''      [aarch64*], [
        IR_TARGET=IR_TARGET_AARCH64
        DASM_ARCH="aarch64"
      ])'''
new='''      [aarch64*], [
        IR_TARGET=IR_TARGET_AARCH64
        DASM_ARCH="aarch64"
      ],
      [loongarch64*], [
        IR_TARGET=IR_TARGET_LOONGARCH64
        DASM_FLAGS="-D LOONGARCH64=1"
        DASM_ARCH="loongarch64"
      ])'''
if old in s and 'IR_TARGET_LOONGARCH64' not in s:
    s=s.replace(old,new,1)
open(f,'w').write(s)
print('config.m4 patched')
PY

# 2) ir.h: target auto-detection + IR_TARGET string
bak ext/opcache/jit/ir/ir.h
python3 << 'PY'
f='/home/username/php84/php-8.4.28/ext/opcache/jit/ir/ir.h'
s=open(f).read()
old='#if !defined(IR_TARGET_X86) && !defined(IR_TARGET_X64) && !defined(IR_TARGET_AARCH64)'
new='#if !defined(IR_TARGET_X86) && !defined(IR_TARGET_X64) && !defined(IR_TARGET_AARCH64) && !defined(IR_TARGET_LOONGARCH64)'
if old in s: s=s.replace(old,new,1)
old='# elif defined(__aarch64__) || defined(_M_ARM64)\n#  define IR_TARGET_AARCH64'
new='# elif defined(__aarch64__) || defined(_M_ARM64)\n#  define IR_TARGET_AARCH64\n# elif defined(__loongarch_lp64)\n#  define IR_TARGET_LOONGARCH64'
if old in s and 'IR_TARGET_LOONGARCH64' not in s: s=s.replace(old,new,1)
old='#elif defined(IR_TARGET_AARCH64)\n# define IR_TARGET "aarch64"'
new='#elif defined(IR_TARGET_AARCH64)\n# define IR_TARGET "aarch64"\n#elif defined(IR_TARGET_LOONGARCH64)\n# define IR_TARGET "loongarch64"'
if old in s: s=s.replace(old,new,1)
open(f,'w').write(s)
print('ir.h patched')
PY

# 3) ir_emit.c: include loongarch header
bak ext/opcache/jit/ir/ir_emit.c
python3 << 'PY'
f='/home/username/php84/php-8.4.28/ext/opcache/jit/ir/ir_emit.c'
s=open(f).read()
old='''#elif defined(IR_TARGET_AARCH64)
# include "ir_emit_aarch64.h"
#else'''
new='''#elif defined(IR_TARGET_AARCH64)
# include "ir_emit_aarch64.h"
#elif defined(IR_TARGET_LOONGARCH64)
# include "ir_emit_loongarch64.h"
#else'''
if old in s and 'ir_emit_loongarch64.h' not in s: s=s.replace(old,new,1)
# DASM header include
old='''#elif defined(IR_TARGET_AARCH64)
# include "dynasm/dasm_proto.h"
static int ir_add_veneer(dasm_State *Dst, void *buffer, uint32_t ins, int *b, uint32_t *cp, ptrdiff_t offset);
# define DASM_ADD_VENEER ir_add_veneer
# include "dynasm/dasm_arm64.h"
#else'''
new='''#elif defined(IR_TARGET_AARCH64)
# include "dynasm/dasm_proto.h"
static int ir_add_veneer(dasm_State *Dst, void *buffer, uint32_t ins, int *b, uint32_t *cp, ptrdiff_t offset);
# define DASM_ADD_VENEER ir_add_veneer
# include "dynasm/dasm_arm64.h"
#elif defined(IR_TARGET_LOONGARCH64)
# include "dynasm/dasm_proto.h"
# include "dynasm/dasm_loongarch64.h"
#else'''
if old in s and 'dasm_loongarch64.h' not in s: s=s.replace(old,new,1)
open(f,'w').write(s)
print('ir_emit.c patched')
PY

echo "=== build-system patches applied ==="
grep -n 'IR_TARGET_LOONGARCH64' ext/opcache/config.m4 ext/opcache/jit/ir/ir.h ext/opcache/jit/ir/ir_emit.c | head

# 5) configure (generated file — patch directly since autoconf unavailable)
bak configure
python3 << 'PY'
f='configure'
s=open(f).read()
old='  i[34567]86*|x86*|aarch64|amd64) :\n     ;; #('
new='  i[34567]86*|x86*|aarch64|amd64|loongarch64) :\n     ;; #('
if old in s and 'amd64|loongarch64)' not in s: s=s.replace(old,new,1)
old='''  aarch64*) :

        IR_TARGET=IR_TARGET_AARCH64
        DASM_ARCH="aarch64"
       ;; #('''
new='''  aarch64*) :

        IR_TARGET=IR_TARGET_AARCH64
        DASM_ARCH="aarch64"
       ;; #(
  loongarch64*) :

        IR_TARGET=IR_TARGET_LOONGARCH64
        DASM_ARCH="loongarch64"
       ;; #('''
if old in s and 'IR_TARGET_LOONGARCH64' not in s: s=s.replace(old,new,1)
open(f,'w').write(s)
print('configure patched')
PY

# 6) zend_jit.h / ir_dump.c / ir_ra.c / zend_jit_ir.c target gates
bak ext/opcache/jit/zend_jit.h
sed -i 's/#elif defined (__aarch64__)/#elif defined (__aarch64__) || defined(__loongarch_lp64)/' ext/opcache/jit/zend_jit.h

for f in ext/opcache/jit/ir/ir_dump.c ext/opcache/jit/ir/ir_ra.c; do
  bak "$f"
  python3 - "$f" << 'PY'
import sys
f=sys.argv[1]; s=open(f).read()
old='#elif defined(IR_TARGET_AARCH64)\n# include "ir_aarch64.h"\n#else'
new='#elif defined(IR_TARGET_AARCH64)\n# include "ir_aarch64.h"\n#elif defined(IR_TARGET_LOONGARCH64)\n# include "ir_loongarch64.h"\n#else'
if old in s: s=s.replace(old,new,1)
open(f,'w').write(s)
print('patched',f)
PY
done

bak ext/opcache/jit/zend_jit_ir.c
python3 << 'PY'
f='ext/opcache/jit/zend_jit_ir.c'
s=open(f).read()
marker='''# define IR_REGSET_PRESERVED ((1<<19) | (1<<20) | (1<<21) | (1<<22) | (1<<23) | \\
                              (1<<24) | (1<<25) | (1<<26) | (1<<27) | (1<<28)) /* all preserved registers */
#else
# error "Unknown IR target"
#endif'''
addition='''# define IR_REGSET_PRESERVED ((1<<19) | (1<<20) | (1<<21) | (1<<22) | (1<<23) | \\
                              (1<<24) | (1<<25) | (1<<26) | (1<<27) | (1<<28)) /* all preserved registers */
#elif defined(IR_TARGET_LOONGARCH64)
# define IR_REG_SP            3
# define IR_REG_FP            2
# define ZREG_FP             23
# define ZREG_IP             24
# define ZREG_FIRST_FPR      32
# define IR_REGSET_PRESERVED ((1<<22) | (1<<23) | (1<<24) | (1<<25) | \\
                              (1<<26) | (1<<27) | (1<<28) | (1<<29) | (1<<30) | (1<<31))
#else
# error "Unknown IR target"
#endif'''
if marker in s and 'IR_TARGET_LOONGARCH64' not in s: s=s.replace(marker,addition,1)
open(f,'w').write(s)
print('patched zend_jit_ir.c')
PY

# 7) copy the LoongArch headers + dasc skeleton into source tree
cp /home/username/php-jit-port/ir/ir_loongarch64.h ext/opcache/jit/ir/
cp /home/username/php-jit-port/ir/ir_loongarch64.dasc ext/opcache/jit/ir/
cp /home/username/php-jit-port/dynasm/dasm_loongarch64.lua /home/username/php-jit-port/dynasm/dasm_loongarch64.h ext/opcache/jit/ir/dynasm/
echo "=== all patches applied ==="
