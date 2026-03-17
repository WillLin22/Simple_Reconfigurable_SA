// Local Buffer Module - Stores and Distributes Local Data to Lines
// 
// Description:
//   Receives 1024-bit local data from external source via valid-ready handshake
//   Stores data in buffer and distributes to 8 Line modules during Preload phase
//   - Each 1024-bit chunk corresponds to one Line (Line0-7 from bottom to top)
//   - During Preload: outputs 128-bit chunks to each Line with TTL countdown

module local_buffer#(
    parameter INPUT_DATA_WIDTH = 1024,
    parameter BUFFER_DEPTH = 8,
    parameter SINGLE_DATA_WIDTH = 32,
    parameter ARRAY_DATA_WIDTH = 128
) 
(
    input wire clk,
    input wire rst_n,
    
    // External data input interface (valid-ready handshake)
    input wire [INPUT_DATA_WIDTH-1:0] data_in,
    input wire data_in_valid,
    output wire data_in_ready,

    input wire k_mode,
    input wire n_mode,
    
    // Output to 8 Line modules
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_0,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_1,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_2,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_3,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_4,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_5,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_6,
    output wire [ARRAY_DATA_WIDTH-1:0] local_out_7,
    output reg local_out_valid_0,
    output reg local_out_valid_1,
    output reg local_out_valid_2,
    output reg local_out_valid_3,
    output reg local_out_valid_4,
    output reg local_out_valid_5,
    output reg local_out_valid_6,
    output reg local_out_valid_7,
    output reg [$clog2(8):0] local_TTL_0,
    output reg [$clog2(8):0] local_TTL_1,
    output reg [$clog2(8):0] local_TTL_2,
    output reg [$clog2(8):0] local_TTL_3,
    output reg [$clog2(8):0] local_TTL_4,
    output reg [$clog2(8):0] local_TTL_5,
    output reg [$clog2(8):0] local_TTL_6,
    output reg [$clog2(8):0] local_TTL_7,

    // Preload control interface
    input wire preload_active,       // External signal to start preload phase
    output wire preload_end

);

    localparam DIM = 8;

    // =========================================================================
    // FIFO Storage and Preload Staging
    // =========================================================================
    localparam integer PRELOAD_WORDS = (ARRAY_DATA_WIDTH * DIM * DIM + INPUT_DATA_WIDTH - 1) / INPUT_DATA_WIDTH;
    localparam integer BUFFER_SIZE = ARRAY_DATA_WIDTH * BUFFER_DEPTH * DIM;
    localparam integer MAX_INPUT_NUM = BUFFER_SIZE / INPUT_DATA_WIDTH;
    localparam integer MAX_OUTPUT_NUM = BUFFER_DEPTH;
    localparam integer ROWS = ARRAY_DATA_WIDTH/SINGLE_DATA_WIDTH*DIM;
    localparam integer COLS = SINGLE_DATA_WIDTH*BUFFER_DEPTH;

    wire [$clog2(DIM):0] required_preload_num;

    reg [$clog2(DIM):0] preload_count;
    reg data_rd_en;
    wire [ARRAY_DATA_WIDTH-1:0] local_out [0:DIM-1];

    local_fifo fifo(
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .data_in_valid(data_in_valid),
        .data_in_ready(data_in_ready),
        .active(preload_active),
        .k_mode(k_mode),
        .n_mode(n_mode),
        .full(input_full),
        .data_out({local_out[7], local_out[6],local_out[5], local_out[4],local_out[3], local_out[2],local_out[1], local_out[0]}),
        .data_rd_en(data_rd_en)


    );

    assign required_preload_num = DIM;


    integer i, j;

    always @(posedge clk) begin
        if (!rst_n) begin
            preload_count <= 0;
            data_rd_en <= 0;

            local_out_valid_0 <= 1'b0;
            local_out_valid_1 <= 1'b0;
            local_out_valid_2 <= 1'b0;
            local_out_valid_3 <= 1'b0;
            local_out_valid_4 <= 1'b0;
            local_out_valid_5 <= 1'b0;
            local_out_valid_6 <= 1'b0;
            local_out_valid_7 <= 1'b0;
            local_TTL_0 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_1 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_2 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_3 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_4 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_5 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_6 <= {($clog2(DIM)+1){1'b0}};
            local_TTL_7 <= {($clog2(DIM)+1){1'b0}};
        end else begin

            // =============================================================
            // Preload start: stage DIM words from FIFO into preload buffer
            // =============================================================
            if (!preload_active) begin
                preload_count <= 0;
            end

            // =============================================================
            // Preload output phase
            // =============================================================
            if (preload_active && input_full) begin
                data_rd_en <= 1'b1; // Read from FIFO to preload buffer

                local_out_valid_0 <= 1'b1;
                local_out_valid_1 <= 1'b1;
                local_out_valid_2 <= 1'b1;
                local_out_valid_3 <= 1'b1;
                local_out_valid_4 <= 1'b1;
                local_out_valid_5 <= 1'b1;
                local_out_valid_6 <= 1'b1;
                local_out_valid_7 <= 1'b1;

                local_TTL_0 <= (DIM - 1) - preload_count;
                local_TTL_1 <= (DIM - 1) - preload_count;
                local_TTL_2 <= (DIM - 1) - preload_count;
                local_TTL_3 <= (DIM - 1) - preload_count;
                local_TTL_4 <= (DIM - 1) - preload_count;
                local_TTL_5 <= (DIM - 1) - preload_count;
                local_TTL_6 <= (DIM - 1) - preload_count;
                local_TTL_7 <= (DIM - 1) - preload_count;

                if (preload_count == required_preload_num) begin
                    data_rd_en <= 1'b0; // Stop reading from FIFO
                    local_out_valid_0 <= 1'b0;
                    local_out_valid_1 <= 1'b0;
                    local_out_valid_2 <= 1'b0;
                    local_out_valid_3 <= 1'b0;
                    local_out_valid_4 <= 1'b0;
                    local_out_valid_5 <= 1'b0;
                    local_out_valid_6 <= 1'b0;
                    local_out_valid_7 <= 1'b0;
                end else begin
                    preload_count <= preload_count + 1'b1;
                end
            end else begin
                local_out_valid_0 <= 1'b0;
                local_out_valid_1 <= 1'b0;
                local_out_valid_2 <= 1'b0;
                local_out_valid_3 <= 1'b0;
                local_out_valid_4 <= 1'b0;
                local_out_valid_5 <= 1'b0;
                local_out_valid_6 <= 1'b0;
                local_out_valid_7 <= 1'b0;
            end
        end
    end

    assign local_out_0 = local_out[0];
    assign local_out_1 = local_out[1];
    assign local_out_2 = local_out[2];
    assign local_out_3 = local_out[3];
    assign local_out_4 = local_out[4];
    assign local_out_5 = local_out[5];
    assign local_out_6 = local_out[6];
    assign local_out_7 = local_out[7];

    assign preload_end = preload_count == required_preload_num;


    
endmodule
