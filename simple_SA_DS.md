# simple_SA Design Specification (DS)

## 1. 文档信息

- 文档名称: simple_SA 设计规格说明 (DS)
- 版本: v1.0
- 日期: 2026-03-29
- 适用对象: RTL 设计、验证、集成、评审人员
- 代码基线: `src/simple_SA` 当前实现
- 参考材料: `prompt/PROMPT.md`、`prompt/PROMPT_RE.md`、`prompt/PROMPT_tb.md`（仅作辅助，若与 RTL 不一致，以 RTL 为准）

---

## 2. DS 目标与范围

### 2.1 目标

本 DS 面向工业开发流程，给出 simple_SA 的实现级描述，覆盖:

1. 系统级架构分层与模块职责
2. 子模块级接口契约与功能逻辑
3. 关键时序行为、延迟路径与吞吐边界
4. 数据通路设计（含 local 转置映射）
5. 控制通路设计（阶段 FSM 与握手约束）
6. 设计风险与验证关注点

### 2.2 范围

- 包含: `TOP/control/local_buffer/share_buffer/result_buffer/Array/Line/Tiny_LFU/Result_Path/simple_fifo`
- 不包含: PPA 收敛、综合约束、后端实现细节

---

## 3. 工业流程映射

### 3.1 需求到实现流程

1. 需求分解
- 分解为 Configure、Preload、Compute 三阶段行为
- 分解为控制平面、输入缓存平面、阵列计算平面、结果汇聚平面

2. 架构建模
- 顶层 `TOP` 负责全链路联接
- `control` 负责阶段状态机和配置寄存
- `local_buffer/share_buffer/result_buffer` 负责输入整形与节拍匹配
- `Array` 负责 8x8 PE 计算阵列
- `Result_Path` 负责顶层结果拼包

3. 接口契约
- 外围输入采用 valid/ready 风格
- 阵列内部多数路径为 valid 驱动+固定流水（部分 ready 仅用于读取使能）

4. 实现落地
- 每模块独立文件
- 顶层显式连线（非自动生成）

5. 评审与验证入口
- FSM 跳转与阶段边界
- 缓冲区填充/清空
- 阵列传播延迟与汇聚对齐

---

## 4. 顶层架构

### 4.1 模块层级

`TOP`
- `control`
- `local_buffer`
- `share_buffer`
- `result_buffer`
- `Array`
  - `Line x8`
    - `Tiny_LFU x8`（每个 Line）
  - `Result_Path`
    - `simple_fifo x8`

### 4.2 平面划分

1. 控制平面
- `control` 生成 `idle_active/config_active/preload_active/compute_active`

2. local 数据平面（Preload）
- 外部 `local_in[1023:0]` -> `local_buffer` -> 8 路 `local_out_x[127:0]`
- 附带 `local_out_valid_x` 与 `local_TTL_x`

3. share 数据平面（Compute）
- 外部 `share_in[1023:0]` -> `share_buffer` -> 8 路 `share_out_x[127:0]`

4. result seed 平面（Compute）
- 外部 `result_in[255:0]` -> `result_buffer` -> Array line0 的 8 路 32-bit

5. 结果输出平面
- Array 顶层 Line 输出 -> `Result_Path` -> `result_out[255:0]`

---

## 5. 控制通路设计

## 5.1 control 状态机

状态编码（一热）:
- `S_IDLE = 4'b0001`
- `S_CONFIG = 4'b0010`
- `S_PRELOAD = 4'b0100`
- `S_COMPUTE = 4'b1000`

### 5.2 跳转条件

1. `IDLE -> CONFIG`
- `mkn_valid`

2. `CONFIG -> PRELOAD`
- `local_valid`

3. `PRELOAD -> COMPUTE`
- `preload_end && share_valid`

4. `COMPUTE -> PRELOAD`
- `compute_end && local_valid`

5. `COMPUTE -> CONFIG`
- `compute_end && mkn_valid`

