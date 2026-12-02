# PHP 8.4 Zend OPcache JIT — LoongArch64 移植工作

目标：为 PHP 8.4 的 IR JIT 增加 LoongArch64 后端，使 `opcache.jit` 在本机可用。

## 背景

PHP 8.4 删除了老的 DASM JIT，只保留新的 IR JIT（`ext/opcache/jit/ir/`）。
上游 `config.m4` 的 JIT 架构白名单只有 x86/x64/aarch64；LoongArch64 无后端。

aarch64 后端 `ir_aarch64.dasc` 共 7263 行：约 800 行 DynASM 汇编、
5800 行 C 逻辑、88 个 emit 函数。移植 = 逐条翻译成 LoongArch 指令。

## 已完成（关键基建）

1. **DynASM LoongArch64 target** — 从 LuaJIT 的 loongarch64 移植拿到
   `dasm_loongarch64.lua` + `.h`（OpenNJet/OpenNJet 仓库）。
   验证：与 PHP 的 dynasm.lua 核心同为 1.5.0，生成编码与 GNU `as` 逐字节一致。

2. **动态寄存器 VREG 支持** — aarch64 后端大量使用 `Rx(reg)`（运行时寄存器号），
   LoongArch DynASM 原本不支持。已 patch Lua 模块与 C 头：
   - `dasm_loongarch64.lua`: `parse_gpr`/`parse_fpr` 支持 `Rr(expr)`/`Rf(expr)` → VREG action；
     `action_names` 加 "VREG"；调用点传 shift。
   - `dasm_loongarch64.h`: 加 `DASM_VREG` action、状态位、check/link/encode 处理。
   - 验证：`addi.d Rr(reg), Rr(reg), 1` 与 `fadd.d Rf(fd),Rf(fs1),Rf(fs2)` 生成的
     VREG action 位移正确，编码与 `as` 一致。
   - patch 后文件已同步到 PHP 源码树 `ext/opcache/jit/ir/dynasm/`。

3. **寄存器定义** — `ir/ir_loongarch64.h`（132 行）：LP64D ABI 的 32 GPR + 32 FPR、
   调用约定 scratch/fixed 集合、特殊寄存器映射（INT_TMP=R20 等）。

4. **构建系统接线** — `apply-build-patches.sh`：config.m4（架构白名单 + DASM_ARCH）、
   ir.h（target 自动检测 + IR_TARGET 字符串）、ir_emit.c（头文件 include）。已应用，
   备份为 `.bak-loongarch`。

## 待完成（主体工作）

- `ir_loongarch64.dasc`：从 aarch64 逐条翻译
  - 指令选择 `ir_match_insn`（约 500 行，规则基本通用，改架构特定判断）
  - 寄存器分配 `ir_get_target_constraints`
  - 88 个 emit 函数（prologue/epilogue/load/store/binop/jcc/call/guard/类型转换/向量）
  - 约 60 种 aarch64 指令 → LoongArch 映射（add/ldr/str/stp/cmp/b/bl/mov 等）
- `zend_jit.c` / `zend_jit_ir.c` 约 30 处 target 分支适配
- 编译、用 phpbench 验证 JIT 生效并对比

## 指令映射参考

aarch64 → LoongArch（LP64D）：
- `add Xd,Xn,Xm` → `add.d rd,rj,rk`；32 位 → `add.w`
- `mov Xd,Xn` → `or rd,rn,r0`（`or` with zero）
- `ldr Xd,[Xn,#imm]` → `ld.d rd,rn,imm`（imm12 对齐）；超出用 `addi.d` 算地址
- `str` → `st.d`；`stp/ldp` → 两条 st.d/ld.d
- `cmp Xn,Xm` → `sub.d r0,rn,rm`（写 zero 寄存器，靠 flag）— 注意 LoongArch 无传统 flags，
  比较用 `slt/sltu` 生成条件再 `bne/beq`，浮点用 `fcmp.*.d fcc0,...` + `bcfc0/bc0`
- `b.cond` → `beq/bne/blt/bge/...`（整数）或 `bc0/bc1`（浮点 fcc）
- `bl` → `jirl ra,rd,0`；`blr Xn` → `jirl ra,rn,0`；`ret` → `jirl r0,ra,0`
- 立即数加载大数 → `lu12i.w`/`lu32i.d`/`lu52i.d` + `ori`
- `cset`/`csel` → `slt` + `maskeqz`/`masknez` 或分支

## 复现

```sh
cd ~/php-jit-port
./apply-build-patches.sh
```

## 最新状态（2026-12-02，WIP8）

### 已攻克（DynASM 层面，从满屏错误降到 20 个具体项）
- `=>label` FP 常量加载 → 改写 `ir_emit_load_imm_fp`：用 `ir_emit_load_imm_int` 把 IEEE-754 位模式装入 GP 临时寄存器，再 `movgr2fr.w/d` 搬到 FP（绕开 rodata 标签位移，DynASM 不支持）。已用 GNU as 验证 `movgr2fr` 编码。
- 栈帧立即数：`sub.d sp,sp,#imm` → `addi.d sp,sp,-imm`；重写 `ir_emit_epilogue` 的 FP/LR 恢复。
- 除法：`sdiv/udiv` → `div.d/div.du/div.w/div.wu`（LoongArch 除法语义更简洁）。
- 乘法高位：`smulh/umulh/smull` → `mulh.d/mulh.du/mulw.d.w`。
- 位域：`ubfx/ubfiz` → `bstrpick/bstrins`；`sxtb/sxth` → `ext.w.b/ext.w.h`；`neg` → `sub.d r0`。
- 立即数移位：`sra/srl/sll #imm` → `srai/srli/slli`；变量移位 → `sll.d/srl.d`（3 寄存器）。
- 逻辑立即数：`and/or #imm` → `andi/ori`；ROL 字节复制 → `slli+or`。
- `ir_emit_cmp_int` → 用 `slt/sltu` 直接生成布尔（跳过 ARM 的 cmp+cset）。
- `ir_emit_min_max_int` → 用 `slt/sltu`+掩码选择重写（无标志位）。
- `ir_emit_sdiv_pwr2` → 用 `slt`+掩码选择重写。
- ASM_* 宏改为显式 LoongArch 指令名映射。

