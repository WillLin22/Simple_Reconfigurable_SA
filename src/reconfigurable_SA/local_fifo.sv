module local_fifo(
    input  wire                 clk,
    input  wire                 rst_n,

    input  wire [1023:0]        data_in,
    input  wire                 data_in_valid,
    output wire                 data_in_ready,

    input  wire                 active,
    input  wire                 k_mode,
    input  wire                 n_mode,

    output wire                 full,
    
    output wire [1023:0]        data_out,
    input  wire                 data_rd_en 
);

reg [31:0][255:0] buffer;
reg [3:0] wr_head;
reg [3:0] rd_head;
reg [3:0] size;
reg [3:0] rd_count;

wire [3:0] row_step;
wire [3:0] max_input_count;
wire row_copy;
wire col_copy;
wire [3:0][255:0] data_in_split;
wire [7:0][1:0][127:0] data_in_split_copy;

wire [7:0][3:0][31:0] data_out_split;

assign row_step = {n_mode, !n_mode, 2'b0};
assign max_input_count = {!k_mode && !n_mode, 
                            k_mode && !n_mode || !k_mode && n_mode, 
                            k_mode && n_mode, 1'b0};
assign row_copy = n_mode;
assign col_copy = k_mode;
assign data_in_split[0] = data_in[255:0];
assign data_in_split[1] = data_in[511:256];
assign data_in_split[2] = data_in[767:512];
assign data_in_split[3] = data_in[1023:768];

assign data_in_split_copy[1:0] = {{2{data_in_split[0][255:128]}}, {2{data_in_split[0][127:0]}}};
assign data_in_split_copy[3:2] = {{2{data_in_split[1][255:128]}}, {2{data_in_split[1][127:0]}}};
assign data_in_split_copy[5:4] = {{2{data_in_split[2][255:128]}}, {2{data_in_split[2][127:0]}}};
assign data_in_split_copy[7:6] = {{2{data_in_split[3][255:128]}}, {2{data_in_split[3][127:0]}}};

genvar i, j;
generate for (i = 0; i < 8; i = i + 1) begin
    for(j = 0; j < 4; j = j + 1) begin
        assign data_out_split[i][j] = buffer[i*4 + j][rd_head*32 +: 32];
    end
end
endgenerate
always @(posedge clk) begin
    if(!rst_n || !active)begin
        rd_count <= '0;
        wr_head <= '0;
        rd_head <= '0;
        size <= '0;
    end else begin
        if(data_in_valid && data_in_ready)begin
            for(int i = 0; i < row_step; i++)begin
                buffer[wr_head + i] <= row_copy ? data_in_split_copy[i] : data_in_split[i];
            end
            if(col_copy)begin
                for(int i = 0; i < row_step; i++)begin
                    buffer[wr_head + i + 16] <= row_copy ? data_in_split_copy[i] : data_in_split[i];
                end
            end
            wr_head <= wr_head + row_step;
            size <= size + 1;
        end
        if(data_rd_en)begin
            rd_head <= rd_head + 1;
            if(rd_count == 7)begin
                rd_count <= 0;
                size <= 0;
            end else begin
                rd_count <= rd_count + 1;
            end
        end
    end
end

assign full = (size == max_input_count);
assign data_in_ready = active && data_in_valid && !full;

assign data_out = data_out_split;



endmodule