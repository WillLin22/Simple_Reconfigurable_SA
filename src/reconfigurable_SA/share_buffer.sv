// Share Buffer Module - Stores and Distributes Share Data to Lines
//
// Reconfigurable behavior summary:
// 1) k_mode=0,n_mode=0: same as simple_SA behavior.
// 2) k_mode=1: line0-3 (group A) and line4-7 (group B) are scheduled with
//    one-cycle phase offset while preserving in-group delay shape.
// 3) n_mode=1: issue period is doubled (DELAY -> DELAY/2).
// 4) k_mode=1,n_mode=1: input writes are alternated between group A/B and
//    each group consumes low/high 512-bit half in turn.

module share_buffer #(
	parameter FIFO_DEPTH = 64,
	parameter MKN_WIDTH = 16,
	parameter DELAY = 4
)(
	input  wire         clk,
	input  wire         rst_n,

	input  wire [1023:0] data_in,
	input  wire          data_in_valid,
	output wire          data_in_ready,

	input  wire          k_mode,
	input  wire          n_mode,

	input  wire          compute_active,
	output wire    	 compute_end,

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
	localparam integer PERIOD_N = (DELAY > 1) ? (DELAY/2) : 1;
	localparam integer SCHED_W = $clog2(DIM * DELAY + 2);

	wire [127:0] fifo_read_data [0:DIM-1];
	wire [DIM-1:0] fifo_full;
	wire [DIM-1:0] fifo_empty;
	wire [DIM-1:0] fifo_write_ready;
	wire [CNT_W-1:0] fifo_count [0:DIM-1];

	reg  [DIM-1:0] fifo_write_en;
	reg  [127:0] fifo_write_data [0:DIM-1];
	reg  [DIM-1:0] fifo_read_en;

	reg [SCHED_W-1:0] lane_cycle_cnt [0:DIM-1];

	reg fifo_filled;

	wire all_fifos_empty;
	wire write_handshake;
	wire kn_mode;
	wire [SCHED_W-1:0] issue_period;

	assign all_fifos_empty = &fifo_empty;
	assign kn_mode = k_mode & n_mode;
	assign issue_period = n_mode ? PERIOD_N[SCHED_W-1:0] : DELAY[SCHED_W-1:0];

	assign data_in_ready = ~(|fifo_full);
	assign write_handshake = data_in_valid & data_in_ready;

	genvar gi;
	generate
		for (gi = 0; gi < DIM; gi = gi + 1) begin : GEN_FIFO
			simple_fifo #(
				.DATA_WIDTH(128),
				.DEPTH(FIFO_DEPTH)
			) u_fifo (
				.clk(clk),
				.rst_n(rst_n),
				.write_en(fifo_write_en[gi]),
				.write_data(fifo_write_data[gi]),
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

	function [SCHED_W-1:0] lane_start_delay;
		input integer lane;
		integer base_lane;
		begin
			if (k_mode && (lane >= 4)) begin
				base_lane = lane - 4;
			end else begin
				base_lane = lane;
			end
			lane_start_delay = (base_lane * DELAY) + ((k_mode && (lane >= 4)) ? 1 : 0);
		end
	endfunction

	integer i;
	always @(*) begin
		for (i = 0; i < DIM; i = i + 1) begin
			fifo_write_en[i] = write_handshake;
			fifo_write_data[i] = data_in[i*128 +: 128];
		end
	end

	always @(posedge clk) begin
		if (!rst_n) begin
			fifo_read_en <= {DIM{1'b0}};
			for (i = 0; i < DIM; i = i + 1) begin
				lane_cycle_cnt[i] <= lane_start_delay(i);
			end
			fifo_filled <= 1'b0;
		end else begin
			fifo_read_en <= {DIM{1'b0}};

			if (write_handshake) begin
				fifo_filled <= 1'b1;
			end

			if (!compute_active) begin
				for (i = 0; i < DIM; i = i + 1) begin
					lane_cycle_cnt[i] <= lane_start_delay(i);
				end
				fifo_filled <= 1'b0;
			end else if (!all_fifos_empty) begin
				for (i = 0; i < DIM; i = i + 1) begin
					if (lane_cycle_cnt[i] == 0) begin
						if (!fifo_empty[i]) begin
							fifo_read_en[i] <= 1'b1;
							lane_cycle_cnt[i] <= issue_period - 1'b1;
						end
					end else begin
						lane_cycle_cnt[i] <= lane_cycle_cnt[i] - 1'b1;
					end
				end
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
