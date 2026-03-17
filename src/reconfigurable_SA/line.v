// Line Module - Horizontal Row of Processing Elements
// 
// Description:
//   Contains 8 Tiny_LFU modules arranged horizontally.
//   Responsible for data distribution across the PE row.
//   - local and share data flow from right to left through the 8 PEs
//   - result data flows upward (from lower line to this line)

module Line #(
    parameter INPUT_DATA_WIDTH = 128,
    parameter RESULT_WIDTH = 32,
    parameter CHECK_ALIGN = 1'b0
)
(
    input wire clk,
    input wire rst_n,
    
    // Input from right (local and share data)
    input wire [INPUT_DATA_WIDTH-1:0] data_in,
    input wire local_in_valid,
    input wire [$clog2(8) - 1:0] local_TTL, // Time-to-live for local data
    input wire share_in_valid,
    input wire n_mode,
    
    // Input from below (result from lower line PEs)
    input wire [RESULT_WIDTH-1:0] result_in_0,
    input wire [RESULT_WIDTH-1:0] result_in_1,
    input wire [RESULT_WIDTH-1:0] result_in_2,
    input wire [RESULT_WIDTH-1:0] result_in_3,
    input wire [RESULT_WIDTH-1:0] result_in_4,
    input wire [RESULT_WIDTH-1:0] result_in_5,
    input wire [RESULT_WIDTH-1:0] result_in_6,
    input wire [RESULT_WIDTH-1:0] result_in_7,
    input wire result_in_valid_0,
    input wire result_in_valid_1,
    input wire result_in_valid_2,
    input wire result_in_valid_3,
    input wire result_in_valid_4,
    input wire result_in_valid_5,
    input wire result_in_valid_6,
    input wire result_in_valid_7,
    output wire result_in_ready_0,
    output wire result_in_ready_1,
    output wire result_in_ready_2,
    output wire result_in_ready_3,
    output wire result_in_ready_4,
    output wire result_in_ready_5,
    output wire result_in_ready_6,
    output wire result_in_ready_7,
    
    // Output to upper line (result propagation)
    output wire [RESULT_WIDTH-1:0] result_out_0,
    output wire [RESULT_WIDTH-1:0] result_out_1,
    output wire [RESULT_WIDTH-1:0] result_out_2,
    output wire [RESULT_WIDTH-1:0] result_out_3,
    output wire [RESULT_WIDTH-1:0] result_out_4,
    output wire [RESULT_WIDTH-1:0] result_out_5,
    output wire [RESULT_WIDTH-1:0] result_out_6,
    output wire [RESULT_WIDTH-1:0] result_out_7,
    output wire result_out_valid_0,
    output wire result_out_valid_1,
    output wire result_out_valid_2,
    output wire result_out_valid_3,
    output wire result_out_valid_4,
    output wire result_out_valid_5,
    output wire result_out_valid_6,
    output wire result_out_valid_7,
    input wire result_out_ready_0,
    input wire result_out_ready_1,
    input wire result_out_ready_2,
    input wire result_out_ready_3,
    input wire result_out_ready_4,
    input wire result_out_ready_5,
    input wire result_out_ready_6,
    input wire result_out_ready_7
);

    localparam DIM = 8;

    // Interconnect wires for local and share data flowing left through PEs
    wire [INPUT_DATA_WIDTH-1:0] data_flow[DIM:0];
    wire [$clog2(DIM) - 1:0] local_TTL_flow[DIM:0]; // Time-to-live for local data
    wire local_flow_valid[DIM:0];
    wire share_flow_valid[DIM:0];
    
    // Interconnect wires for results from each PE
    wire [RESULT_WIDTH-1:0] pe_result[DIM-1:0];
    wire pe_result_valid[DIM-1:0];
    reg n_mode_counter;

    wire [INPUT_DATA_WIDTH-1:0] pe4_data_in;
    wire pe4_local_in_valid;
    wire [$clog2(DIM)-1:0] pe4_local_ttl;
    wire pe4_share_in_valid;
    
    // Assign inputs
    assign data_flow[DIM] = data_in;
    assign local_flow_valid[DIM] = local_in_valid;
    assign local_TTL_flow[DIM] = local_TTL;
    assign share_flow_valid[DIM] = share_in_valid;

    assign pe4_data_in = (n_mode && n_mode_counter) ? data_flow[5] : data_flow[4];
    assign pe4_local_in_valid = (n_mode && n_mode_counter) ? local_flow_valid[5] : local_flow_valid[4];
    assign pe4_local_ttl = (n_mode && n_mode_counter) ? local_TTL_flow[5] : local_TTL_flow[4];
    assign pe4_share_in_valid = (n_mode && n_mode_counter) ? share_flow_valid[5] : share_flow_valid[4];

    always @(posedge clk) begin
        if (!rst_n) begin
            n_mode_counter <= 1'b1;
        end else if (!n_mode) begin
            n_mode_counter <= 1'b1;
        end else if (share_in_valid) begin
            n_mode_counter <= ~n_mode_counter;
        end
    end
    
    // Instantiate 8 Tiny_LFU modules (indexed 0-7 from right to left)
    // 以下实例化没有办法使用parameter，在修改DIM时只能手动修改
    Tiny_LFU pe0 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[8]), 
        .local_in_valid(local_flow_valid[8]),
        .local_TTL(local_TTL_flow[8]),
        .share_in_valid(share_flow_valid[8]),
        .result_in(result_in_0), .result_in_valid(result_in_valid_0),
        .result_in_ready(result_in_ready_0),
        .data_out(data_flow[7]), 
        .local_out_valid(local_flow_valid[7]),
        .local_TTL_out(local_TTL_flow[7]),
        .share_out_valid(share_flow_valid[7]),
        .result_out(pe_result[0]), .result_out_valid(pe_result_valid[0]),
        .result_out_ready(result_out_ready_0)

    );
    
    Tiny_LFU pe1 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[7]), 
        .local_in_valid(local_flow_valid[7]),
        .local_TTL(local_TTL_flow[7]),
        .share_in_valid(share_flow_valid[7]),
        .result_in(result_in_1), .result_in_valid(result_in_valid_1),
        .result_in_ready(result_in_ready_1),
        .data_out(data_flow[6]), 
        .local_out_valid(local_flow_valid[6]),
        .local_TTL_out(local_TTL_flow[6]),
        .share_out_valid(share_flow_valid[6]),
        .result_out(pe_result[1]), .result_out_valid(pe_result_valid[1]),
        .result_out_ready(result_out_ready_1)
    );
    
    Tiny_LFU pe2 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[6]), .local_in_valid(local_flow_valid[6]),
        .local_TTL(local_TTL_flow[6]),
        .share_in_valid(share_flow_valid[6]),
        .result_in(result_in_2), .result_in_valid(result_in_valid_2),
        .result_in_ready(result_in_ready_2),
        .data_out(data_flow[5]), 
        .local_out_valid(local_flow_valid[5]),
        .local_TTL_out(local_TTL_flow[5]),
        .share_out_valid(share_flow_valid[5]),
        .result_out(pe_result[2]), .result_out_valid(pe_result_valid[2]),
        .result_out_ready(result_out_ready_2)
    );
    
    Tiny_LFU pe3 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[5]), .local_in_valid(local_flow_valid[5]),
        .local_TTL(local_TTL_flow[5]),
        .share_in_valid(share_flow_valid[5]),
        .result_in(result_in_3), .result_in_valid(result_in_valid_3),
        .result_in_ready(result_in_ready_3),
        .data_out(data_flow[4]), 
        .local_out_valid(local_flow_valid[4]),
        .local_TTL_out(local_TTL_flow[4]),
        .share_out_valid(share_flow_valid[4]),
        .result_out(pe_result[3]), .result_out_valid(pe_result_valid[3]),
        .result_out_ready(result_out_ready_3)
    );
    
    Tiny_LFU pe4 (
        .clk(clk), .rst_n(rst_n),
        .data_in(pe4_data_in), .local_in_valid(pe4_local_in_valid),
        .local_TTL(pe4_local_ttl),
        .share_in_valid(pe4_share_in_valid),
        .result_in(result_in_4), .result_in_valid(result_in_valid_4),
        .result_in_ready(result_in_ready_4),
        .data_out(data_flow[3]), .local_out_valid(local_flow_valid[3]),
        .local_TTL_out(local_TTL_flow[3]),
        .share_out_valid(share_flow_valid[3]),
        .result_out(pe_result[4]), .result_out_valid(pe_result_valid[4]),
        .result_out_ready(result_out_ready_4)
    );
    
    Tiny_LFU pe5 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[3]), .local_in_valid(local_flow_valid[3]),
        .local_TTL(local_TTL_flow[3]),
        .share_in_valid(share_flow_valid[3]),
        .result_in(result_in_5), .result_in_valid(result_in_valid_5),
        .result_in_ready(result_in_ready_5),
        .data_out(data_flow[2]), .local_out_valid(local_flow_valid[2]),
        .local_TTL_out(local_TTL_flow[2]),
        .share_out_valid(share_flow_valid[2]),
        .result_out(pe_result[5]), .result_out_valid(pe_result_valid[5]),
        .result_out_ready(result_out_ready_5)
    );
    
    Tiny_LFU pe6 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[2]), .local_in_valid(local_flow_valid[2]),
        .local_TTL(local_TTL_flow[2]),
        .share_in_valid(share_flow_valid[2]),
        .result_in(result_in_6), .result_in_valid(result_in_valid_6),
        .result_in_ready(result_in_ready_6),
        .data_out(data_flow[1]), .local_out_valid(local_flow_valid[1]),
        .local_TTL_out(local_TTL_flow[1]),
        .share_out_valid(share_flow_valid[1]),
        .result_out(pe_result[6]), .result_out_valid(pe_result_valid[6]),
        .result_out_ready(result_out_ready_6)
    );
    
    Tiny_LFU pe7 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_flow[1]), .local_in_valid(local_flow_valid[1]),
        .local_TTL(local_TTL_flow[1]),
        .share_in_valid(share_flow_valid[1]),
        .result_in(result_in_7), .result_in_valid(result_in_valid_7),
        .result_in_ready(result_in_ready_7),
        .data_out(data_flow[0]), .local_out_valid(local_flow_valid[0]),
        .local_TTL_out(local_TTL_flow[0]),
        .share_out_valid(share_flow_valid[0]),
        .result_out(pe_result[7]), .result_out_valid(pe_result_valid[7]),
        .result_out_ready(result_out_ready_7)
    );
    
    // Assign outputs (pass through result from each PE)
    assign result_out_0 = pe_result[0];
    assign result_out_1 = pe_result[1];
    assign result_out_2 = pe_result[2];
    assign result_out_3 = pe_result[3];
    assign result_out_4 = pe_result[4];
    assign result_out_5 = pe_result[5];
    assign result_out_6 = pe_result[6];
    assign result_out_7 = pe_result[7];
    
    assign result_out_valid_0 = pe_result_valid[0];
    assign result_out_valid_1 = pe_result_valid[1];
    assign result_out_valid_2 = pe_result_valid[2];
    assign result_out_valid_3 = pe_result_valid[3];
    assign result_out_valid_4 = pe_result_valid[4];
    assign result_out_valid_5 = pe_result_valid[5];
    assign result_out_valid_6 = pe_result_valid[6];
    assign result_out_valid_7 = pe_result_valid[7];

