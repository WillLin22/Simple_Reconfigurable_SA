module share_fifo(
    input  wire             clk,
    input  wire             rst_n,

    input  wire [1023:0]    data_in,
    input  wire             data_in_valid,
    output wire             data_in_ready,

    input  wire             k_mode,
    input  wire             n_mode,
    input  wire             active,

    output wire [1023:0]    data_out,
    output wire             data_out_valid,
    input  wire             data_out_ready
);

reg [3:0][1:0][511:0] buffer;
reg [1:0] wr;
reg [1:0] rd;
reg rd_counter;
reg [2:0] size;
wire full;

wire [1:0] rd_step;
wire wr_update;
wire rd_update;

wire double_mode = k_mode && n_mode;

wire [1023:0] data_out_normal = buffer[rd];
wire [1023:0] data_out_knmode = {buffer[rd+1][rd_update], buffer[rd][rd_update]};

always @(posedge clk) begin
    if(!rst_n || !active)begin
        wr <= '0;
        rd <= '0;
        size <= '0;
        rd_counter <= '0; 
    end else begin
        if(rd_update || wr_update) begin
            size <= size - (rd_update?rd_step:0) + wr_update;
        end
        if(wr_update) begin
            buffer[wr] <= data_in;
            wr <= wr + 1;
        end
        if(data_out_valid && data_out_ready)begin
            rd_counter <= ~rd_counter;
            if(rd_update)begin
                rd <= rd + rd_step;
            end
        end
    end
end


assign full = size[2];
assign rd_step = {double_mode, !double_mode};
assign wr_update = data_in_ready && data_in_valid;
assign rd_update = double_mode ? rd_counter && data_out_valid && data_out_ready : (data_out_valid && data_out_ready);

assign data_in_ready = active && data_in_valid && !full;
assign data_out = double_mode ? data_out_knmode : data_out_normal;
assign data_out_valid = (size >= rd_step) && active;

endmodule



module share_test();
reg [1023:0] data_in;
reg data_in_valid;
wire data_in_ready;
wire k_mode = 1, n_mode = 1, active = 1;
wire [1023:0] data_out;
wire data_out_valid;
reg clk, rst_n;
reg data_out_ready;

initial begin
    clk = 0;
    forever begin
        #5 clk = ~clk;
    end
end

initial begin
    rst_n = 0;
    #20 rst_n = 1;
end

initial begin
    $fsdbDumpfile("share_fifo.fsdb");
    $fsdbDumpvars(0);
    #1000 $finish;
end

reg [3:0] i;
always @(posedge clk) begin
    if(!rst_n)begin
        data_in <= '0;
        data_in_valid <= '0;
        i <= 2;
        data_out_ready <= '0;
    end else begin
        data_in_valid <= 1'b1;
        if(data_in_valid && data_in_ready)begin
            for(int j = 0; j < 128; j++)begin
                data_in[j*4+:4] <= i-1;
                data_in[(j+128)*4+:4] <= i;
            end
            i <= i + 2;
        end
        if(i % 8 == 0) begin
            data_out_ready <= ~data_out_ready;
        end
    end
end

share_fifo fifo_inst(
    .clk(clk),
    .rst_n(rst_n),
    .data_in(data_in),
    .data_in_valid(data_in_valid),
    .data_in_ready(data_in_ready),
    .k_mode(k_mode),
    .n_mode(n_mode),
    .active(active),
    .data_out(data_out),
    .data_out_valid(data_out_valid),
    .data_out_ready(data_out_ready)
);

endmodule