#!/usr/bin/env python3
"""Post-translation semantic refinements for LoongArch64 IR backend."""
import re, sys
f = sys.argv[1] if len(sys.argv)>1 else '/home/username/php-jit-port/ir/ir_loongarch64.dasc'
s = open(f).read()

# 1. =>label in FP constant loads -> load bits via GP then movgr2fr
#    (done by hand in ir_emit_load_imm_fp; see dasc)

# 2. sub.d sp/imm -> addi.d negative
s = re.sub(r'\|\s*sub\.d sp, sp, #\(([^)]+)\)', r'|	addi.d sp, sp, -(\1)', s)
s = re.sub(r'\|\s*sub\.d r3, r3, #\(([^)]+)\)', r'|	addi.d r3, r3, -(\1)', s)

# 3. immediate shifts -> srai/srli/slli
for base,imm in [('sra.d','srai.d'),('srl.d','srli.d'),('sll.d','slli.d'),
                 ('sra.w','srai.w'),('srl.w','srli.w'),('sll.w','slli.w')]:
    s = re.sub(r'\|\s*'+base+r' (Rr\([^)]*\)), (Rr\([^)]*\)), #([^\s\)]+)',
               lambda m: '|	'+imm+' '+m.group(1)+', '+m.group(2)+', '+m.group(3), s)

# 4. mulh/smull
s = s.replace('|	smulh Rr(tmp_reg), Rr(op1_reg), Rr(op2_reg)', '|	mulh.d Rr(tmp_reg), Rr(op1_reg), Rr(op2_reg)')
s = s.replace('|	umulh Rr(tmp_reg), Rr(op1_reg), Rr(op2_reg)', '|	mulh.du Rr(tmp_reg), Rr(op1_reg), Rr(op2_reg)')

# 5. division -> div.d/div.du/div.w/div.wu (already done by hand)

# 6. bitfield ubfx/ubfiz -> bstrpick/bstrins
s = re.sub(r'\|\s*ubfiz (Rr\([^)]*\)), (Rr\([^)]*\)), #shift, #\(([^)]+)\)',
           r'|	bstrins.d \1, \2, #((\3)+shift-1), #shift', s)
s = re.sub(r'\|\s*ubfx (Rr\([^)]*\)), (Rr\([^)]*\)), #shift, #([0-9]+)',
           r'|	bstrpick.d \1, \2, #(\3+shift-1), #shift', s)

open(f,'w').write(s)
print('applied refinements')