6. `COMPUTE -> IDLE`
- `compute_end` 且未命中更高优先级分支

### 5.3 配置与计数

- `m_cfg/k_cfg/n_cfg` 在 `mkn_valid && config_ready` 时锁存
- `preload_valid_count` 在 PRELOAD 且 `local_ready && local_valid` 时加 1
- `compute_valid_count` 在 COMPUTE 且 `share_ready && share_valid` 时加 1

完成判定:
- `preload_end = lb_preload_end && (preload_valid_count == n_cfg)`
- `compute_end = sb_compute_end && (compute_valid_count == m_cfg)`

### 5.4 顶层握手门控

- `local_ready = preload_active && local_data_ready`
- `share_ready = compute_active && share_data_ready && result_buf_in_ready`
- `result_in_ready = compute_active && share_data_ready && result_buf_in_ready`

说明:
- share 与 result seed 的接收被绑定在同一门控上，形成锁步输入约束。

---

## 6. 数据通路设计

## 6.1 全链路宽度

- `local_in/share_in`: 1024-bit
- Array 每行输入: 128-bit
- PE 向量粒度: 4 x 32-bit
- result 标量粒度: 32-bit
- 顶层结果包: 8 x 32 = 256-bit

## 6.2 TOP 输入选择

`array_data_in` 在 TOP 中按阶段复用:
- PRELOAD: 来自 `local_buffer`
- 非 PRELOAD: 来自 `share_buffer`

同时:
- `array_local_valid` 仅来自 `local_buffer`
- `array_share_valid` 仅来自 `share_buffer`

## 6.3 Array/Line 传播方向

1. 水平（Line 内）
- `data` 从右向左流（`pe0 -> pe1 -> ... -> pe7`）
- `local_valid/share_valid` 与 `data` 同步逐拍传播

2. 垂直（Line 间）
- `result` 自下向上流（`line0 -> line1 -> ... -> line7`）

3. 顶部汇聚
- `line7` 的 8 路 result 输入 `Result_Path` FIFO

---

## 7. 子模块级详细说明

## 7.1 TOP

### 功能

1. 实例化所有一级子模块并完成联接
2. 依据阶段切换阵列输入源（local/share）
3. 导出最终 `result_out` 和 `result_out_valid`

### 关键实现点

- `Array` 内部已包含 `Result_Path`，TOP 不再重复实例化汇聚路径
- `share_buffer` 的 `data_in_valid` 使用 `share_valid & share_ready`
- `result_buffer` 的 `data_in_valid` 使用 `result_in_valid & share_valid & share_ready`

### 时序行为

- 输入侧接收是否成功由 ready 门控，ready 由 control 阶段与 buffer 空满共同决定

## 7.2 control

### 功能

1. 管理阶段转换
2. 锁存 m/k/n
3. 对外输出阶段激活信号

### 注意事项

- `config_ready` 当前实现绑定 `next_state == S_CONFIG`，不是传统“仅在 CONFIG 态拉高”的定义
- `force_idle` 作为辅助跳转控制，当前工程中固定输入 `1'b0`

## 7.3 local_buffer

### 功能

1. 接收 1024-bit local 输入并缓存
2. 在 preload_active 且缓存满后，输出 8 轮 8 路 128-bit local 数据
3. 输出每路 TTL（7 到 0 递减）

### 内部数据组织

参数:
- `SINGLE_DATA_WIDTH = 32`
- `ARRAY_DATA_WIDTH = 128`
- `DIM = 8`

内部二维存储:
- `buffer[ROWS][COLS]`
- `ROWS = 32`，`COLS = 256`

写入映射:
- 每拍 1024-bit 拆成 4 段 256-bit，写入 `buffer[input_count*4 + i]`

输出映射（转置式提取）:
- 对每个 line `l` 与 32-bit lane `j`:
$$
local\_out[l][32j +: 32] = buffer[l*4 + j][32\cdot preload\_count +: 32]
$$

