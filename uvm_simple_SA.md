# UVM 验证平台架构说明（simple_SA）

## 1. 文档目的

本文档面向 simple_SA 实验验证平台，基于 test/simple_SA 下现有 UVM 代码，描述验证平台的整体架构、组件职责、TLM 连接关系、激励与检查流程，以及回归配置策略。

目标是形成可用于评审、交接、扩展用例的统一验证架构基线。

---

## 2. 验证对象与平台边界

### 2.1 DUT

被测设计为 TOP（simple_SA 顶层），接口通过 top_if 暴露，包括：

- 时钟复位：clk, rst_n
- local 通道：local_in[1023:0], local_valid, local_ready
- share 通道：share_in[1023:0], share_valid, share_ready
- result 注入通道：result_in[255:0], result_in_valid, result_in_ready
- 配置通道：config_valid, m_in/k_in/n_in, config_ready
- 结果输出：result_out[255:0], result_out_valid

### 2.2 验证平台输入输出

- 输入激励：矩阵 A、矩阵 B、初始结果 result_in 以及 M/K/N 配置
- 输出观测：DUT 逐拍输出的 result_out
- 判定依据：参考模型计算得到的逐行期望结果流

---

## 3. 平台层次结构

平台采用单 agent 的流式比对架构，核心层次如下：

1. top_tb（SV 顶层）
2. top_uvm_pkg（UVM 组件打包）
3. top_matmul_test（测试控制）
4. top_matmul_env（环境）
5. top_matmul_agent（sequencer/driver/monitor）
6. top_reference_model（参考模型）
7. top_matmul_scoreboard（计分板）

逻辑关系：

- Sequence 生成交易 top_matmul_item
- Driver 驱动 DUT，并把请求交易广播给参考模型/计分板/监视器
- 参考模型把请求展开为期望结果流 top_result_beat
- Monitor 采集 DUT 实际输出 top_result_beat
- Scoreboard 对比期望与实际，逐拍判定正确性

---

## 4. 事务模型定义

### 4.1 top_matmul_item（请求事务）

字段与语义：

- case_id：用例编号
- m, k, n：当前用例矩阵维度
- result_random_on：是否开启随机初值累加模式
- a_mat[256][32]：A 矩阵（按最大维度存储，越界部分补零）
- b_mat[32][8]：B 矩阵（按最大维度存储，越界部分补零）
- result_in_mat[256][8]：注入初值矩阵
- c_exp[256][8]：期望结果矩阵

关键方法：

- build_expected()
: 按公式 C = result_in + A x B 预计算期望结果（整数乘加）

### 4.2 top_result_beat（结果拍事务）

字段与语义：

- case_id, m, k, n：关联到请求上下文
- row_idx：输出矩阵的行索引
- vals[8]：该行最多 8 列的输出值

它是参考模型与监视器之间统一的流式结果载体。

---

## 5. 各 UVM 组件职责

## 5.1 top_matmul_sequence

职责：构造单个测试请求事务。

行为要点：

- 依据 cfg_m/cfg_k/cfg_n 生成有效区域数据，其余补零
- A 元素范围约束为 0~255，B 元素范围约束为 0~63
- result_random_on 打开时对 result_in_mat 赋随机值
- 调用 build_expected() 生成 c_exp

## 5.2 top_matmul_driver

职责：把请求事务转换为 DUT 管脚级时序，并对外广播请求元信息。

行为拆分：

1. drive_config
- 发送 config_valid 与 m/k/n
- 等待 config_ready 握手
- 注意 n 会被提升为至少 8（dut_n = max(n,8)）

2. drive_local_b
- 将 B 矩阵重排并打包为 8 拍 local_in（每拍 1024bit）
- 每拍等待 local_valid && local_ready 握手完成

3. drive_share_a
- 逐行发送 A（share_in）与 result_in（初值）
- share_valid 与 result_in_valid 同时拉高
- 等待 share 与 result 两路 ready 同时握手后进入下一行

4. 事务旁路输出
- req_ap.write(tr) 将请求广播到：
  - reference_model
  - scoreboard
  - monitor（用于结果行对齐）

5. 数据落盘
- 每个 case 会导出 A/B/result_in/expected 文本
- 同时初始化 actual_hw 结果文件头，供 monitor 追加实际输出

## 5.3 top_result_monitor

职责：采集 DUT 的 result_out 流，按请求上下文重建逐行结果拍。

行为要点：

- 通过 req_imp 接收 driver 转发的请求副本，进入 req_q
- 检测 result_out_valid 时，若 current_req 为空则从 req_q 取当前 case
- 组装 top_result_beat 并通过 ap 发往 scoreboard
- 同步把实际结果按行追加到 case_xxxx_actual_hw.txt
- 当 current_row == m 时，当前 case 采集完成并切到下一个请求

## 5.4 top_reference_model

职责：将请求事务映射为期望结果流。

行为要点：

- 接收 top_matmul_item
- 逐行生成 top_result_beat（vals 来源于 c_exp）
- 通过 exp_ap 送入 scoreboard

## 5.5 top_matmul_scoreboard

职责：执行流式逐拍比对，并在结束阶段做完备性检查。

机制：

- req_imp 缓存每个 case 的原始请求（用于错误定位打印）
- exp_imp 入队期望 beat
- act_imp 入队实际 beat，并触发 compare_next()

compare_next() 行为：

