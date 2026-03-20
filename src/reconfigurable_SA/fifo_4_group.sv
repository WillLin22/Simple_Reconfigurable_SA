module fifo_4_group(
    input  wire             clk,
    input  wire             rst_n,

    input  wire [511:0]     data_in,
    input  wire             wr_en,

    input  wire             compute_active,
    input  wire             activate,
    input  wire [2:0]       latency,// 4 or 2
    output wire             fifo_pulse_out,

    output wire [511:0]     data_out,
    output wire [3:0]       data_out_valid,
    output wire             all_fifo_empty,
    output wire             all_fifo_full
);

    wire fifo_write_en = wr_en;
    wire [511:0] fifo_data_out = data_in;
    reg  [3:0] fifo_read_en;
    wire [3:0][127:0] fifo_read_data;
    wire [3:0] fifo_full;
    wire [3:0] fifo_empty;
    wire [3:0] fifo_write_ready;

    genvar gi;
    generate
        for (gi = 0; gi < 4; gi = gi + 1) begin : GEN_FIFO
            simple_fifo #(
                .DATA_WIDTH(128),
                .DEPTH(256)
            ) u_fifo (
                .clk(clk),
                .rst_n(rst_n),
                .write_en(fifo_write_en),
                .write_data(fifo_data_out[gi*128 +: 128]),
                .read_en(fifo_read_en[gi]),
                .read_data(fifo_read_data[gi]),
                .clear(!compute_active), // Clear FIFO when not in compute phase
                .full(fifo_full[gi]),
                .empty(fifo_empty[gi]),
                .write_ready(fifo_write_ready[gi]),
                .count()
            );
        end
    endgenerate

    reg [2:0] issue_counter;
    reg [2:0] lane_counter;
    reg [3:0] lane_started;
    reg [2:0] lane_delay_cnt[3:0];
    reg [2:0] fifo_pulse_cnt;


    integer i;
	always @(posedge clk) begin
		if (!rst_n || !compute_active) begin
			issue_counter <= 3'b0;
            lane_counter <= 3'b0;
			lane_started <= 4'b0;
			fifo_read_en <= 4'b0;
			for (i = 0; i < 4; i = i + 1) begin
				lane_delay_cnt[i] <= i[2:0]; // Initial delay based on lane index
			end
            fifo_pulse_cnt <= 5;
		end else begin
			fifo_read_en <= 4'b0;
			if(activate) begin
				if (issue_counter == 3'b0) begin
					for (i = 0; i < 4; i = i + 1) begin
						if (!lane_started[i] && lane_counter == '0) begin
							if (lane_delay_cnt[i] == 0) begin
								lane_started[i] <= 1'b1;
								if (!fifo_empty[i]) begin
									fifo_read_en[i] <= 1'b1;
								end
							end else begin
								lane_delay_cnt[i] <= lane_delay_cnt[i] - 1;
							end
						end else if (lane_started[i] && !fifo_empty[i]) begin
							fifo_read_en[i] <= 1'b1;
						end
					end
                    if(fifo_pulse_cnt != 0 && lane_counter == 0)begin
                        fifo_pulse_cnt <= fifo_pulse_cnt - 1;
                    end
				end

				// Issue pop grants every DELAY cycles.
				if (issue_counter == latency - 1) begin
					issue_counter <= 3'b0;
				end else begin
					issue_counter <= issue_counter + 1;
				end
				if (lane_counter == 4 - 1) begin
					lane_counter <= 3'b0;
				end else begin
					lane_counter <= lane_counter + 1;
				end

			end
		end
	end

    // genvar gi;
    // generate
    //     for(gi = 0; gi < 4; gi = gi + 1)begin : GEN_FOR
    //         assign lane_started[gi] = lane_delay_cnt[gi] == '0;
    //     end
    // endgenerate
    assign data_out_valid = fifo_read_en;
    generate
        for (gi = 0; gi < 4; gi = gi + 1) begin : GEN_DATA_OUT
            assign data_out[gi*128 +: 128] = fifo_read_data[gi];
        end
    endgenerate
    assign all_fifo_full =  &fifo_full;
    assign all_fifo_empty = &fifo_empty;
    assign fifo_pulse_out = fifo_pulse_cnt == 1 && lane_counter == 0 || fifo_pulse_cnt == '0;

endmodule