含义:
- 将主机输入顺序重排为适配阵列 preload 的列抽取顺序

### 握手与边界

- `data_in_ready = preload_active && data_in_valid && ~input_full`
- 该 ready 定义依赖 valid，不是标准解耦 ready
- `preload_end = input_filled && (input_count == 0)`

## 7.4 share_buffer

### 功能

1. 将每拍 1024-bit 分成 8 路 128-bit，分别进入 8 个 FIFO
2. Compute 阶段按“启动偏移 + 固定节拍”弹出数据

### 调度策略

- 每个 lane 初始延迟 `lane_delay_cnt[i] = i`
- `issue_counter` 每 `DELAY` 周期触发一次发射窗口（默认 `DELAY=4`）
- 在发射窗口:
  - 未启动 lane: 若 delay 到 0，则置启动并尝试弹出
  - 已启动 lane: 若 FIFO 非空则弹出

### 输出定义

- `share_out_valid_i = fifo_read_en[i]`
- `compute_end = fifo_filled && all_fifos_empty`

说明:
- `fifo_filled` 要求至少经历一次有效发射窗口，避免“空启动”误结束

## 7.5 result_buffer

### 功能

1. 缓存外部 result seed（8 路 32-bit）
2. 按 Array 的逐路 ready 输出对应 result

### 关键逻辑

- `data_in_ready = compute_active && ~(|fifo_full)`
- `fifo_read_en[i] = result_out_ready_i && result_out_valid_i`
- `result_out_valid_i = compute_active && (~fifo_empty[i] || fifo_write_en)`

说明:
- 当本拍发生写入时，即使原先为空，valid 也会为 1（支持写读连续性）

## 7.6 Array

### 功能

1. 例化 8 个 `Line` 垂直串联
2. line0 接收外部 result seed
3. line7 输出接入 `Result_Path`

### 拓扑

- `lineN.result_in <= line(N-1).result_out`（N=1..7）
- `line7.result_out => Result_Path`

### ready 处理

- 顶层 line7 的 `result_out_ready[7:0]` 固定绑 1

## 7.7 Line

### 功能

1. 例化 8 个 `Tiny_LFU`
2. 维持 data/local/share 的水平流水
3. 将每个 PE 的 result 作为本行 result_out

### 传播关系

- 输入 `data_in` 进入最右侧 PE（pe0）
- 每经过一个 PE，data 与 valid 延迟 1 拍

### 校验逻辑

- 含 `ifndef SYNTHESIS` 的调试寄存，仅用于仿真观察 share_valid 延迟

## 7.8 Tiny_LFU

### 功能

1. preload: 收到 `local_in_valid` 时更新 `local_reg`
2. passthrough: `data_out` 延迟 1 拍输出
3. compute: 在 `share_in_valid && local_reg_valid` 时执行 4 路 32-bit 点积并与 `result_in` 累加

### 运算定义

$$
dot = \sum_{t=0}^{3} local\_reg[32t +: 32] \times data\_in[32t +: 32]
$$
$$
result\_out = dot + result\_pipe
$$

### 流水延迟

- 参数 `LAT=4`
- 从输入触发到 `result_out_valid` 约 4 个周期（输入拍记为第 1 拍）

### ready 定义

- `result_in_ready = share_in_valid`
- 意味着 result seed 接收与 share 事件绑定

### TTL 传播

- `local_TTL_out = local_TTL - 1`
- `local_out_valid = local_in_valid && (local_TTL > 0)`

## 7.9 Result_Path

### 功能

1. 8 路 result 各自进入 FIFO
2. 当 8 路 FIFO 全非空时，同拍读出并拼接 256-bit 输出

### 输出条件

- `result_out_valid = all_fifo_valid`
- 输出拼接顺序:
  - `{fifo_out_0, fifo_out_1, ..., fifo_out_7}`

## 7.10 simple_fifo

### 功能

