# reconfigurable_SA Architecture Specification (AS)

## 1. 文档目的与范围

本文档面向当前工程中的 reconfigurable_SA RTL 实现，描述系统级架构、模块职责、模块间接口、数据通路与阶段控制行为。

- 代码主路径：src/reconfigurable_SA
- 参考说明：prompt/PROMPT.md、prompt/PROMPT_RE.md、prompt/PROMPT_tb.md（仅作辅助）
- 以 RTL 行为为准；若与 prompt 文案存在偏差，本文档按实际代码归纳

## 2. 系统总体架构

reconfigurable_SA 采用 8x8 脉动阵列（Systolic Array）和分阶段控制。

- 控制路径
  - control：统一状态机（IDLE/CONFIG/PRELOAD/COMPUTE）
  - 生成 k_mode、n_mode，并在 preload/compute 期间对外生效

- 数据路径
  - local 路：local_buffer -> Array(Line/Tiny_LFU)
  - share 路：share_buffer -> Array(Line/Tiny_LFU)
  - result 输入路：result_buffer -> Array
  - result 输出路：Array -> Result_Path -> TOP.result_out

## 3. 顶层模块分解

### 3.1 TOP

TOP 负责系统集成与阶段门控。

- 对外接口
  - local_in/share_in：1024bit 输入，valid/ready 握手
  - result_in：8x32bit 输入，valid/ready 握手
  - config：m/k/n + config_valid/config_ready
  - result_out：8x32bit 聚合输出 + result_out_valid

- 内部集成
  - control：输出阶段信号和模式位
  - local_buffer：仅在 preload_active 时接收 local
  - share_buffer：仅在 compute_active 时接收 share
  - result_buffer：缓存外部 result_in，并在 compute_active 向 Array 提供 8 路 result
  - Array：8 行 Line + Result_Path 聚合

- 顶层 ready 策略
  - local_ready = preload_active AND local_buffer_ready
  - share_ready = compute_active AND share_buffer_ready
  - result_in_ready = compute_active AND result_buffer_ready

### 3.2 control

control 为 4 状态 one-hot FSM。

- 状态定义
  - IDLE -> CONFIG -> PRELOAD -> COMPUTE
  - COMPUTE 结束后可回 PRELOAD/CONFIG/IDLE

- 模式位规则
  - n_mode_cfg = (n_in <= 4)
  - k_mode_cfg = (k_in <= 16)
  - 仅在 preload/compute 期间透出 n_mode/k_mode；其余阶段输出 0

- 完成判定
  - preload_end：由 local_buffer 的 lb_preload_end + 计数条件
  - compute_end：由 share_buffer 的 sb_compute_end + Array.result_end + 计数条件

## 4. 阵列计算子系统

### 4.1 Array

Array 由 8 个 Line 垂直堆叠构成，result 自下向上流动。

- data 输入
  - 每行 128bit，共 8 行
  - local_in_valid/share_in_valid 按行输入
  - local_TTL 按行输入

- result 输入/输出
  - 底部注入：line0 接收 result_in[0..7]
  - k_mode = 0：line3.result -> line4.result
  - k_mode = 1：line4 改为从外部 result_in 注入（与 line0 共享同一组外部输入）

- k_mode 下双路合流
  - 输出侧：line3 和 line7 的结果竞争送入 Result_Path 对应通道
  - 输入侧：line0 和 line4 的 ready 竞争回传到 result_in_ready
  - 代码含冲突检测 ready_conflict/valid_conflict，并在仿真打印错误

### 4.2 Line

Line 内含 8 个 Tiny_LFU（pe0..pe7），data 在行内自右向左传递，result 按列向上。

- local 语义
  - local_in_valid 与 local_TTL 沿 data_flow 逐级传递

- share 语义
  - 常规：share_valid 沿行传递
  - n_mode：通过 n_mode_counter 在 pe0/pe4 两路入口间切换 share 注入
    - pe0 使用条件：n_mode=1 且 n_mode_counter=0
    - pe4 使用条件：n_mode=1 且 n_mode_counter=1
    - 非 n_mode 时保持 simple_SA 直通行为

### 4.3 Tiny_LFU

Tiny_LFU 是 PE 基本算子，计算模型为 4 路 32bit 乘加。

- preload 阶段
  - local_in_valid 时缓存 128bit local_reg

- compute 阶段
  - share_in_valid 且 local_reg_valid 时触发
  - 计算：sum(local_reg[i] * data_in[i])，i=0..3
  - 与 result_in 相加后输出
  - LAT 参数默认 4（流水线延迟）

- 透传
  - data_out/local_out_valid/local_TTL_out/share_out_valid 为 1 拍传递

### 4.4 Result_Path

Result_Path 将 8 路 32bit 结果聚合为 256bit。

- 每路一个 simple_fifo
- 当 8 路 FIFO 均非空时，同时读出并拼接输出
- result_out_valid = all_fifo_valid
- all_fifos_empty 反馈给 control 参与 compute 完成判定

## 5. 输入缓冲与调度子系统

### 5.1 local_buffer + local_fifo

local_buffer 负责 preload 数据缓存、转置读出与 TTL 生成。

