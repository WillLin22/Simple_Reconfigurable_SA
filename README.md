# Reconfigurable_SA

一个用于验证可重构脉动阵列（Systolic Array）矩阵乘法性能提升的本科项目，包含两套实现：

- `reconfigurable_SA`（默认）
- `simple_SA`

项目采用 `Makefile` 驱动 VCS/UVM 仿真流程。

## 目录说明

- `src/`：RTL 源码（`reconfigurable_SA` 与 `simple_SA`）
- `test/`：UVM 测试平台
- `build/`：编译与仿真产物目录
- `data/`：仿真报告与数据

## Makefile 使用方法

默认目标是 `run`，即：

```bash
make
```

常用命令：

```bash
# 编译并运行默认架构（reconfigurable_SA）
make run

# 仅编译
make vcs

# 打开 Verdi 查看波形（需已有 FSDB）
make verdi

# 清理当前 build 目录
make clean
```

切换到 `simple_SA`：

```bash
make TEST_SIMPLE=1 run
```

指定测试名：

```bash
make UVM_TEST=top_matmul_test run
```

## 开启随机 result 模式（模拟更真实场景）

可以在运行时添加 plusargs 打开随机 result 模式：

```bash
make run RUN_PLUSARGS="+RESULT_ON=1"
```

这会把 `+RESULT_ON=1` 传给 `simv`，用于启用随机结果输入相关测试，从而更接近真实情况下的脉动阵列运行行为。