- 从 exp_q 与 act_q 各取一拍
- 对 j in [0, n) 的列值逐一比较
- 发现不一致时直接 fatal，并打印：
  - case/row/col
  - 期望行与实际行
  - 对应 A 的整行向量
  - 对应 B 的列向量
  - 点积定位信息

收尾检查（check_phase）：

- exp_q/act_q/pending_cases 必须全部清零
- 否则判定存在未完成比对并 fatal

## 5.6 top_matmul_agent

职责：封装 sequencer/driver/monitor，连接序列端口。

## 5.7 top_matmul_env

职责：系统级连接拓扑。

TLM 连接关系：

- driver.req_ap -> ref_model.req_imp
- driver.req_ap -> scoreboard.req_imp
- driver.req_ap -> monitor.req_imp
- ref_model.exp_ap -> scoreboard.exp_imp
- monitor.ap -> scoreboard.act_imp

说明：该连接让“同一请求”在激励、期望、实际三条路径上保持 case 级关联。

## 5.8 top_matmul_test

职责：回归控制、复位时序、plusargs 解析、超时管理、报告输出。

行为要点：

- 解析 plusargs：M/K/N, CASE_NUM, RESULT_ON
- 支持两种模式：
  - 指定单一尺寸（任一 M/K/N 被指定）
  - 默认多尺寸组回归
- 每个 case 启动一条 sequence
- 维护 expected_compared（期望 beat 数）并轮询 scoreboard.compared_beats
- 单 case 超时阈值 800000 个周期
- 生成汇总报告到 ../../data/simple_SA_test_report.log

---

## 6. 测试执行时序（端到端）

单个 case 的主流程：

1. Sequence 生成 top_matmul_item（含 c_exp）
2. Driver 获取事务并广播请求元信息
3. Driver 完成 config 握手
4. Driver 发送 8 拍 local（B 数据重排后）
5. Driver 逐行发送 share(A) + result_in
6. DUT 输出 result_out 流
7. Monitor 逐拍采集实际结果并发布 act beat
8. Reference Model 发布 exp beat
9. Scoreboard 实时比对并在 case 结束后计通过数

整体 test 在全部 case 完成后 drop objection，进入 UVM check_phase 做最终一致性判定。

---

## 7. 数据组织与重排规则

### 7.1 Driver 对 B 的打包（local 通道）

- 按 8 拍发送，每拍 32 个 32bit 元素
- 索引映射：
  - idx = beat_id * 32 + e
  - r = idx / 8
  - c = idx % 8
  - beat[e] = B[r][c]（越界按配置维度补零）

该规则与 simple_SA preload 路径要求匹配，用于将 B 以硬件可消费形式注入。

### 7.2 Driver 对 A 与 result_in 的打包（compute 通道）

- share_in：每行 A[i][0..31] 按 32bit 顺序装入 1024bit
- result_in：每行 result_in_mat[i][0..7] 按 32bit 顺序装入 256bit
- 两者同周期有效并同步握手

### 7.3 输出比对粒度

- 以“每行一个 beat”进行比较
- 比较列范围是 j in [0, n)
- n 之外的列不参与功能判定

---

## 8. 可配置项与回归策略

支持 plusargs：

- M, K, N：矩阵尺寸（范围自动钳制）
- CASE_NUM：每个尺寸组随机 case 数
- RESULT_ON：是否开启随机 result_in（可用 1/RAND/RANDOM）

默认尺寸组（未指定 M/K/N 时）：

1. (256, 32, 8)
2. (256, 16, 8)
3. (256, 16, 4)
4. (128, 32, 8)
5. (64, 16, 4)

每个尺寸组运行 CASE_NUM 个随机样例。

---

## 9. 日志与产物

### 9.1 波形

- top_tb 默认输出 top_matmul.fsdb
- 可通过 plusarg NO_FSDB 关闭

### 9.2 文本数据

每个 case 导出：

- case_xxxx_A.txt
- case_xxxx_B.txt
- case_xxxx_result_in.txt
- case_xxxx_expected_uvm.txt
- case_xxxx_actual_hw.txt（由 monitor 追加）

并按 result_random_on 分目录：

- output/result_random_off
- output/result_random_on

### 9.3 测试报告

- ../../data/simple_SA_test_report.log
- 包含测试起止时间、尺寸组配置、总用例数、每组执行信息与最终统计

---

## 10. 架构特性总结

该 UVM 平台具备以下工程化特征：

1. 请求广播 + 双路径比对
- 同一请求同时驱动参考模型和监视链路，保证数据同源

2. 流式实时检查
- 输出到一拍比一拍，不依赖“结束后整体比较”

3. 强可追踪性
- 失败信息可回溯到 A 行、B 列及具体点积元素

4. 回归友好
- 支持多尺寸组和批量随机用例
- 支持 result_in 随机模式切换

5. 结果可复盘
- 用例输入、期望、实际均落盘，便于离线定位

---

## 11. 后续可扩展建议

1. 增加覆盖率组件
- 引入 functional coverage（尺寸覆盖、随机模式覆盖、握手/背压覆盖）

2. 增加协议断言
- 对 config/local/share/result 通道补充 SVA（握手时序、valid 稳定性）

3. 加入负向场景
- 如随机注入间歇 backpressure、复位中断恢复等鲁棒性测试

4. 增加性能统计
- 自动统计每 case 吞吐与 latency，并写入报告
