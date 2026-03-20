// Result_Path Module - Result Aggregation and Output Stage
//
// Description:
//   Located at the top of the systolic array, aggregates 8 result channels
//   from the top Line module into a single 256-bit output.
//   Each channel has a 4-deep FIFO to buffer the result data.

module Result_Path #(
    parameter RESULT_WIDTH = 32,
    parameter FIFO_DEPTH = 8
)(
    input wire clk,
    input wire rst_n,
    
    // Input side - 8 result channels (32-bit each)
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

    output wire  all_fifos_empty,
    
    // Output side - 256-bit aggregated result
    output wire [255:0] result_out,
    output wire result_out_valid
);

    localparam integer COUNT_W = $clog2(FIFO_DEPTH) + 1;

    wire [RESULT_WIDTH-1:0] fifo_out_0;
    wire [RESULT_WIDTH-1:0] fifo_out_1;
    wire [RESULT_WIDTH-1:0] fifo_out_2;
    wire [RESULT_WIDTH-1:0] fifo_out_3;
    wire [RESULT_WIDTH-1:0] fifo_out_4;
    wire [RESULT_WIDTH-1:0] fifo_out_5;
    wire [RESULT_WIDTH-1:0] fifo_out_6;
    wire [RESULT_WIDTH-1:0] fifo_out_7;

    wire fifo_empty_0;
    wire fifo_empty_1;
    wire fifo_empty_2;
    wire fifo_empty_3;
    wire fifo_empty_4;
    wire fifo_empty_5;
    wire fifo_empty_6;
    wire fifo_empty_7;

    wire fifo_full_0;
    wire fifo_full_1;
    wire fifo_full_2;
    wire fifo_full_3;
    wire fifo_full_4;
    wire fifo_full_5;
    wire fifo_full_6;
    wire fifo_full_7;

    wire fifo_write_ready_0;
    wire fifo_write_ready_1;
    wire fifo_write_ready_2;
    wire fifo_write_ready_3;
    wire fifo_write_ready_4;
    wire fifo_write_ready_5;
    wire fifo_write_ready_6;
    wire fifo_write_ready_7;

    wire [COUNT_W-1:0] fifo_count_0;
    wire [COUNT_W-1:0] fifo_count_1;
    wire [COUNT_W-1:0] fifo_count_2;
    wire [COUNT_W-1:0] fifo_count_3;
    wire [COUNT_W-1:0] fifo_count_4;
    wire [COUNT_W-1:0] fifo_count_5;
    wire [COUNT_W-1:0] fifo_count_6;
    wire [COUNT_W-1:0] fifo_count_7;

    wire all_fifo_valid;

    assign all_fifo_valid = !fifo_empty_0 && !fifo_empty_1 && !fifo_empty_2 && !fifo_empty_3 &&
                            !fifo_empty_4 && !fifo_empty_5 && !fifo_empty_6 && !fifo_empty_7;

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_0 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_0),
        .write_data(result_in_0),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_0),
        .clear(1'b0),
        .full(fifo_full_0),
        .empty(fifo_empty_0),
        .write_ready(fifo_write_ready_0),
        .count(fifo_count_0)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_1 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_1),
        .write_data(result_in_1),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_1),
        .clear(1'b0),
        .full(fifo_full_1),
        .empty(fifo_empty_1),
        .write_ready(fifo_write_ready_1),
        .count(fifo_count_1)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_2 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_2),
        .write_data(result_in_2),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_2),
        .clear(1'b0),
        .full(fifo_full_2),
        .empty(fifo_empty_2),
        .write_ready(fifo_write_ready_2),
        .count(fifo_count_2)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_3 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_3),
        .write_data(result_in_3),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_3),
        .clear(1'b0),
        .full(fifo_full_3),
        .empty(fifo_empty_3),
        .write_ready(fifo_write_ready_3),
        .count(fifo_count_3)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_4 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_4),
        .write_data(result_in_4),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_4),
        .clear(1'b0),
        .full(fifo_full_4),
        .empty(fifo_empty_4),
        .write_ready(fifo_write_ready_4),
        .count(fifo_count_4)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_5 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_5),
        .write_data(result_in_5),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_5),
        .clear(1'b0),
        .full(fifo_full_5),
        .empty(fifo_empty_5),
        .write_ready(fifo_write_ready_5),
        .count(fifo_count_5)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_6 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_6),
        .write_data(result_in_6),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_6),
        .clear(1'b0),
        .full(fifo_full_6),
        .empty(fifo_empty_6),
        .write_ready(fifo_write_ready_6),
        .count(fifo_count_6)
    );

    simple_fifo #(
        .DATA_WIDTH(RESULT_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) fifo_7 (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(result_in_valid_7),
        .write_data(result_in_7),
        .read_en(all_fifo_valid),
        .read_data(fifo_out_7),
        .clear(1'b0),
        .full(fifo_full_7),
        .empty(fifo_empty_7),
        .write_ready(fifo_write_ready_7),
        .count(fifo_count_7)
    );

    assign result_out = {
        fifo_out_0, fifo_out_1, fifo_out_2, fifo_out_3,
        fifo_out_4, fifo_out_5, fifo_out_6, fifo_out_7
    };

    assign result_out_valid = all_fifo_valid;
    assign all_fifos_empty = fifo_empty_0 && fifo_empty_1 && fifo_empty_2 && fifo_empty_3 && fifo_empty_4 && fifo_empty_5 && fifo_empty_6 && fifo_empty_7;

endmodule
