# reconfigurable_SA Design Specification (DS)

## 1. 文档信息

- 文档类型: Design Specification (子模块级)
- 项目: Reconfigurable_SA
- RTL 基线目录: `src/reconfigurable_SA`
- 事实基线: 以当前 RTL 实现行为为准
- 日期: 2026-03-29

---

## 2. 设计目标与范围

### 2.1 目标

本设计实现一个可重构 8x8 脉动阵列计算内核，支持在不同问题规模下通过模式位切换数据调度策略：

- `k_mode`: 面向 K 维缩小场景（`k_in <= 16`）
- `n_mode`: 面向 N 维缩小场景（`n_in <= 4`）

### 2.2 范围

本 DS 覆盖以下内容:

- 系统级架构与阶段化控制
- 精确到子模块层级的功能描述
- 关键接口与握手机制
- 关键时序/模式行为
- 已实现冲突检测与风险点

不在本文范围内:

- PPA（面积/时序/功耗）收敛细节
- UVM 具体激励和 scoreboarding 细节

---

## 3. 工业流程化开发视角

### 3.1 需求到架构分解

1. 需求输入
- 8x8 SA 计算主通路
- 分阶段执行（CONFIG/PRELOAD/COMPUTE）
- 模式重构（`k_mode`/`n_mode`）

2. 架构分区
- 控制面: `control`
- 数据输入缓冲面: `local_buffer`、`share_buffer`、`result_buffer`
- 计算面: `Array` -> `Line` -> `Tiny_LFU`
- 结果输出面: `Result_Path`

3. 接口契约
- 外围通道采用 valid/ready
- 阵列内部多为 valid 驱动，关键位置通过 ready 回传
- result 路径在 `k_mode` 下支持双源复用/竞争

4. 集成与可验证性
- 顶层 `TOP` 进行状态门控与路径复用
- 仿真态冲突检查（`Array` 内 ready/valid 冲突打印）

### 3.2 设计评审关注点

- FSM 转移条件与计数结束条件是否一致
- mode 生效窗口是否严格限制在 preload/compute
- local/share/result 三路握手是否存在死锁或饥饿
- `k_mode` 双路竞争是否由上层算法保证“同位互斥”

---

## 4. 系统总体架构

### 4.1 模块层级

- `TOP`
  - `control`
  - `local_buffer`
    - `local_fifo`
  - `share_buffer`
    - `share_fifo`
    - `fifo_4_group` x2
      - `simple_fifo` x4（每组）
  - `result_buffer`
    - `simple_fifo` x8
  - `Array`
    - `Line` x8
      - `Tiny_LFU` x8（每行）
    - `Result_Path`
      - `simple_fifo` x8

### 4.2 数据通路

- local 路: `local_in[1024]` -> `local_buffer` -> 每行 `128b`
- share 路: `share_in[1024]` -> `share_buffer` -> 每行 `128b`
- result seed 路: `result_in[8x32]` -> `result_buffer` -> `Array`（line0/line4）
- result egress 路: `Array` -> `Result_Path` -> `result_out[256]`

### 4.3 控制通路

- `control` 输出阶段信号:
  - `idle_active/config_active/preload_active/compute_active`
- `control` 输出模式信号:
  - `k_mode/n_mode`（仅 preload/compute 期间有效）
- `control` 输入完成信号:
  - `lb_preload_end`、`sb_compute_end`、`result_end`

---

## 5. 顶层接口规范 (TOP)

### 5.1 外部输入

- 时钟复位: `clk`, `rst_n`
- local 通道: `local_in[1023:0]`, `local_valid`, `local_ready`
- share 通道: `share_in[1023:0]`, `share_valid`, `share_ready`
- result seed 通道: `result_in[255:0]`, `result_in_valid`, `result_in_ready`
- 配置通道: `config_valid`, `m_in`, `k_in`, `n_in`, `config_ready`

### 5.2 外部输出

- 最终结果: `result_out[255:0]`, `result_out_valid`

### 5.3 ready 门控策略

- `local_ready = preload_active & local_data_ready`
- `share_ready = compute_active & share_data_ready`
- `result_in_ready = compute_active & result_buf_in_ready`

说明: 顶层在阶段之外会关闭对应输入通道，保证阶段边界清晰。

---

## 6. 阶段控制设计 (control)

### 6.1 状态机

one-hot 编码:

