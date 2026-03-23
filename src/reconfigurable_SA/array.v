// Array Module - Systolic Array Top-Level Controller
//
// Description:
//   Integrates 8 Line modules (arranged vertically) and 1 Result_Path module
//   to form a complete 8x8 systolic array.

module Array #(
    parameter INPUT_DATA_WIDTH = 128,
    parameter RESULT_WIDTH = 32
)
(
    input wire clk,
    input wire rst_n,
    
    // Input side: 1024-bit local, 1024-bit share (8 lines x 128-bit each)
    input wire [8*INPUT_DATA_WIDTH-1:0] data_in,
    input wire [7:0] local_in_valid,
    input wire [8*$clog2(8) - 1:0] local_TTL, // Time-to-live for local data
    input wire [7:0] share_in_valid,
    input wire k_mode,
    input wire n_mode,
    input wire [8*RESULT_WIDTH-1:0] result_in,
    input wire [7:0] result_in_valid,
    output wire [7:0] result_in_ready, // Ready signals for incoming results

    output wire result_end,
    
    // Output side: 256-bit result (8 x 32-bit)
    output wire [8*RESULT_WIDTH-1:0] result_out,
    output wire result_out_valid
);

    localparam DIM = 8;

    // Internal interconnect wires between Line modules
    // Result data flows from each line to the next line (bottom to top)
    wire [RESULT_WIDTH-1:0] line_result[0:DIM-1][0:DIM-1];      // [line_index][pe_index]
    wire line_result_valid[0:DIM-1][0:DIM-1];
    wire line_result_ready[0:DIM-1][0:DIM-1];

    wire line0_result_in_ready_0;
    wire line0_result_in_ready_1;
    wire line0_result_in_ready_2;
    wire line0_result_in_ready_3;
    wire line0_result_in_ready_4;
    wire line0_result_in_ready_5;
    wire line0_result_in_ready_6;
    wire line0_result_in_ready_7;

    wire line4_result_in_ready_0;
    wire line4_result_in_ready_1;
    wire line4_result_in_ready_2;
    wire line4_result_in_ready_3;
    wire line4_result_in_ready_4;
    wire line4_result_in_ready_5;
    wire line4_result_in_ready_6;
    wire line4_result_in_ready_7;

    wire [7:0] line0_ready_vec;
    wire [7:0] line4_ready_vec;
    wire [7:0] line3_valid_vec;
    wire [7:0] line7_valid_vec;
    wire ready_conflict;
    wire valid_conflict;

    assign line0_ready_vec = {
        line0_result_in_ready_7, line0_result_in_ready_6, line0_result_in_ready_5, line0_result_in_ready_4,
        line0_result_in_ready_3, line0_result_in_ready_2, line0_result_in_ready_1, line0_result_in_ready_0
    };

    assign line4_ready_vec = {
        line4_result_in_ready_7, line4_result_in_ready_6, line4_result_in_ready_5, line4_result_in_ready_4,
        line4_result_in_ready_3, line4_result_in_ready_2, line4_result_in_ready_1, line4_result_in_ready_0
    };

    assign line3_valid_vec = {
        line_result_valid[3][7], line_result_valid[3][6], line_result_valid[3][5], line_result_valid[3][4],
        line_result_valid[3][3], line_result_valid[3][2], line_result_valid[3][1], line_result_valid[3][0]
    };

    assign line7_valid_vec = {
        line_result_valid[7][7], line_result_valid[7][6], line_result_valid[7][5], line_result_valid[7][4],
        line_result_valid[7][3], line_result_valid[7][2], line_result_valid[7][1], line_result_valid[7][0]
    };

    assign ready_conflict = k_mode && (|(line0_ready_vec & line4_ready_vec));
    assign valid_conflict = k_mode && (|(line3_valid_vec & line7_valid_vec));
    
    // =========================================================================
    // Instantiate 8 Line modules (indexed 0-7 from bottom to top)
    // =========================================================================
    
    // Line 0 (Bottom line) - no lower line, so result input is zero
    Line #(
        .CHECK_ALIGN(1'b1)
    ) line0 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[0*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]), 
        .local_in_valid(local_in_valid[0]),
        .local_TTL(local_TTL[0*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[0]),
        .n_mode(n_mode),
        .result_in_0(result_in[0*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_0(result_in_valid[0]), .result_in_ready_0(line0_result_in_ready_0),
        .result_in_1(result_in[1*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_1(result_in_valid[1]), .result_in_ready_1(line0_result_in_ready_1),
        .result_in_2(result_in[2*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_2(result_in_valid[2]), .result_in_ready_2(line0_result_in_ready_2),
        .result_in_3(result_in[3*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_3(result_in_valid[3]), .result_in_ready_3(line0_result_in_ready_3),
        .result_in_4(result_in[4*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_4(result_in_valid[4]), .result_in_ready_4(line0_result_in_ready_4),
        .result_in_5(result_in[5*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_5(result_in_valid[5]), .result_in_ready_5(line0_result_in_ready_5),
        .result_in_6(result_in[6*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_6(result_in_valid[6]), .result_in_ready_6(line0_result_in_ready_6),
        .result_in_7(result_in[7*RESULT_WIDTH +: RESULT_WIDTH]), .result_in_valid_7(result_in_valid[7]), .result_in_ready_7(line0_result_in_ready_7),
        .result_out_0(line_result[0][0]), .result_out_valid_0(line_result_valid[0][0]), .result_out_ready_0(line_result_ready[0][0]),
        .result_out_1(line_result[0][1]), .result_out_valid_1(line_result_valid[0][1]), .result_out_ready_1(line_result_ready[0][1]),
        .result_out_2(line_result[0][2]), .result_out_valid_2(line_result_valid[0][2]), .result_out_ready_2(line_result_ready[0][2]),
        .result_out_3(line_result[0][3]), .result_out_valid_3(line_result_valid[0][3]), .result_out_ready_3(line_result_ready[0][3]),
        .result_out_4(line_result[0][4]), .result_out_valid_4(line_result_valid[0][4]), .result_out_ready_4(line_result_ready[0][4]),
        .result_out_5(line_result[0][5]), .result_out_valid_5(line_result_valid[0][5]), .result_out_ready_5(line_result_ready[0][5]),
        .result_out_6(line_result[0][6]), .result_out_valid_6(line_result_valid[0][6]), .result_out_ready_6(line_result_ready[0][6]),
        .result_out_7(line_result[0][7]), .result_out_valid_7(line_result_valid[0][7]), .result_out_ready_7(line_result_ready[0][7])
    );
    
    // Lines 1-7
    Line line1 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[1*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[1]),
        .local_TTL(local_TTL[1*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[1]),
        .n_mode(n_mode),
        .result_in_0(line_result[0][0]), .result_in_valid_0(line_result_valid[0][0]), .result_in_ready_0(line_result_ready[0][0]),
        .result_in_1(line_result[0][1]), .result_in_valid_1(line_result_valid[0][1]), .result_in_ready_1(line_result_ready[0][1]),
        .result_in_2(line_result[0][2]), .result_in_valid_2(line_result_valid[0][2]), .result_in_ready_2(line_result_ready[0][2]),
        .result_in_3(line_result[0][3]), .result_in_valid_3(line_result_valid[0][3]), .result_in_ready_3(line_result_ready[0][3]),
        .result_in_4(line_result[0][4]), .result_in_valid_4(line_result_valid[0][4]), .result_in_ready_4(line_result_ready[0][4]),
        .result_in_5(line_result[0][5]), .result_in_valid_5(line_result_valid[0][5]), .result_in_ready_5(line_result_ready[0][5]),
        .result_in_6(line_result[0][6]), .result_in_valid_6(line_result_valid[0][6]), .result_in_ready_6(line_result_ready[0][6]),
        .result_in_7(line_result[0][7]), .result_in_valid_7(line_result_valid[0][7]), .result_in_ready_7(line_result_ready[0][7]),
        .result_out_0(line_result[1][0]), .result_out_valid_0(line_result_valid[1][0]), .result_out_ready_0(line_result_ready[1][0]),
        .result_out_1(line_result[1][1]), .result_out_valid_1(line_result_valid[1][1]), .result_out_ready_1(line_result_ready[1][1]),
        .result_out_2(line_result[1][2]), .result_out_valid_2(line_result_valid[1][2]), .result_out_ready_2(line_result_ready[1][2]),
        .result_out_3(line_result[1][3]), .result_out_valid_3(line_result_valid[1][3]), .result_out_ready_3(line_result_ready[1][3]),
        .result_out_4(line_result[1][4]), .result_out_valid_4(line_result_valid[1][4]), .result_out_ready_4(line_result_ready[1][4]),
        .result_out_5(line_result[1][5]), .result_out_valid_5(line_result_valid[1][5]), .result_out_ready_5(line_result_ready[1][5]),
        .result_out_6(line_result[1][6]), .result_out_valid_6(line_result_valid[1][6]), .result_out_ready_6(line_result_ready[1][6]),
        .result_out_7(line_result[1][7]), .result_out_valid_7(line_result_valid[1][7]), .result_out_ready_7(line_result_ready[1][7])
    );
    
    Line line2 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[2*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[2]),
        .local_TTL(local_TTL[2*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[2]),
        .n_mode(n_mode),
        .result_in_0(line_result[1][0]), .result_in_valid_0(line_result_valid[1][0]), .result_in_ready_0(line_result_ready[1][0]),
        .result_in_1(line_result[1][1]), .result_in_valid_1(line_result_valid[1][1]), .result_in_ready_1(line_result_ready[1][1]),
        .result_in_2(line_result[1][2]), .result_in_valid_2(line_result_valid[1][2]), .result_in_ready_2(line_result_ready[1][2]),
        .result_in_3(line_result[1][3]), .result_in_valid_3(line_result_valid[1][3]), .result_in_ready_3(line_result_ready[1][3]),
        .result_in_4(line_result[1][4]), .result_in_valid_4(line_result_valid[1][4]), .result_in_ready_4(line_result_ready[1][4]),
        .result_in_5(line_result[1][5]), .result_in_valid_5(line_result_valid[1][5]), .result_in_ready_5(line_result_ready[1][5]),
        .result_in_6(line_result[1][6]), .result_in_valid_6(line_result_valid[1][6]), .result_in_ready_6(line_result_ready[1][6]),
        .result_in_7(line_result[1][7]), .result_in_valid_7(line_result_valid[1][7]), .result_in_ready_7(line_result_ready[1][7]),
        .result_out_0(line_result[2][0]), .result_out_valid_0(line_result_valid[2][0]), .result_out_ready_0(line_result_ready[2][0]),
        .result_out_1(line_result[2][1]), .result_out_valid_1(line_result_valid[2][1]), .result_out_ready_1(line_result_ready[2][1]),
        .result_out_2(line_result[2][2]), .result_out_valid_2(line_result_valid[2][2]), .result_out_ready_2(line_result_ready[2][2]),
        .result_out_3(line_result[2][3]), .result_out_valid_3(line_result_valid[2][3]), .result_out_ready_3(line_result_ready[2][3]),
        .result_out_4(line_result[2][4]), .result_out_valid_4(line_result_valid[2][4]), .result_out_ready_4(line_result_ready[2][4]),
        .result_out_5(line_result[2][5]), .result_out_valid_5(line_result_valid[2][5]), .result_out_ready_5(line_result_ready[2][5]),
        .result_out_6(line_result[2][6]), .result_out_valid_6(line_result_valid[2][6]), .result_out_ready_6(line_result_ready[2][6]),
        .result_out_7(line_result[2][7]), .result_out_valid_7(line_result_valid[2][7]), .result_out_ready_7(line_result_ready[2][7])
    );
    
    Line line3 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[3*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[3]),
        .local_TTL(local_TTL[3*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[3]),
        .n_mode(n_mode),
        .result_in_0(line_result[2][0]), .result_in_valid_0(line_result_valid[2][0]), .result_in_ready_0(line_result_ready[2][0]),
        .result_in_1(line_result[2][1]), .result_in_valid_1(line_result_valid[2][1]), .result_in_ready_1(line_result_ready[2][1]),
        .result_in_2(line_result[2][2]), .result_in_valid_2(line_result_valid[2][2]), .result_in_ready_2(line_result_ready[2][2]),
        .result_in_3(line_result[2][3]), .result_in_valid_3(line_result_valid[2][3]), .result_in_ready_3(line_result_ready[2][3]),
        .result_in_4(line_result[2][4]), .result_in_valid_4(line_result_valid[2][4]), .result_in_ready_4(line_result_ready[2][4]),
        .result_in_5(line_result[2][5]), .result_in_valid_5(line_result_valid[2][5]), .result_in_ready_5(line_result_ready[2][5]),
        .result_in_6(line_result[2][6]), .result_in_valid_6(line_result_valid[2][6]), .result_in_ready_6(line_result_ready[2][6]),
        .result_in_7(line_result[2][7]), .result_in_valid_7(line_result_valid[2][7]), .result_in_ready_7(line_result_ready[2][7]),
        .result_out_0(line_result[3][0]), .result_out_valid_0(line_result_valid[3][0]), .result_out_ready_0(line_result_ready[3][0]),
        .result_out_1(line_result[3][1]), .result_out_valid_1(line_result_valid[3][1]), .result_out_ready_1(line_result_ready[3][1]),
        .result_out_2(line_result[3][2]), .result_out_valid_2(line_result_valid[3][2]), .result_out_ready_2(line_result_ready[3][2]),
        .result_out_3(line_result[3][3]), .result_out_valid_3(line_result_valid[3][3]), .result_out_ready_3(line_result_ready[3][3]),
        .result_out_4(line_result[3][4]), .result_out_valid_4(line_result_valid[3][4]), .result_out_ready_4(line_result_ready[3][4]),
        .result_out_5(line_result[3][5]), .result_out_valid_5(line_result_valid[3][5]), .result_out_ready_5(line_result_ready[3][5]),
        .result_out_6(line_result[3][6]), .result_out_valid_6(line_result_valid[3][6]), .result_out_ready_6(line_result_ready[3][6]),
        .result_out_7(line_result[3][7]), .result_out_valid_7(line_result_valid[3][7]), .result_out_ready_7(line_result_ready[3][7])
    );
    
    Line line4 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[4*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[4]),
        .local_TTL(local_TTL[4*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[4]),
        .n_mode(n_mode),
        .result_in_0(k_mode ? result_in[0*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][0]), .result_in_valid_0(k_mode ? result_in_valid[0] : line_result_valid[3][0]), .result_in_ready_0(line4_result_in_ready_0),
        .result_in_1(k_mode ? result_in[1*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][1]), .result_in_valid_1(k_mode ? result_in_valid[1] : line_result_valid[3][1]), .result_in_ready_1(line4_result_in_ready_1),
        .result_in_2(k_mode ? result_in[2*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][2]), .result_in_valid_2(k_mode ? result_in_valid[2] : line_result_valid[3][2]), .result_in_ready_2(line4_result_in_ready_2),
        .result_in_3(k_mode ? result_in[3*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][3]), .result_in_valid_3(k_mode ? result_in_valid[3] : line_result_valid[3][3]), .result_in_ready_3(line4_result_in_ready_3),
        .result_in_4(k_mode ? result_in[4*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][4]), .result_in_valid_4(k_mode ? result_in_valid[4] : line_result_valid[3][4]), .result_in_ready_4(line4_result_in_ready_4),
        .result_in_5(k_mode ? result_in[5*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][5]), .result_in_valid_5(k_mode ? result_in_valid[5] : line_result_valid[3][5]), .result_in_ready_5(line4_result_in_ready_5),
        .result_in_6(k_mode ? result_in[6*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][6]), .result_in_valid_6(k_mode ? result_in_valid[6] : line_result_valid[3][6]), .result_in_ready_6(line4_result_in_ready_6),
        .result_in_7(k_mode ? result_in[7*RESULT_WIDTH +: RESULT_WIDTH] : line_result[3][7]), .result_in_valid_7(k_mode ? result_in_valid[7] : line_result_valid[3][7]), .result_in_ready_7(line4_result_in_ready_7),
        .result_out_0(line_result[4][0]), .result_out_valid_0(line_result_valid[4][0]), .result_out_ready_0(line_result_ready[4][0]),
        .result_out_1(line_result[4][1]), .result_out_valid_1(line_result_valid[4][1]), .result_out_ready_1(line_result_ready[4][1]),
        .result_out_2(line_result[4][2]), .result_out_valid_2(line_result_valid[4][2]), .result_out_ready_2(line_result_ready[4][2]),
        .result_out_3(line_result[4][3]), .result_out_valid_3(line_result_valid[4][3]), .result_out_ready_3(line_result_ready[4][3]),
        .result_out_4(line_result[4][4]), .result_out_valid_4(line_result_valid[4][4]), .result_out_ready_4(line_result_ready[4][4]),
        .result_out_5(line_result[4][5]), .result_out_valid_5(line_result_valid[4][5]), .result_out_ready_5(line_result_ready[4][5]),
        .result_out_6(line_result[4][6]), .result_out_valid_6(line_result_valid[4][6]), .result_out_ready_6(line_result_ready[4][6]),
        .result_out_7(line_result[4][7]), .result_out_valid_7(line_result_valid[4][7]), .result_out_ready_7(line_result_ready[4][7])
    );
    
    Line line5 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[5*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[5]),
        .local_TTL(local_TTL[5*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[5]),
        .n_mode(n_mode),
        .result_in_0(line_result[4][0]), .result_in_valid_0(line_result_valid[4][0]), .result_in_ready_0(line_result_ready[4][0]),
        .result_in_1(line_result[4][1]), .result_in_valid_1(line_result_valid[4][1]), .result_in_ready_1(line_result_ready[4][1]),
        .result_in_2(line_result[4][2]), .result_in_valid_2(line_result_valid[4][2]), .result_in_ready_2(line_result_ready[4][2]),
        .result_in_3(line_result[4][3]), .result_in_valid_3(line_result_valid[4][3]), .result_in_ready_3(line_result_ready[4][3]),
        .result_in_4(line_result[4][4]), .result_in_valid_4(line_result_valid[4][4]), .result_in_ready_4(line_result_ready[4][4]),
        .result_in_5(line_result[4][5]), .result_in_valid_5(line_result_valid[4][5]), .result_in_ready_5(line_result_ready[4][5]),
        .result_in_6(line_result[4][6]), .result_in_valid_6(line_result_valid[4][6]), .result_in_ready_6(line_result_ready[4][6]),
        .result_in_7(line_result[4][7]), .result_in_valid_7(line_result_valid[4][7]), .result_in_ready_7(line_result_ready[4][7]),
        .result_out_0(line_result[5][0]), .result_out_valid_0(line_result_valid[5][0]), .result_out_ready_0(line_result_ready[5][0]),
        .result_out_1(line_result[5][1]), .result_out_valid_1(line_result_valid[5][1]), .result_out_ready_1(line_result_ready[5][1]),
        .result_out_2(line_result[5][2]), .result_out_valid_2(line_result_valid[5][2]), .result_out_ready_2(line_result_ready[5][2]),
        .result_out_3(line_result[5][3]), .result_out_valid_3(line_result_valid[5][3]), .result_out_ready_3(line_result_ready[5][3]),
        .result_out_4(line_result[5][4]), .result_out_valid_4(line_result_valid[5][4]), .result_out_ready_4(line_result_ready[5][4]),
        .result_out_5(line_result[5][5]), .result_out_valid_5(line_result_valid[5][5]), .result_out_ready_5(line_result_ready[5][5]),
        .result_out_6(line_result[5][6]), .result_out_valid_6(line_result_valid[5][6]), .result_out_ready_6(line_result_ready[5][6]),
        .result_out_7(line_result[5][7]), .result_out_valid_7(line_result_valid[5][7]), .result_out_ready_7(line_result_ready[5][7])
    );
    
    Line line6 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[6*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[6]),
        .local_TTL(local_TTL[6*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[6]),
        .n_mode(n_mode),
        .result_in_0(line_result[5][0]), .result_in_valid_0(line_result_valid[5][0]), .result_in_ready_0(line_result_ready[5][0]),
        .result_in_1(line_result[5][1]), .result_in_valid_1(line_result_valid[5][1]), .result_in_ready_1(line_result_ready[5][1]),
        .result_in_2(line_result[5][2]), .result_in_valid_2(line_result_valid[5][2]), .result_in_ready_2(line_result_ready[5][2]),
        .result_in_3(line_result[5][3]), .result_in_valid_3(line_result_valid[5][3]), .result_in_ready_3(line_result_ready[5][3]),
        .result_in_4(line_result[5][4]), .result_in_valid_4(line_result_valid[5][4]), .result_in_ready_4(line_result_ready[5][4]),
        .result_in_5(line_result[5][5]), .result_in_valid_5(line_result_valid[5][5]), .result_in_ready_5(line_result_ready[5][5]),
        .result_in_6(line_result[5][6]), .result_in_valid_6(line_result_valid[5][6]), .result_in_ready_6(line_result_ready[5][6]),
        .result_in_7(line_result[5][7]), .result_in_valid_7(line_result_valid[5][7]), .result_in_ready_7(line_result_ready[5][7]),
        .result_out_0(line_result[6][0]), .result_out_valid_0(line_result_valid[6][0]), .result_out_ready_0(line_result_ready[6][0]),
        .result_out_1(line_result[6][1]), .result_out_valid_1(line_result_valid[6][1]), .result_out_ready_1(line_result_ready[6][1]),
        .result_out_2(line_result[6][2]), .result_out_valid_2(line_result_valid[6][2]), .result_out_ready_2(line_result_ready[6][2]),
        .result_out_3(line_result[6][3]), .result_out_valid_3(line_result_valid[6][3]), .result_out_ready_3(line_result_ready[6][3]),
        .result_out_4(line_result[6][4]), .result_out_valid_4(line_result_valid[6][4]), .result_out_ready_4(line_result_ready[6][4]),
        .result_out_5(line_result[6][5]), .result_out_valid_5(line_result_valid[6][5]), .result_out_ready_5(line_result_ready[6][5]),
        .result_out_6(line_result[6][6]), .result_out_valid_6(line_result_valid[6][6]), .result_out_ready_6(line_result_ready[6][6]),
        .result_out_7(line_result[6][7]), .result_out_valid_7(line_result_valid[6][7]), .result_out_ready_7(line_result_ready[6][7])
    );
    
    Line line7 (
        .clk(clk), .rst_n(rst_n),
        .data_in(data_in[7*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH]),
        .local_in_valid(local_in_valid[7]),
        .local_TTL(local_TTL[7*$clog2(DIM) +: $clog2(DIM)]),
        .share_in_valid(share_in_valid[7]),
        .n_mode(n_mode),
        .result_in_0(line_result[6][0]), .result_in_valid_0(line_result_valid[6][0]), .result_in_ready_0(line_result_ready[6][0]),
        .result_in_1(line_result[6][1]), .result_in_valid_1(line_result_valid[6][1]), .result_in_ready_1(line_result_ready[6][1]),
        .result_in_2(line_result[6][2]), .result_in_valid_2(line_result_valid[6][2]), .result_in_ready_2(line_result_ready[6][2]),
        .result_in_3(line_result[6][3]), .result_in_valid_3(line_result_valid[6][3]), .result_in_ready_3(line_result_ready[6][3]),
        .result_in_4(line_result[6][4]), .result_in_valid_4(line_result_valid[6][4]), .result_in_ready_4(line_result_ready[6][4]),
        .result_in_5(line_result[6][5]), .result_in_valid_5(line_result_valid[6][5]), .result_in_ready_5(line_result_ready[6][5]),
        .result_in_6(line_result[6][6]), .result_in_valid_6(line_result_valid[6][6]), .result_in_ready_6(line_result_ready[6][6]),
        .result_in_7(line_result[6][7]), .result_in_valid_7(line_result_valid[6][7]), .result_in_ready_7(line_result_ready[6][7]),
        .result_out_0(line_result[7][0]), .result_out_valid_0(line_result_valid[7][0]), .result_out_ready_0(line_result_ready[7][0]),
        .result_out_1(line_result[7][1]), .result_out_valid_1(line_result_valid[7][1]), .result_out_ready_1(line_result_ready[7][1]),
        .result_out_2(line_result[7][2]), .result_out_valid_2(line_result_valid[7][2]), .result_out_ready_2(line_result_ready[7][2]),
        .result_out_3(line_result[7][3]), .result_out_valid_3(line_result_valid[7][3]), .result_out_ready_3(line_result_ready[7][3]),
        .result_out_4(line_result[7][4]), .result_out_valid_4(line_result_valid[7][4]), .result_out_ready_4(line_result_ready[7][4]),
        .result_out_5(line_result[7][5]), .result_out_valid_5(line_result_valid[7][5]), .result_out_ready_5(line_result_ready[7][5]),
        .result_out_6(line_result[7][6]), .result_out_valid_6(line_result_valid[7][6]), .result_out_ready_6(line_result_ready[7][6]),
        .result_out_7(line_result[7][7]), .result_out_valid_7(line_result_valid[7][7]), .result_out_ready_7(line_result_ready[7][7]) 
    );
    
    // =========================================================================
    // Result_Path: Aggregate results from top line (line 7)
    // =========================================================================
    Result_Path #(
        .FIFO_DEPTH(16)
    ) result_path_inst (
        .clk(clk), .rst_n(rst_n),
        .result_in_0((k_mode && line_result_valid[3][0]) ? line_result[3][0] : line_result[7][0]), .result_in_valid_0(k_mode ? (line_result_valid[3][0] | line_result_valid[7][0]) : line_result_valid[7][0]),
        .result_in_1((k_mode && line_result_valid[3][1]) ? line_result[3][1] : line_result[7][1]), .result_in_valid_1(k_mode ? (line_result_valid[3][1] | line_result_valid[7][1]) : line_result_valid[7][1]),
        .result_in_2((k_mode && line_result_valid[3][2]) ? line_result[3][2] : line_result[7][2]), .result_in_valid_2(k_mode ? (line_result_valid[3][2] | line_result_valid[7][2]) : line_result_valid[7][2]),
        .result_in_3((k_mode && line_result_valid[3][3]) ? line_result[3][3] : line_result[7][3]), .result_in_valid_3(k_mode ? (line_result_valid[3][3] | line_result_valid[7][3]) : line_result_valid[7][3]),
        .result_in_4((k_mode && line_result_valid[3][4]) ? line_result[3][4] : line_result[7][4]), .result_in_valid_4(k_mode ? (line_result_valid[3][4] | line_result_valid[7][4]) : line_result_valid[7][4]),
        .result_in_5((k_mode && line_result_valid[3][5]) ? line_result[3][5] : line_result[7][5]), .result_in_valid_5(k_mode ? (line_result_valid[3][5] | line_result_valid[7][5]) : line_result_valid[7][5]),
        .result_in_6((k_mode && line_result_valid[3][6]) ? line_result[3][6] : line_result[7][6]), .result_in_valid_6(k_mode ? (line_result_valid[3][6] | line_result_valid[7][6]) : line_result_valid[7][6]),
        .result_in_7((k_mode && line_result_valid[3][7]) ? line_result[3][7] : line_result[7][7]), .result_in_valid_7(k_mode ? (line_result_valid[3][7] | line_result_valid[7][7]) : line_result_valid[7][7]),
        .all_fifos_empty(result_end),
        .result_out(result_out), .result_out_valid(result_out_valid)
    );

    assign line_result_ready[3][0] = line4_result_in_ready_0;
    assign line_result_ready[3][1] = line4_result_in_ready_1;
    assign line_result_ready[3][2] = line4_result_in_ready_2;
    assign line_result_ready[3][3] = line4_result_in_ready_3;
    assign line_result_ready[3][4] = line4_result_in_ready_4;
    assign line_result_ready[3][5] = line4_result_in_ready_5;
    assign line_result_ready[3][6] = line4_result_in_ready_6;
    assign line_result_ready[3][7] = line4_result_in_ready_7;

    assign result_in_ready[0] = k_mode ? (line0_result_in_ready_0 | line4_result_in_ready_0) : line0_result_in_ready_0;
    assign result_in_ready[1] = k_mode ? (line0_result_in_ready_1 | line4_result_in_ready_1) : line0_result_in_ready_1;
    assign result_in_ready[2] = k_mode ? (line0_result_in_ready_2 | line4_result_in_ready_2) : line0_result_in_ready_2;
    assign result_in_ready[3] = k_mode ? (line0_result_in_ready_3 | line4_result_in_ready_3) : line0_result_in_ready_3;
    assign result_in_ready[4] = k_mode ? (line0_result_in_ready_4 | line4_result_in_ready_4) : line0_result_in_ready_4;
    assign result_in_ready[5] = k_mode ? (line0_result_in_ready_5 | line4_result_in_ready_5) : line0_result_in_ready_5;
    assign result_in_ready[6] = k_mode ? (line0_result_in_ready_6 | line4_result_in_ready_6) : line0_result_in_ready_6;
    assign result_in_ready[7] = k_mode ? (line0_result_in_ready_7 | line4_result_in_ready_7) : line0_result_in_ready_7;

    assign line_result_ready[7][0] = 1;
    assign line_result_ready[7][1] = 1;
    assign line_result_ready[7][2] = 1;
    assign line_result_ready[7][3] = 1;
    assign line_result_ready[7][4] = 1;
    assign line_result_ready[7][5] = 1;
    assign line_result_ready[7][6] = 1;
    assign line_result_ready[7][7] = 1;

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (ready_conflict) begin
            $display("[Array][ERROR] k_mode ready conflict at time %0t, line0_ready=%b line4_ready=%b", $time, line0_ready_vec, line4_ready_vec);
        end
        if (valid_conflict) begin
            $display("[Array][ERROR] k_mode valid conflict at time %0t, line3_valid=%b line7_valid=%b", $time, line3_valid_vec, line7_valid_vec);
        end
    end
`endif

endmodule
