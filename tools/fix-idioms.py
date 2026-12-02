#!/usr/bin/env python3
"""Fix remaining AArch64-specific idioms in the translated LoongArch dasc."""
import re, sys
f = sys.argv[1] if len(sys.argv) > 1 else '/home/username/php-jit-port/ir/ir_loongarch64.dasc'
s = open(f).read()
lines = s.split('\n')
out = []

def fix_line(line):
    # only DynASM lines
    stripped = line.lstrip()
    if not stripped.startswith('|'):
        return line
    m = re.match(r'(\s*\|\s*)(.*)', line)
    if not m:
        return line
    pre, code = m.group(1), m.group(2)

    # indexed addressing base + index -> ldx/stx (3 operands)
    # e.g. ld.d Rr(reg), [Rr(base), Rr(idx)]
    pat = re.compile(r'^(ld|st|fld|fst)\.([bhwds])\s+(R[rf]\([^)]*\)),\s*\[(R[rf]\([^)]*\)),\s*(R[rf]\([^)]*\))\]$')
    mm = pat.match(code)
    if mm:
        op, sz, dst, base, idx = mm.groups()
        prefix = 'ldx' if op in ('ld','fld') else 'stx'
        # fldx/fstx for FP
        if op.startswith('f'):
            prefix = 'f' + prefix
            return pre + f'{prefix}.{sz} {dst}, {base}, {idx}'
        return pre + f'{prefix}.{sz} {dst}, {base}, {idx}'

    # stp/ldp reg pairs -> two st.d/ld.d
    mm = re.match(r'^stp\s+(R[rf]\([^)]*\)),\s*(R[rf]\([^)]*\)),\s*(.+)$', code)
    if mm:
        a, b, mem = mm.groups()
        st = 'fst.d' if a.startswith('Rf') else 'st.d'
        return pre + f'{st} {a}, {mem}' + '\n' + pre + f'{st} {b}, {mem}'
    mm = re.match(r'^ldp\s+(R[rf]\([^)]*\)),\s*(R[rf]\([^)]*\)),\s*(.+)$', code)
    if mm:
        a, b, mem = mm.groups()
        ld = 'fld.d' if a.startswith('Rf') else 'ld.d'
        return pre + f'{ld} {a}, {mem}' + '\n' + pre + f'{ld} {b}, {mem}'

    # or dst, src (2 operands) -> or dst, src, r0
    mm = re.match(r'^or\s+(Rr\([^)]*\)|r3|r0),\s*(Rr\([^)]*\)|r3|r0)\s*$', code)
    if mm:
        a, b = mm.groups()
        return pre + f'or {a}, {b}, r0'

    # sub.d sp,sp,#imm -> addi.d sp,sp,-imm
    mm = re.match(r'^sub\.d r3, r3, #(.+)$', code)
    if mm:
        return pre + f'addi.d r3, r3, -({mm.group(1)})'

    # add.d dst, base, #imm -> addi.d
    mm = re.match(r'^add\.d (Rr\([^)]*\)),\s*(Rr\([^)]*\)),\s*#(.+)$', code)
    if mm:
        return pre + f'addi.d {mm.group(1)}, {mm.group(2)}, #{mm.group(3)}'

    # adr -> addi.d (label PC-rel handled roughly)
    mm = re.match(r'^adr\s+(Rr\([^)]*\)),\s*(.+)$', code)
    if mm:
        return pre + f'addi.d {mm.group(1)}, r0, {mm.group(2)}'

    # =>label in displacement context: LoongArch uses label(base) form for
    # PC-relative; convert "=>label" standalone to "label(r0)" won't work,
    # leave for manual handling but mark
    if '=>label' in code:
        return pre + code  # manual

    return line

for line in lines:
    out.append(fix_line(line))
open(f, 'w').write('\n'.join(out))
print(f'fixed idioms in {f}')