`ifndef SYNTHESIS
    reg share_valid_dly_0;
    reg share_valid_dly_1;
    reg share_valid_dly_2;
    reg share_valid_dly_3;
    reg share_valid_dly_4;
    reg share_valid_dly_5;
    reg share_valid_dly_6;
    reg share_valid_dly_7;

    always @(posedge clk) begin
        if (!rst_n) begin
            share_valid_dly_0 <= 1'b0;
            share_valid_dly_1 <= 1'b0;
            share_valid_dly_2 <= 1'b0;
            share_valid_dly_3 <= 1'b0;
            share_valid_dly_4 <= 1'b0;
            share_valid_dly_5 <= 1'b0;
            share_valid_dly_6 <= 1'b0;
            share_valid_dly_7 <= 1'b0;
        end else begin
            share_valid_dly_0 <= share_flow_valid[8];
            share_valid_dly_1 <= share_flow_valid[7];
            share_valid_dly_2 <= share_flow_valid[6];
            share_valid_dly_3 <= share_flow_valid[5];
            share_valid_dly_4 <= share_flow_valid[4];
            share_valid_dly_5 <= share_flow_valid[3];
            share_valid_dly_6 <= share_flow_valid[2];
            share_valid_dly_7 <= share_flow_valid[1];
        end
    end
`endif

endmodule
