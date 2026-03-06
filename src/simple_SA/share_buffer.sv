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

	wire [127:0] fifo_read_data [0:DIM-1];
	wire [DIM-1:0] fifo_full;
	wire [DIM-1:0] fifo_empty;
	wire [DIM-1:0] fifo_write_ready;
	wire [CNT_W-1:0] fifo_count [0:DIM-1];

	wire fifo_write_en;
	reg  [DIM-1:0] fifo_read_en;

	reg [2:0] lane_delay_cnt [0:DIM-1];
	reg [DIM-1:0] lane_started;
	reg [DELAY_W-1:0] issue_counter;

	reg fifo_filled; // Indicates if at least once FIFO has received data

	wire all_fifos_empty;

	assign all_fifos_empty = &fifo_empty;
	assign data_in_ready = data_in_valid & ~(|fifo_full);
	assign fifo_write_en = data_in_valid & data_in_ready;

	genvar gi;
	generate
		for (gi = 0; gi < DIM; gi = gi + 1) begin : GEN_FIFO
			simple_fifo #(
				.DATA_WIDTH(128),
				.DEPTH(FIFO_DEPTH)
			) u_fifo (
				.clk(clk),
				.rst_n(rst_n),
				.write_en(fifo_write_en),
				.write_data(data_in[gi*128 +: 128]),
				.read_en(fifo_read_en[gi]),
				.read_data(fifo_read_data[gi]),
                .clear(!compute_active), // Clear FIFO when not in compute phase
				.full(fifo_full[gi]),
				.empty(fifo_empty[gi]),
				.write_ready(fifo_write_ready[gi]),
				.count(fifo_count[gi])
			);
		end
	endgenerate

	integer i;
	always @(posedge clk) begin
		if (!rst_n) begin
			issue_counter <= {DELAY_W{1'b0}};
			lane_started <= {DIM{1'b0}};
			fifo_read_en <= {DIM{1'b0}};
			for (i = 0; i < DIM; i = i + 1) begin
				lane_delay_cnt[i] <= i[2:0]; // Initial delay based on lane index
			end
			fifo_filled <= 1'b0;
		end else begin
			fifo_read_en <= {DIM{1'b0}};

			// Reset scheduling state once compute is not active.
			if (!compute_active) begin
				issue_counter <= {DELAY_W{1'b0}};
				lane_started <= {DIM{1'b0}};
				for (i = 0; i < DIM; i = i + 1) begin
					lane_delay_cnt[i] <= i[2:0]; // Initial delay based on lane index
				end
				fifo_filled <= 1'b0;
			end else if(!all_fifos_empty) begin
				if (issue_counter == {DELAY_W{1'b0}}) begin
					for (i = 0; i < DIM; i = i + 1) begin
						if (!lane_started[i]) begin
							if (lane_delay_cnt[i] == 0) begin
								lane_started[i] <= 1'b1;
								if (!fifo_empty[i]) begin
									fifo_read_en[i] <= 1'b1;
								end
							end else begin
								lane_delay_cnt[i] <= lane_delay_cnt[i] - 1;
							end
						end else if (!fifo_empty[i]) begin
							fifo_read_en[i] <= 1'b1;
						end
					end
					fifo_filled <= 1'b1;
				end

				// Issue pop grants every DELAY cycles.
				if (issue_counter == DELAY - 1) begin
					issue_counter <= {DELAY_W{1'b0}};
				end else begin
					issue_counter <= issue_counter + {{(DELAY_W-1){1'b0}}, 1'b1};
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