- `S_IDLE = 4'b0001`
- `S_CONFIG = 4'b0010`
- `S_PRELOAD = 4'b0100`
- `S_COMPUTE = 4'b1000`

### 6.2 配置锁存与模式推导

当 `mkn_valid && config_ready`:

- `m_cfg <= m_in`
- `k_cfg <= k_in`
- `n_cfg <= n_in`
- `n_mode_cfg <= (n_in <= 4)`
- `k_mode_cfg <= (k_in <= 16)`

模式透出策略:

- preload/compute 时: 输出配置后的 `k_mode_cfg/n_mode_cfg`
- 其他阶段: `k_mode=0` 且 `n_mode=0`

### 6.3 完成条件

- `preload_end = lb_preload_end && (preload_valid_count == mode_related_threshold)`
- `compute_end = sb_compute_end && result_end && (compute_valid_count == (m_cfg >> k_mode))`

说明: `preload_valid_count/compute_valid_count` 仅在对应阶段按 `ready&&valid` 计数。

---

## 7. 子模块级功能描述

## 7.1 local_buffer

职责:

- 接收外部 local 数据（1024b）
- 触发 `local_fifo` 出数
- 产生 8 路 `local_out`、`local_out_valid`、`local_TTL`
- 输出 `preload_end`

关键行为:

- 当 `preload_active && input_full` 时，连续读出并向 8 行发射
- `local_TTL_x = (DIM-1) - preload_count`，从 7 递减
- 达到 `required_preload_num` 后停止本轮发射

### 7.1.1 local_fifo

职责:

- 保存 local 数据并按阵列输入期望格式组织
- 支持 `k_mode/n_mode` 下的数据复制和步进

实现要点:

- 内部 `buffer[31:0][255:0]` 存储
- `row_step` 由 `n_mode` 决定
- `col_copy` 由 `k_mode` 决定（复制到高半区）
- 输出为 8 路 x 128b 打包

注: 该模块承担“重排/转置式组织”的核心逻辑。

## 7.2 share_buffer

职责:

- 接收 share 数据并缓存
- 通过两组调度单元驱动 line0..3 与 line4..7
- 输出 `compute_end`

结构:

- 前级: `share_fifo`（1024b 节拍级缓存）
- 后级: `fifo_4_group` x2（每组 4 路 128b FIFO + 发射调度）

关键行为:

- `latency = 4`（常规）或 `2`（`n_mode=1`）
- `k_mode` 下 group1 相对 group0 延后激活
- `compute_end = fifo_filled && all_fifos_empty`

### 7.2.1 share_fifo

职责:

- 在 compute 期间缓存整拍 1024b 数据
- `k_mode && n_mode` 时进入 `double_mode` 交织输出

实现要点:

- `buffer[3:0][1:0][511:0]`
- `rd_step`:
  - 常规 = 1
  - `double_mode` = 2
- `data_out_valid = (size >= rd_step) && active`

### 7.2.2 fifo_4_group

职责:

- 管理 4 条 line 的 128b 出数节拍

实现要点:

- 每 lane 有独立启动延迟计数（初值 lane index）
- `issue_counter` 控制按 `latency` 周期发射
- `lane_started` 标记是否进入持续发射阶段
- 输出 `fifo_pulse_out` 用于组间联动

## 7.3 result_buffer

职责:

- 缓冲外部 8 路 32b result seed
- 以 per-lane ready/valid 形式喂给 `Array`

实现要点:

- 8 路 `simple_fifo` 并行
- `data_in_ready = compute_active & ~(|fifo_full) && data_in_valid`
- `compute_active` 拉低时 `clear` FIFO

## 7.4 Array

职责:

- 组织 8 行 `Line` 进行二维脉动计算
- 管理 `k_mode` 下 result 输入/输出路径切换
- 聚合输出到 `Result_Path`

关键连接:

- line0: 始终接外部 result seed
- line1..line7: 默认接前一行 result
- line4 在 `k_mode=1` 时改接外部 result seed（与 line0 共享输入源）

`k_mode` 双路竞争策略:

- 输出竞争:
  - `Result_Path` 每通道在 line3/line7 中二选一
  - 选择逻辑由 valid 决定（同位同时有效视为错误场景）
- 输入竞争:
  - `result_in_ready` 为 line0_ready 与 line4_ready 的按位 OR

冲突检测:

