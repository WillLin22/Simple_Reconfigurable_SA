module result_buffer #(
	parameter FIFO_DEPTH = 16,
	parameter DELAY = 4,
	parameter RESULT_WIDTH = 32
)(
	input  wire                     clk,
	input  wire                     rst_n,

	input  wire [8*RESULT_WIDTH-1:0] data_in,
	input  wire                     data_in_valid,
	output wire                     data_in_ready,

	input  wire                     compute_active,

	output wire [RESULT_WIDTH-1:0]  result_out_0,
	output wire [RESULT_WIDTH-1:0]  result_out_1,
	output wire [RESULT_WIDTH-1:0]  result_out_2,
	output wire [RESULT_WIDTH-1:0]  result_out_3,
	output wire [RESULT_WIDTH-1:0]  result_out_4,
	output wire [RESULT_WIDTH-1:0]  result_out_5,
	output wire [RESULT_WIDTH-1:0]  result_out_6,
	output wire [RESULT_WIDTH-1:0]  result_out_7,

	output wire                     result_out_valid_0,
	output wire                     result_out_valid_1,
	output wire                     result_out_valid_2,
	output wire                     result_out_valid_3,
	output wire                     result_out_valid_4,
	output wire                     result_out_valid_5,
	output wire                     result_out_valid_6,
	output wire                     result_out_valid_7,

	input wire 						result_out_ready_0,
	input wire 						result_out_ready_1,
	input wire 						result_out_ready_2,
	input wire 						result_out_ready_3,
	input wire 						result_out_ready_4,
	input wire 						result_out_ready_5,
	input wire 						result_out_ready_6,
	input wire 						result_out_ready_7
);

	localparam DIM = 8;
	localparam integer CNT_W = $clog2(FIFO_DEPTH) + 1;
	wire [RESULT_WIDTH-1:0] fifo_read_data [0:DIM-1];
	wire [DIM-1:0] fifo_full;
	wire [DIM-1:0] fifo_empty;
	wire [DIM-1:0] fifo_write_ready;
	wire [CNT_W-1:0] fifo_count [0:DIM-1];

	wire fifo_write_en;
	wire [DIM-1:0] fifo_read_en;

	assign data_in_ready = compute_active & ~(|fifo_full) && data_in_valid;
	assign fifo_write_en = data_in_valid & data_in_ready;

	genvar gi;
	generate
		for (gi = 0; gi < DIM; gi = gi + 1) begin : GEN_FIFO
			simple_fifo #(
				.DATA_WIDTH(RESULT_WIDTH),
				.DEPTH(FIFO_DEPTH)
			) u_fifo (
				.clk(clk),
				.rst_n(rst_n),
				.write_en(fifo_write_en),
				.write_data(data_in[gi*RESULT_WIDTH +: RESULT_WIDTH]),
				.read_en(fifo_read_en[gi]),
				.read_data(fifo_read_data[gi]),
				.clear(!compute_active),
				.full(fifo_full[gi]),
				.empty(fifo_empty[gi]),
				.write_ready(fifo_write_ready[gi]),
				.count(fifo_count[gi])
			);
		end
	endgenerate

	assign fifo_read_en[0] = result_out_ready_0 & result_out_valid_0;
	assign fifo_read_en[1] = result_out_ready_1 & result_out_valid_1;
	assign fifo_read_en[2] = result_out_ready_2 & result_out_valid_2;
	assign fifo_read_en[3] = result_out_ready_3 & result_out_valid_3;
	assign fifo_read_en[4] = result_out_ready_4 & result_out_valid_4;
	assign fifo_read_en[5] = result_out_ready_5 & result_out_valid_5;
	assign fifo_read_en[6] = result_out_ready_6 & result_out_valid_6;
	assign fifo_read_en[7] = result_out_ready_7 & result_out_valid_7;

	assign result_out_0 = fifo_read_data[0];
	assign result_out_1 = fifo_read_data[1];
	assign result_out_2 = fifo_read_data[2];
	assign result_out_3 = fifo_read_data[3];
	assign result_out_4 = fifo_read_data[4];
	assign result_out_5 = fifo_read_data[5];
	assign result_out_6 = fifo_read_data[6];
	assign result_out_7 = fifo_read_data[7];

	assign result_out_valid_0 = compute_active & (~fifo_empty[0] | fifo_write_en);
	assign result_out_valid_1 = compute_active & (~fifo_empty[1] | fifo_write_en);
	assign result_out_valid_2 = compute_active & (~fifo_empty[2] | fifo_write_en);
	assign result_out_valid_3 = compute_active & (~fifo_empty[3] | fifo_write_en);
	assign result_out_valid_4 = compute_active & (~fifo_empty[4] | fifo_write_en);
	assign result_out_valid_5 = compute_active & (~fifo_empty[5] | fifo_write_en);
	assign result_out_valid_6 = compute_active & (~fifo_empty[6] | fifo_write_en);
	assign result_out_valid_7 = compute_active & (~fifo_empty[7] | fifo_write_en);

endmodule
