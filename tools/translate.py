#!/usr/bin/env python3
"""
Systematic AArch64 -> LoongArch64 IR backend translation.

Maps register macros and instruction mnemonics in ir_aarch64.dasc to
LoongArch64 DynASM syntax. Output is a starting point that requires
manual fixing of complex idioms (flags, csel, addressing modes).
"""
import re, sys

SRC = '/home/username/php84/php-8.4.28/ext/opcache/jit/ir/ir_aarch64.dasc'
DST = '/home/username/php-jit-port/ir/ir_loongarch64.dasc'

# Instruction mapping: aarch64 -> loongarch (mnemonic only; suffixes handled per-case)
INSTR_MAP = {
    'add': 'add.d', 'sub': 'sub.d', 'mul': 'mul.d',
    'and': 'and', 'orr': 'or', 'eor': 'xor',
    'lsl': 'sll.d', 'lsr': 'srl.d', 'asr': 'sra.d', 'ror': 'rotr.d',
    'ldr': 'ld.d', 'str': 'st.d',
    'ldrb': 'ld.bu', 'ldrh': 'ld.hu', 'ldrsh': 'ld.h', 'ldrsb': 'ld.b',
    'strb': 'st.b', 'strh': 'st.h', 'ldrsw': 'ld.w',
    'mov': 'or',          # mov Rd,Rs -> or Rd,Rs,r0
    'neg': 'neg.d',       # LoongArch has no neg.d? use sub.d r0
    'cmp': 'slt',
    'clz': 'clz.d',
    'ret': 'jirl r0, ra, 0',
    'nop': 'nop',
}

# Branch condition mapping (aarch64 -> loongarch branch)
BRANCH_MAP = {
    'beq': 'beq', 'bne': 'bne',
    'blt': 'blt', 'bge': 'bge', 'bltu': 'bltu', 'bgeu': 'bgeu',
    'bgt': 'bgt', 'ble': 'ble', 'bgtu': 'bgtu', 'bleu': 'bleu',
    'b': 'b',
    'cbz': 'beq', 'cbnz': 'bne',
}

# Register macro mapping
REG_MAP = [
    (r'\bRx\(', 'Rr('),
    (r'\bRw\(', 'Rr('),
    (r'\bRd\(', 'Rf('),
    (r'\bRs\(', 'Rf('),
    (r'\bRh\(', 'Rf('),
    (r'\bRb\(', 'Rf('),
]

def translate_dasm_line(line):
    """Translate a single |DynASM line."""
    stripped = line.lstrip()
    if not stripped.startswith('|'):
        return line
    # Preserve indentation and the leading |
    indent = line[:len(line)-len(stripped)]
    code = stripped[1:]  # remove leading |

    # Register macros
    for pat, repl in REG_MAP:
        code = re.sub(pat, repl, code)

    # zero register
    code = re.sub(r'\bxzr\b', 'r0', code)
    code = re.sub(r'\bwzr\b', 'r0', code)

    # AArch64 memory syntax [base, #imm] -> LoongArch imm(base)
    code = re.sub(r'\[(Rr\([^)]*\)),\s*#([^\]]+)\]', r'\2(\1)', code)
    # [base, index] -> indexed forms: ld.d rd,[base,index] -> ldx.d rd,base,index
    # Handled by mnemonic conversion below (ld.d -> ldx.d when 3rd operand is register)

    # Jump/return
    code = re.sub(r'\bret\b', 'jirl r0, ra, 0', code)
    code = re.sub(r'\bblr\s+([^,]+)', r'jirl ra, \1, 0', code)

    # Instruction mnemonics at start of statement
    m = re.match(r'(\s*)(\w+)(\.w|\.d)?(\s+)(.*)', code)
    if m:
        ws, mnem, suffix, ws2, rest = m.groups()
        if mnem in INSTR_MAP:
            target = INSTR_MAP[mnem]
            suffix = suffix or ''
            # If target already has suffix, don't double it
            if '.' in target:
                code = ws + target + ws2 + rest
            elif suffix:
                code = ws + target + suffix + ws2 + rest
            else:
                code = ws + target + ws2 + rest

    return indent + '|' + code

def main():
    s = open(SRC).read()
    lines = s.split('\n')
    out = []
    for line in lines:
        out.append(translate_dasm_line(line))
    result = '\n'.join(out)
    # Architecture declaration
    result = result.replace('|.arch arm64', '|.arch loongarch64')
    result = result.replace('Aarch64 native code generator', 'LoongArch64 native code generator')
    open(DST, 'w').write(result)
    print(f'wrote {DST}: {len(lines)} lines')

if __name__ == '__main__':
    main()