- `ready_conflict`: line0 和 line4 同位 ready 同时为 1
- `valid_conflict`: line3 和 line7 同位 valid 同时为 1
- 仿真时打印错误信息

## 7.5 Line

职责:

- 一行 8 个 `Tiny_LFU` 水平级联
- data/local/share 自右向左传递
- result 自下向上传递

`n_mode` 特性:

- 维护 `n_mode_counter`（在 `share_in_valid` 时翻转）
- `n_mode=1` 时:
  - pe0 share 注入按 `!n_mode_counter`
  - pe4 share 注入按 `n_mode_counter`
- 达到单行双入口交替灌入效果

## 7.6 Tiny_LFU

职责:

- PE 基本算子: local 预存 + share 乘加 + result 累加

计算:

- 点积: 4 路 32b 乘法求和
- 累加: 与 `result_in` 相加
- 流水延迟: `LAT=4`（默认）

透传:

- `data_out` 一拍透传
- `local_TTL_out = local_TTL - 1`
- `local_out_valid = local_in_valid && (local_TTL > 0)`
- `share_out_valid = share_in_valid`

## 7.7 Result_Path

职责:

- 汇聚 8 路 32b 结果到 256b 输出

实现:

- 8 路 `simple_fifo`
- 仅当 8 路 FIFO 均非空时同步读出拼接
- `result_out_valid = all_fifo_valid`
- 输出 `all_fifos_empty` 反馈 `control`

## 7.8 simple_fifo

职责:

- 基础同步 FIFO（单拍读写，可同拍读写）

接口语义:

- `write_allow = write_en && ((count < DEPTH) || read_allow)`
- `read_allow = read_en && (count > 0)`
- `read_data = mem[rd_ptr]`（组合输出）

---

## 8. 模式语义总览

## 8.1 `n_mode`

触发条件: `n_in <= 4`

影响模块:

- `control`: 输出模式位
- `share_buffer`: 调度周期从 4 缩短到 2
- `Line`: pe0/pe4 交替 share 注入
- `local_fifo`: 行步进/复制策略改变

## 8.2 `k_mode`

触发条件: `k_in <= 16`

影响模块:

- `Array`: line4 result 输入切换为外部 seed
- `Array`: line3/line7 输出并入 `Result_Path`
- `share_buffer`: line0..3 与 line4..7 分组错相启动
- `local_fifo`: 列复制策略启用

## 8.3 `k_mode && n_mode`

叠加行为:

- `share_fifo` 启用 `double_mode`
- 分组错相 + 高频注入并存

---

## 9. 关键约束与边界条件

- `k_mode` 竞争路径依赖“同位互斥”算法保证
- `Line.n_mode_counter` 初值与首拍行为影响注入相位
- `local_buffer.preload_end` 与计数边界需重点验证
- `simple_fifo.read_data` 为组合读口，跨模块时序需在 STA 关注

---

## 10. prompt 与 RTL 一致性说明

根据当前仓库状态，`prompt` 文档可用于理解意图，但与 RTL 存在表达差异。本文遵循如下原则:

- 架构与接口语义: 以 `src/reconfigurable_SA` 当前代码为准
- 需求原意解释: 参考 `prompt` 进行补充
- 如后续要“回归需求文本”，建议做一轮 requirement-to-RTL 差异清单评审

---

## 11. 验证建议 (面向下一阶段)

建议最小回归矩阵:

1. 模式组合: `00/01/10/11`
2. 阶段切换: `CONFIG -> PRELOAD -> COMPUTE` 连续运行
3. 反压场景: local/share/result 三路独立 backpressure
4. `k_mode` 冲突监控: ready/valid 同位冲突覆盖
5. 边界输入: 全 0、全 1、交替比特、随机分布

验收标准建议:

- 阵列输出与参考模型匹配
- 冲突检测无误报/漏报
- 进入下一轮任务前无死锁、无持续阻塞

---

## 12. 结论

当前 `reconfigurable_SA` 通过“阶段控制 + 三路缓冲解耦 + 模式重构调度”实现了在同一 8x8 阵列上的可重构执行路径。其核心价值在于:

- `k_mode` 下的 result 双路径复用
- `n_mode` 下的注入节拍重排
- local/share/result 三路输入在架构层面分离、在顶层有序汇合

该 DS 可作为后续评审、验证计划和性能分析的基线文档。