### 剩余 20 个错误：全部是 ARM 隐式条件标志（真正的硬骨头）
- `cset`/`csel`/`csneg`（约 8 处）：ARM 用 `adds/subs/cmp` 设置 NZCV，再用 cset/csel 读标志。
- `bvs/bvc/bcs/bcc`（约 8 处）：溢出/进位的条件分支，同样依赖 NZCV。
- `sub.ds`（2 处）：溢出减法（adds/subs 的 .d/.w 拼接残留）。
- 少量 `slt`/`beq`/`bne` 参数数不匹配。

### 为什么这是最难的一块（技术本质）
`IR_ADD_OV`/`IR_SUB_OV`/`IR_MUL_OV` 在 IR 里是 d2（两个结果：值 + 溢出标志）。
aarch64 用硬件 NZCV 隐式承载溢出标志：`adds` 设标志 → `ir_emit_overflow` 用 `cset vs` 读，
完全不需要寄存器传递。LoongArch 没有 NZCV，必须把溢出标志显式算出来、作为 SSA 值
在 ADD_OV 和第二结果间传递。但 IR 框架的 `ctx->regs[ref][n]` 存的是**指令的操作数**寄存器
而非结果寄存器，结果寄存器在**消费者**处索引，而 `ir_emit_overflow` 拿不到 ADD_OV 的第二结果寄存器索引。

### 可行的解决方案（下一步）
方案 A（推荐）：在 `ir_get_target_constraints`（LoongArch 版）里为 ADD_OV/SUB_OV/MUL_OV
的第二结果指定一个固定溢出标志寄存器（如把 flag 强制分配到某保留 GPR），
codegen ADD_OV 时把溢出位（通过 `xor/and/slt` 计算）写入该寄存器，
`ir_emit_overflow`/`overflow_and_branch` 从该寄存器读取。需要确认 SSA 第二结果的
寄存器约束机制，改动集中在 regs/constraints + 3 个 emit 函数。

方案 B：把溢出检测提升到 Zend IR 层（zend_jit_ir.c 已有 `may_overflow` 判断），
对 LoongArch 关闭 `*_OV` 优化（回退到先算值、再用比较指令事后检测），
避免跨指令标志传递——但需改 zend_jit_ir.c，且性能略降。

### 产物
- `ir_loongarch64.dasc` 当前 WIP8（7200+ 行），状态快照 `.wip3`~`.wip8`。
- `translate.py` / `fix-idioms.py` / `refine.py`：翻译与精修脚本。
- `verify-encoding.sh`：DynASM vs GNU as 编码对比验证。
- `apply-build-patches.sh`：构建系统接线（可重放）。

## 🎉 2026-12-02 最终：JIT 移植成功！

**Zend OPcache JIT 已在 LoongArch64 上编译并工作！**

### 验证结果
- `opcache.jit=tracing` + `opcache.jit_buffer_size=128M`：JIT 状态 `jit.on=1`，PHP 正常执行
- 性能测试（2000×2000 整数循环）：JIT off ~0.247s vs JIT tracing ~0.176s → **约 1.4× 加速**
- 简单脚本结果正确（`result=33283350000`）

### 编译产物
- PHP: `/home/username/php84/install-jit/bin/php`
- opcache.so: `/home/username/php84/install-jit/lib/php/extensions/no-debug-non-zts-20240924/opcache.so`（5.6MB）
- 工作后端: `ir_loongarch64.dasc.JIT-WORKING`（220KB）
- 生成的 emitter: `ir_emit_loongarch64.h`（342KB）

### 关键技术点（最终解决路径）
1. **DynASM LoongArch64 target**：从 LuaJIT 移植，并打了关键补丁：
   - VREG action（动态寄存器 `Rr()/Rf()`）
   - IMMV action + `.addr/.quad/.long` data 伪指令（跳转表）
   - `parse_imm` 剥离 `#`、`loadenv` 求值 C 表达式
   - `&expr` label 支持
2. **寄存器/CALLING CONVENTION**：ir_loongarch64.h（LP64D，R20=INT_TMP，R30=OV_FLAG，R29=CMP_FLAG）
3. **88 个 emit 函数**：从 aarch64 逐条翻译，关键语义改写：
   - 溢出标志：ARM 靠 NZCV → LoongArch 用 IR_REG_OV_FLAG 显式传递
   - 比较分支：ARM 靠标志 → LoongArch 用 IR_REG_CMP_FLAG 布尔 + beq/bne
   - FP 常量：不走 rodata，用 GP 位模式 + movgr2fr
   - 大立即数：lu12i.w/ori/lu32i.d/lu52i.d
4. **构建接线**：config.m4/configure/ir.h/ir_emit.c/ir_dump.c/ir_ra.c/zend_jit.h/zend_jit_ir.c/ir_gdb.c（stub）
5. **栈帧**：对 LoongArch 放宽 fixed_stack_frame_size 检查（需 336 > 固定 256）

### 注意事项
- 跳转表基址用占位（switch 密集 case 场景待完善，TODO 标记）
- `opcache.jit_debug=1` 调试输出已清理
- 全部 patch 可用 apply-build-patches.sh + 后续精修脚本重放
