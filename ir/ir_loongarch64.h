/*
 * IR - Lightweight JIT Compilation Framework
 * (LoongArch64 CPU specific definitions)
 *
 * Ported from ir_aarch64.h for PHP 8.4 IR JIT.
 * LoongArch64 LP64D ABI:
 *   - 32 GPRs: $r0 (zero), $r1 (ra), $r2 (fp), $r3 (sp), $r4-$r11 (arg),
 *     $r12-$r20 (temp), $r21 (reserved), $r22 (s0), $r23-$r31 (s1-s9)
 *   - 32 FPRs: $f0-$f31; args $f0-$f7, return $f0
 *   - callee-saved: $r22-$r31, $f24-$f31
 */

#ifndef IR_LOONGARCH64_H
#define IR_LOONGARCH64_H

#define IR_GP_REGS(_) \
	_(R0,   r0,  r0) \
	_(R1,   r1,  r1) \
	_(R2,   r2,  r2) \
	_(R3,   r3,  r3) \
	_(R4,   r4,  r4) \
	_(R5,   r5,  r5) \
	_(R6,   r6,  r6) \
	_(R7,   r7,  r7) \
	_(R8,   r8,  r8) \
	_(R9,   r9,  r9) \
	_(R10,  r10, r10) \
	_(R11,  r11, r11) \
	_(R12,  r12, r12) \
	_(R13,  r13, r13) \
	_(R14,  r14, r14) \
	_(R15,  r15, r15) \
	_(R16,  r16, r16) \
	_(R17,  r17, r17) \
	_(R18,  r18, r18) \
	_(R19,  r19, r19) \
	_(R20,  r20, r20) \
	_(R21,  r21, r21) \
	_(R22,  r22, r22) \
	_(R23,  r23, r23) \
	_(R24,  r24, r24) \
	_(R25,  r25, r25) \
	_(R26,  r26, r26) \
	_(R27,  r27, r27) \
	_(R28,  r28, r28) \
	_(R29,  r29, r29) \
	_(R30,  r30, r30) \
	_(R31,  r31, r31) \

#define IR_FP_REGS(_) \
	_(F0,   f0,  f0,  f0,  f0) \
	_(F1,   f1,  f1,  f1,  f1) \
	_(F2,   f2,  f2,  f2,  f2) \
	_(F3,   f3,  f3,  f3,  f3) \
	_(F4,   f4,  f4,  f4,  f4) \
	_(F5,   f5,  f5,  f5,  f5) \
	_(F6,   f6,  f6,  f6,  f6) \
	_(F7,   f7,  f7,  f7,  f7) \
	_(F8,   f8,  f8,  f8,  f8) \
	_(F9,   f9,  f9,  f9,  f9) \
	_(F10,  f10, f10, f10, f10) \
	_(F11,  f11, f11, f11, f11) \
	_(F12,  f12, f12, f12, f12) \
	_(F13,  f13, f13, f13, f13) \
	_(F14,  f14, f14, f14, f14) \
	_(F15,  f15, f15, f15, f15) \
	_(F16,  f16, f16, f16, f16) \
	_(F17,  f17, f17, f17, f17) \
	_(F18,  f18, f18, f18, f18) \
	_(F19,  f19, f19, f19, f19) \
	_(F20,  f20, f20, f20, f20) \
	_(F21,  f21, f21, f21, f21) \
	_(F22,  f22, f22, f22, f22) \
	_(F23,  f23, f23, f23, f23) \
	_(F24,  f24, f24, f24, f24) \
	_(F25,  f25, f25, f25, f25) \
	_(F26,  f26, f26, f26, f26) \
	_(F27,  f27, f27, f27, f27) \
	_(F28,  f28, f28, f28, f28) \
	_(F29,  f29, f29, f29, f29) \
	_(F30,  f30, f30, f30, f30) \
	_(F31,  f31, f31, f31, f31) \

#define IR_GP_REG_ENUM(code, name64, name32) \
	IR_REG_ ## code,

#define IR_FP_REG_ENUM(code, name64, name32, name16, name8) \
	IR_REG_ ## code,

enum _ir_reg {
	_IR_REG_NONE = -1,
	IR_GP_REGS(IR_GP_REG_ENUM)
	IR_FP_REGS(IR_FP_REG_ENUM)
	IR_REG_NUM,
	IR_REG_ALL = IR_REG_NUM, /* special name for regset */
	IR_REG_SET_1,            /* special name for regset */
	IR_REG_SET_NUM,
};

#define IR_REG_GP_FIRST IR_REG_R0
#define IR_REG_FP_FIRST IR_REG_F0
#define IR_REG_GP_LAST  (IR_REG_FP_FIRST - 1)
#define IR_REG_FP_LAST  (IR_REG_NUM - 1)

#define IR_REGSET_64BIT 1

/* $r21 is reserved by the LP64D ABI; use $r20 as the code-generator temp.
 * (r12-r20 are caller-saved temporaries.) */
#define IR_REG_INT_TMP  IR_REG_R20
/* R30: overflow-flag carry; R29: comparison-boolean carry (Zend JIT). */
#define IR_REG_OV_FLAG  IR_REG_R30
#define IR_REG_CMP_FLAG IR_REG_R29

/* LoongArch LP64D ABI: r2 = $tp (TLS pointer), r3 = $sp, r22 = $fp (frame pointer).
 * The frame pointer MUST be r22, never r2: r2 is the thread pointer and is used
 * by libc for all TLS access (__ctype_tolower_loc, executor globals, ...).
 * Clobbering r2 as a frame pointer breaks TLS after any guard exit that bypasses
 * the epilogue (strncasecmp NULL ctype table, zend_mm_heap corruption). */
#define IR_REG_STACK_POINTER \
	IR_REG_R3
#define IR_REG_FRAME_POINTER \
	IR_REG_R22
#define IR_REG_FP IR_REG_R22

/* Fixed: zero/ra/tp(r2)/sp/fp(r22)/temp/reserved(r21)/flags are never allocated. */
#define IR_REGSET_FIXED \
	(IR_REGSET(IR_REG_INT_TMP) | IR_REGSET(IR_REG_R0) | IR_REGSET(IR_REG_R1) | \
	 IR_REGSET(IR_REG_R2) | IR_REGSET(IR_REG_R3) | IR_REGSET(IR_REG_R21) | \
	 IR_REGSET(IR_REG_R22) | IR_REGSET(IR_REG_OV_FLAG) | IR_REGSET(IR_REG_CMP_FLAG))

#define IR_REGSET_GP \
	IR_REGSET_DIFFERENCE(IR_REGSET_INTERVAL(IR_REG_GP_FIRST, IR_REG_GP_LAST), IR_REGSET_FIXED)
#define IR_REGSET_FP \
	IR_REGSET_DIFFERENCE(IR_REGSET_INTERVAL(IR_REG_FP_FIRST, IR_REG_FP_LAST), IR_REGSET_FIXED)

#define IR_REG_IP0 IR_REG_R12
#define IR_REG_IP1 IR_REG_R13
#define IR_REG_PR  IR_REG_R22
#define IR_REG_LR  IR_REG_R1
#define IR_REG_ZR  IR_REG_R0

#endif /* IR_LOONGARCH64_H */