- local_fifo
  - 输入：1024bit data_in
  - 内部采用 32x256bit buffer 组织
  - 支持 k_mode/n_mode 下的行步进与行/列复制策略
  - 输出：每拍给出 8x128bit（供 8 行 Line）

- local_buffer
  - preload_active 且 input_full 时发起 data_rd_en
  - local_out_valid_0..7 同步拉高
  - local_TTL_0..7 从 7 递减到 0
  - preload_end 由 preload_count 达到 required_preload_num 触发

### 5.2 share_buffer + share_fifo + fifo_4_group

share_buffer 负责 compute 数据缓存与节拍分发。

- share_fifo
  - 先做 1024bit 级缓存与整拍调度
  - k_mode && n_mode 时启用 double_mode
    - 输出数据由相邻缓冲段拼接
    - 读指针按 rd_counter 半速推进

- fifo_4_group
  - 每组管理 4 路 128bit simple_fifo
  - 维护 lane 延迟（0/1/2/3）与 issue 周期
  - latency = 4（常规）或 2（n_mode 加速）
  - group1 在 k_mode 下由独立 activate 控制，相对 group0 延后 1 拍启动

- share_buffer 汇总
  - 两个 fifo_4_group 分别驱动 line0..3 与 line4..7
  - compute_end = fifo_filled && all_fifos_empty

### 5.3 result_buffer

result_buffer 将外部 8 路 result_in 缓存后提供给 Array。

- 8 路 simple_fifo 并行缓存
- 每路独立 ready/valid
- compute_active 低时清空

## 6. 阶段化时序语义

### 6.1 CONFIG

- 输入 m/k/n
- control 在 config_ready 条件下锁存配置
- 推导 k_mode/n_mode

### 6.2 PRELOAD

- TOP 允许 local 通道握手
- local_buffer 将缓存数据按 8 路 128bit 送入 Array
- TTL 同步递减，驱动行内 local 传播范围

### 6.3 COMPUTE

- TOP 允许 share/result_in 通道握手
- share_buffer 以 lane-delay + 周期节拍向 8 行分发 share
- Tiny_LFU 完成乘加并逐行向上传播 result
- Result_Path 聚合输出 256bit

## 7. 模式重构语义总结

### 7.1 n_mode

- 条件：n <= 4
- 影响点
  - control：模式位输出
  - share_buffer：latency 从 4 变 2
  - Line：share 注入在 pe0/pe4 之间切换
  - local_fifo：行步进/复制策略变化

### 7.2 k_mode

- 条件：k <= 16
- 影响点
  - Array：line4 的 result 输入切换到外部 result_in
  - Array：line3/line7 的结果在输出端竞争复用
  - share_buffer：line4..7 与 line0..3 分组延迟启动
  - local_fifo：列复制（line4..7 复用 line0..3）

### 7.3 k_mode && n_mode

- 叠加上述两种行为
- share_fifo 进入 double_mode（交织拼接/半速推进）
- 实现目标是吞吐重排与阵列分组并行

## 8. 接口与数据通路清单

### 8.1 顶层外部接口

- local 输入
  - local_in[1023:0], local_valid, local_ready
- share 输入
  - share_in[1023:0], share_valid, share_ready
- result 输入
  - result_in[255:0], result_in_valid, result_in_ready
- config 输入
  - config_valid, m_in, k_in, n_in, config_ready
- result 输出
  - result_out[255:0], result_out_valid

### 8.2 关键内部接口

- control -> buffers/array
  - preload_active, compute_active, k_mode, n_mode
- local_buffer -> Array
  - 8x128bit local_out, 8bit local_valid, 8xTTL
- share_buffer -> Array
  - 8x128bit share_out, 8bit share_valid
- result_buffer -> Array
  - 8x32bit result_out, 8bit valid/ready
- Array -> control
  - result_end

## 9. 工程化关注点与风险

- prompt 与 RTL 存在局部差异
  - 例如状态转移细节、预装载计数表达式、ready 语义定义
  - 以当前 RTL 为交付基线

- 关键一致性风险
  - n_mode_counter 在 Line 中以 share_in_valid 翻转，需确保系统激励与“首次注入”约束一致
  - local_buffer 的 preload_end 判定与 preload_count 边界需在系统仿真中重点覆盖
  - share_fifo double_mode 的拼接读取假设上游输入节拍稳定

- 建议验证用例
  - 四种模式组合：00/01/10/11
  - k_mode 下 line0-line4 ready 冲突保护
  - k_mode 下 line3-line7 valid 冲突保护
  - preload/compute 连续切换与 backpressure 场景

## 10. 结论

当前 reconfigurable_SA 通过 control 的阶段化调度和 k/n 双模式重构，将 simple_SA 扩展为可在输入规模变化下进行数据通路重映射与调度重排的 8x8 脉动阵列实现。核心实现点在于：

- local/share/result 三路缓冲的分层解耦
- Array 内 result 路径在 k_mode 下的双入口/双出口复用
- share 分组延迟与 n_mode 高频注入
- 通过冲突检测与 valid/ready 约束保障重构模式下的数据正确性