1. 同步 FIFO
2. 支持同拍读写
3. 支持 `clear` 清空

### 行为要点

- `write_allow = write_en && ((count < DEPTH) || read_allow)`
- 允许“满时读写同拍穿行”
- `read_data` 组合输出 `mem[rd_ptr]`

---

## 8. 时序分析

## 8.1 Preload 时序

1. PRELOAD 激活后，`local_buffer` 开始接收 local 输入
2. 缓冲填满后，连续 8 拍输出 local 到 8 条 line
3. TTL 同步从 7 递减至 0
4. 末拍后 local_valid 拉低，等待阶段切换

## 8.2 Compute 时序

1. `share_buffer` 在 compute_active 下进行 lane 启动延迟计数
2. 每隔 DELAY=4 拍发射一次，已启动 lane 逐拍弹出
3. Tiny_LFU 每次 share 触发一次 MAC 流水
4. 结果逐行上送，经 line7 后进入 Result_Path
5. Result_Path 满足 8 路齐备时输出 256-bit 包

## 8.3 端到端延迟组成

单次数据从 share 输入到顶层结果输出的延迟近似由下列部分叠加:

1. share_buffer 发射等待（lane 启动延迟 + issue 周期）
2. Line 内 data 左移传播（与目标 PE 横向距离相关）
3. Tiny_LFU 计算流水延迟（约 4 拍）
4. 垂直行间传播（目标 line 的高度相关）
5. Result_Path 等齐 8 路的 FIFO 对齐等待

注: 实际延迟受输入序列、各 lane 空满与对齐状态影响，为数据相关延迟。

---

## 9. 资源与可扩展性

1. 主要存储资源
- `local_buffer`: 二维寄存器阵列（32 x 256）
- `share_buffer`: 8 x 深度可配 FIFO（默认 64）
- `result_buffer`: 8 x 深度可配 FIFO（默认 16）
- `Result_Path`: 8 x FIFO（默认深度 8）

2. 可配参数
- `FIFO_DEPTH`（share/result/result_path）
- `DELAY`（share 调度）
- `LAT`（Tiny_LFU 计算流水）

3. 缩放路径
- 当前 `DIM=8` 拓扑在多个文件中为显式展开，改维度需要同步修改实例化与连线

---

## 10. 风险与评审关注点

1. ready-valid 契约一致性
- `local_buffer.data_in_ready` 依赖 `data_in_valid`，与常见 ready 语义有偏差

2. 输入流锁步约束
- `result_buffer` 接收与 `share_ready` 绑定，要求 share/result seed 上游行为严格对齐

3. 配置握手定义
- `control.config_ready` 定义方式较非常规，建议在集成规范中明确采样条件

4. FIFO 满行为
- `Result_Path` 侧写入不显式检查 full，依赖 FIFO 内部 `write_allow` 抑制；验证需覆盖长时间反压场景

5. 维度硬编码
- 多处 `DIM=8` 与手工展开实例，维护成本较高

---

## 11. 验证建议（DS 级）

1. 阶段机验证
- 全状态跳转覆盖
- preload_end/compute_end 边界覆盖

2. local 转置正确性
- 构造可追踪模式（递增、棋盘、单热）比对输出映射

3. share 发射节拍
- 检查 lane 启动偏移与 DELAY 周期一致性

4. Tiny_LFU 延迟与算术
- 单 PE 金模比对，覆盖 0、全 1、交替位、随机向量

5. 汇聚对齐
- Result_Path 8 路不同到达时间下的包化正确性

6. 反压与清空
- FIFO 满/空、同拍读写、clear 后重入

---

## 12. 结论

simple_SA 当前实现形成了完整的“控制-缓存-阵列-汇聚”四层结构，具备可运行的基础矩阵计算数据流。
在工程化上，建议后续优先收敛接口契约一致性（ready/valid 语义）与参数化可维护性，以支撑更大规模与可重构模式演进。
