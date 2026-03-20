// TOP Module - System Integration of Control/Buffer/Array datapath
//
// Conflict note:
//   Requirement 8 asks TOP to include both Array and Result_Path, while current
//   Array implementation already instantiates Result_Path internally and outputs
//   aggregated 256-bit result. TOP therefore instantiates Array once and uses
//   its `result_out/result_out_valid` as final output.

module TOP #(
    parameter DATA_WIDTH = 1024,
    parameter ARRAY_DATA_WIDTH = 128,
    parameter RESULT_WIDTH = 32,
    parameter DIM = 8,
    parameter MKN_WIDTH = 16
)(
    input  wire                     clk,
    input  wire                     rst_n,

    // Shared data channel (local/share semantics distinguished by valid)
    input  wire [DATA_WIDTH-1:0]    local_in,
    input  wire [DATA_WIDTH-1:0]    share_in,
    input  wire                     local_valid,
    input  wire                     share_valid,
    output wire                     local_ready,
    output wire                     share_ready,

    // Result input channel to array bottom row
    input  wire [DIM*RESULT_WIDTH-1:0] result_in,
    input  wire                     result_in_valid,
    output wire                     result_in_ready,

    // Config channel
    input  wire                     config_valid,
    input  wire [MKN_WIDTH-1:0]     m_in,
    input  wire [MKN_WIDTH-1:0]     k_in,
    input  wire [MKN_WIDTH-1:0]     n_in,
    output wire                     config_ready,

    // Final output
    output wire [DIM*RESULT_WIDTH-1:0] result_out,
    output wire                     result_out_valid
);

    // ---------------------------------------------------------------------
    // Control
    // ---------------------------------------------------------------------
    wire idle_active;
    wire config_active;
    wire preload_active;
    wire compute_active;

    wire [MKN_WIDTH-1:0] m_cfg;
    wire [MKN_WIDTH-1:0] k_cfg;
    wire [MKN_WIDTH-1:0] n_cfg;
    wire k_mode;
    wire n_mode;

    // Ready policy:
    // - config accepted in IDLE (enters CONFIG in next cycle)
    // - local data accepted only in PRELOAD and local_buffer ready
    // - share data accepted only in COMPUTE and share_buffer ready
    wire local_data_ready;
    wire share_data_ready;

    // ---------------------------------------------------------------------
    // local_buffer
    // ---------------------------------------------------------------------
    wire [ARRAY_DATA_WIDTH-1:0] local_out_0;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_1;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_2;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_3;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_4;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_5;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_6;
    wire [ARRAY_DATA_WIDTH-1:0] local_out_7;
    wire local_out_valid_0;
    wire local_out_valid_1;
    wire local_out_valid_2;
    wire local_out_valid_3;
    wire local_out_valid_4;
    wire local_out_valid_5;
    wire local_out_valid_6;
    wire local_out_valid_7;
    wire [$clog2(DIM):0] local_TTL_0;
    wire [$clog2(DIM):0] local_TTL_1;
    wire [$clog2(DIM):0] local_TTL_2;
    wire [$clog2(DIM):0] local_TTL_3;
    wire [$clog2(DIM):0] local_TTL_4;
    wire [$clog2(DIM):0] local_TTL_5;
    wire [$clog2(DIM):0] local_TTL_6;
    wire [$clog2(DIM):0] local_TTL_7;

    wire preload_ready;
    wire preload_end;

    local_buffer u_local_buffer (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(local_in),
        .data_in_valid(local_valid && preload_active),
        .data_in_ready(local_data_ready),
        .k_mode(k_mode),
        .n_mode(n_mode),
        .preload_active(preload_active),
        .preload_end(preload_end),
        .local_out_0(local_out_0),
        .local_out_1(local_out_1),
        .local_out_2(local_out_2),
        .local_out_3(local_out_3),
        .local_out_4(local_out_4),
        .local_out_5(local_out_5),
        .local_out_6(local_out_6),
        .local_out_7(local_out_7),
        .local_out_valid_0(local_out_valid_0),
        .local_out_valid_1(local_out_valid_1),
        .local_out_valid_2(local_out_valid_2),
        .local_out_valid_3(local_out_valid_3),
        .local_out_valid_4(local_out_valid_4),
        .local_out_valid_5(local_out_valid_5),
        .local_out_valid_6(local_out_valid_6),
        .local_out_valid_7(local_out_valid_7),
        .local_TTL_0(local_TTL_0),
        .local_TTL_1(local_TTL_1),
        .local_TTL_2(local_TTL_2),
        .local_TTL_3(local_TTL_3),
        .local_TTL_4(local_TTL_4),
        .local_TTL_5(local_TTL_5),
        .local_TTL_6(local_TTL_6),
        .local_TTL_7(local_TTL_7)
    );

    // ---------------------------------------------------------------------
    // share_buffer
    // ---------------------------------------------------------------------
    wire [127:0] share_out_0;
    wire [127:0] share_out_1;
    wire [127:0] share_out_2;
    wire [127:0] share_out_3;
    wire [127:0] share_out_4;
    wire [127:0] share_out_5;
    wire [127:0] share_out_6;
    wire [127:0] share_out_7;

    wire share_out_valid_0;
    wire share_out_valid_1;
    wire share_out_valid_2;
    wire share_out_valid_3;
    wire share_out_valid_4;
    wire share_out_valid_5;
    wire share_out_valid_6;
    wire share_out_valid_7;

    wire compute_end;

    wire [RESULT_WIDTH-1:0] result_buf_out_0;
    wire [RESULT_WIDTH-1:0] result_buf_out_1;
    wire [RESULT_WIDTH-1:0] result_buf_out_2;
    wire [RESULT_WIDTH-1:0] result_buf_out_3;
    wire [RESULT_WIDTH-1:0] result_buf_out_4;
    wire [RESULT_WIDTH-1:0] result_buf_out_5;
    wire [RESULT_WIDTH-1:0] result_buf_out_6;
    wire [RESULT_WIDTH-1:0] result_buf_out_7;

    wire result_buf_valid_0;
    wire result_buf_valid_1;
    wire result_buf_valid_2;
    wire result_buf_valid_3;
    wire result_buf_valid_4;
    wire result_buf_valid_5;
    wire result_buf_valid_6;
    wire result_buf_valid_7;
    wire result_buf_ready_0;
    wire result_buf_ready_1;
    wire result_buf_ready_2;
    wire result_buf_ready_3;
    wire result_buf_ready_4;
    wire result_buf_ready_5;
    wire result_buf_ready_6;
    wire result_buf_ready_7;
    wire result_buf_in_ready;

    share_buffer u_share_buffer (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(share_in),
        .data_in_valid(share_valid && compute_active),
        .data_in_ready(share_data_ready),
        .k_mode(k_mode),
        .n_mode(n_mode),
        .compute_active(compute_active),
        .compute_end(compute_end),
        .share_out_0(share_out_0),
        .share_out_1(share_out_1),
        .share_out_2(share_out_2),
        .share_out_3(share_out_3),
        .share_out_4(share_out_4),
        .share_out_5(share_out_5),
        .share_out_6(share_out_6),
        .share_out_7(share_out_7),
        .share_out_valid_0(share_out_valid_0),
        .share_out_valid_1(share_out_valid_1),
        .share_out_valid_2(share_out_valid_2),
        .share_out_valid_3(share_out_valid_3),
        .share_out_valid_4(share_out_valid_4),
        .share_out_valid_5(share_out_valid_5),
        .share_out_valid_6(share_out_valid_6),
        .share_out_valid_7(share_out_valid_7)
    );

    result_buffer #(
        .FIFO_DEPTH(16),
        .DELAY(4),
        .RESULT_WIDTH(RESULT_WIDTH)
    ) u_result_buffer (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(result_in),
        .data_in_valid(result_in_valid & share_valid & share_ready),
        .data_in_ready(result_buf_in_ready),
        .compute_active(compute_active),
        .result_out_0(result_buf_out_0),
        .result_out_1(result_buf_out_1),
        .result_out_2(result_buf_out_2),
        .result_out_3(result_buf_out_3),
        .result_out_4(result_buf_out_4),
        .result_out_5(result_buf_out_5),
        .result_out_6(result_buf_out_6),
        .result_out_7(result_buf_out_7),
        .result_out_valid_0(result_buf_valid_0),
        .result_out_ready_0(result_buf_ready_0),
        .result_out_valid_1(result_buf_valid_1),
        .result_out_ready_1(result_buf_ready_1),
        .result_out_valid_2(result_buf_valid_2),
        .result_out_ready_2(result_buf_ready_2),
        .result_out_valid_3(result_buf_valid_3),
        .result_out_ready_3(result_buf_ready_3),
        .result_out_valid_4(result_buf_valid_4),
        .result_out_ready_4(result_buf_ready_4),
        .result_out_valid_5(result_buf_valid_5),
        .result_out_ready_5(result_buf_ready_5),
        .result_out_valid_6(result_buf_valid_6),
        .result_out_ready_6(result_buf_ready_6),
        .result_out_valid_7(result_buf_valid_7),
        .result_out_ready_7(result_buf_ready_7)
    );

    // ---------------------------------------------------------------------
    // Data path mux into array
    // ---------------------------------------------------------------------
    wire [DIM*ARRAY_DATA_WIDTH-1:0] array_data_in;
    wire [DIM-1:0] array_local_valid;
    wire [DIM*$clog2(DIM)-1:0] array_local_ttl;
    wire [DIM-1:0] array_share_valid;

    assign array_data_in = preload_active ? {
        local_out_7, local_out_6, local_out_5, local_out_4,
        local_out_3, local_out_2, local_out_1, local_out_0
    } : {
        share_out_7, share_out_6, share_out_5, share_out_4,
        share_out_3, share_out_2, share_out_1, share_out_0
    };

    assign array_local_valid = {
        local_out_valid_7, local_out_valid_6, local_out_valid_5, local_out_valid_4,
        local_out_valid_3, local_out_valid_2, local_out_valid_1, local_out_valid_0
    };

    assign array_local_ttl = {
        local_TTL_7[$clog2(DIM)-1:0], local_TTL_6[$clog2(DIM)-1:0],
        local_TTL_5[$clog2(DIM)-1:0], local_TTL_4[$clog2(DIM)-1:0],
        local_TTL_3[$clog2(DIM)-1:0], local_TTL_2[$clog2(DIM)-1:0],
        local_TTL_1[$clog2(DIM)-1:0], local_TTL_0[$clog2(DIM)-1:0]
    };

    assign array_share_valid = {
        share_out_valid_7, share_out_valid_6, share_out_valid_5, share_out_valid_4,
        share_out_valid_3, share_out_valid_2, share_out_valid_1, share_out_valid_0
    };

    wire  result_end;
    // ---------------------------------------------------------------------
    // Array core
    // ---------------------------------------------------------------------
    Array u_array (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(array_data_in),
        .local_in_valid(array_local_valid),
        .local_TTL(array_local_ttl),
        .share_in_valid(array_share_valid),
        .k_mode(k_mode),
        .n_mode(n_mode),
        .result_in({
            result_buf_out_0, result_buf_out_1, result_buf_out_2, result_buf_out_3,
            result_buf_out_4, result_buf_out_5, result_buf_out_6, result_buf_out_7
        }),
        .result_in_valid({
            result_buf_valid_0, result_buf_valid_1, result_buf_valid_2, result_buf_valid_3,
            result_buf_valid_4, result_buf_valid_5, result_buf_valid_6, result_buf_valid_7
        }),
        .result_in_ready({
            result_buf_ready_0, result_buf_ready_1, result_buf_ready_2, result_buf_ready_3,
            result_buf_ready_4, result_buf_ready_5, result_buf_ready_6, result_buf_ready_7
        }),
        .result_end(result_end),
        .result_out(result_out),
        .result_out_valid(result_out_valid)
    );

    // ---------------------------------------------------------------------
    // Control + external ready
    // ---------------------------------------------------------------------

    wire [3:0] control_state;

    control #(
        .MKN_WIDTH(MKN_WIDTH)
    ) u_control (
        .clk(clk),
        .rst_n(rst_n),
        .mkn_valid(config_valid),
        .m_in(m_in),
        .k_in(k_in),
        .n_in(n_in),
        .config_ready(config_ready),
        .local_valid(local_valid),
        .local_ready(local_ready),
        .share_valid(share_valid),
        .share_ready(share_ready),
        .force_idle(1'b0),
        .state(control_state),
        .idle_active(idle_active),
        .config_active(config_active),
        .preload_active(preload_active),
        .lb_preload_end(preload_end),
        .compute_active(compute_active),
        .sb_compute_end(compute_end),
        .result_end(result_end),
        .m_cfg(m_cfg),
        .k_cfg(k_cfg),
        .n_cfg(n_cfg),
        .k_mode(k_mode),
        .n_mode(n_mode)
    );

    assign local_ready = (preload_active & local_data_ready);
    assign share_ready = (compute_active & share_data_ready);
    assign result_in_ready = (compute_active & result_buf_in_ready);

endmodule
