// Share Buffer Module - Stores and Distributes Share Data to Lines
//
// Behavior summary:
// 1) Accept 1024-bit input beats by valid/ready handshake.
// 2) Split each beat into 8x128-bit lanes and push into 8 FIFOs.
// 3) In compute_active phase, each lane starts after its own initial delay
//    (lane index 0..7). Once started, lane pops one word every DELAY cycles.

module share_buffer #(
	parameter FIFO_DEPTH = 64,
	parameter MKN_WIDTH = 16,
	parameter DELAY = 4
)(
	input  wire         clk,
	input  wire         rst_n,

	// External data input interface
	input  wire [1023:0] data_in,
	input  wire          data_in_valid,
	output wire          data_in_ready,

	// Compute control interface
	input  wire          compute_active,
	output wire    		 compute_end,
	input  wire  		 n_mode,
	input  wire    	     k_mode,

	// Output to 8 Line modules
	output wire [127:0]  share_out_0,
	output wire [127:0]  share_out_1,
	output wire [127:0]  share_out_2,
	output wire [127:0]  share_out_3,
	output wire [127:0]  share_out_4,
	output wire [127:0]  share_out_5,
	output wire [127:0]  share_out_6,
	output wire [127:0]  share_out_7,
	output wire          share_out_valid_0,
	output wire          share_out_valid_1,
	output wire          share_out_valid_2,
	output wire          share_out_valid_3,
	output wire          share_out_valid_4,
	output wire          share_out_valid_5,
	output wire          share_out_valid_6,
	output wire          share_out_valid_7
);

	localparam DIM = 8;
	localparam integer CNT_W = $clog2(FIFO_DEPTH) + 1;
	localparam integer DELAY_W = (DELAY <= 1) ? 1 : $clog2(DELAY);

	wire [DIM-1:0][127:0] fifo_read_data;
	wire [1:0] some_fifo_full;
	wire [1:0] fifo_empty;
	wire [DIM-1:0] fifo_write_ready;
	wire [CNT_W-1:0] fifo_count [0:DIM-1];

	wire fifo_write_en;
	wire [DIM-1:0] fifo_read_en;

	reg fifo_filled; // Indicates if at least once FIFO has received data

	wire all_fifos_empty;

	wire [1023:0] fifo_data_in = data_in;
	wire fifo_data_in_valid = data_in_valid;
	wire fifo_data_in_ready;

	wire [1023:0] fifo_data_out;
	wire fifo_data_out_valid;
	wire fifo_data_out_ready;

	share_fifo share_fifo_inst(
		.clk(clk),
		.rst_n(rst_n),
		.data_in(fifo_data_in),
		.data_in_valid(fifo_data_in_valid),
		.data_in_ready(fifo_data_in_ready),
		.k_mode(k_mode),
		.n_mode(n_mode),
		.active(compute_active),
		.data_out(fifo_data_out),
		.data_out_valid(fifo_data_out_valid),
		.data_out_ready(fifo_data_out_ready)
	);



	assign all_fifos_empty = &fifo_empty;
	assign data_in_ready = fifo_data_in_ready;
	assign fifo_data_out_ready = ~(|some_fifo_full);
	assign fifo_write_en = fifo_data_out_valid && fifo_data_out_ready;

	reg [1:0] activate;
	// DELAY = 4
	wire [2:0] latency = {!n_mode, n_mode, 1'b0};
	wire [1:0] fifo_pulse;

	fifo_4_group group0(
		.clk(clk),
		.rst_n(rst_n),
		.data_in(fifo_data_out[511:0]),
		.wr_en(fifo_write_en),
		.compute_active(compute_active),
		.activate(activate[0]),
		.latency(latency),
		.data_out(fifo_read_data[3:0]),
		.data_out_valid(fifo_read_en[3:0]),
		.all_fifo_empty(fifo_empty[0]),
		.some_fifo_full(some_fifo_full[0]),
		.fifo_pulse_out(fifo_pulse[0])
	);
	fifo_4_group group1(
		.clk(clk),
		.rst_n(rst_n),
		.data_in(fifo_data_out[1023:512]),
		.wr_en(fifo_write_en),
		.compute_active(compute_active),
		.activate(k_mode ? activate[1]: fifo_pulse[0]),
		.latency(latency),
		.data_out(fifo_read_data[7:4]),
		.data_out_valid(fifo_read_en[7:4]),
		.all_fifo_empty(fifo_empty[1]),
		.some_fifo_full(some_fifo_full[1]),
		.fifo_pulse_out(fifo_pulse[1])
	);

	integer i;
	always @(posedge clk) begin
		if (!rst_n || !compute_active) begin
			activate <= '0;
			fifo_filled <= 1'b0;
		end else begin
			if(!all_fifos_empty)begin
				activate <= {activate[0], 1'b1};
				fifo_filled <= 1'b1;
			end
		end
	end

	assign share_out_0 = fifo_read_data[0];
	assign share_out_1 = fifo_read_data[1];
	assign share_out_2 = fifo_read_data[2];
	assign share_out_3 = fifo_read_data[3];
	assign share_out_4 = fifo_read_data[4];
	assign share_out_5 = fifo_read_data[5];
	assign share_out_6 = fifo_read_data[6];
	assign share_out_7 = fifo_read_data[7];

	assign share_out_valid_0 = fifo_read_en[0];
	assign share_out_valid_1 = fifo_read_en[1];
	assign share_out_valid_2 = fifo_read_en[2];
	assign share_out_valid_3 = fifo_read_en[3];
	assign share_out_valid_4 = fifo_read_en[4];
	assign share_out_valid_5 = fifo_read_en[5];
	assign share_out_valid_6 = fifo_read_en[6];
	assign share_out_valid_7 = fifo_read_en[7];

	assign compute_end = fifo_filled && all_fifos_empty;
endmodule