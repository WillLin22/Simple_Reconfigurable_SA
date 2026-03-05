// Simple FIFO with optional burst read support
//
// Description:
//   Synchronous FIFO that supports one write and one burst read in the same cycle.
//   Burst read pops BURST_READ_COUNT entries and provides them as a packed vector.

module simple_fifo #(
    parameter DATA_WIDTH = 1024,
    parameter DEPTH = 8
) (
    input wire clk,
    input wire rst_n,

    input wire write_en,
    input wire [DATA_WIDTH-1:0] write_data,

    input wire read_en,
    output wire [DATA_WIDTH-1:0] read_data,

    input wire clear, // Optional signal to clear the FIFO (resets pointers and count)

    output wire full,
    output wire empty,
    output wire write_ready,
    output reg [$clog2(DEPTH):0] count
);

    localparam integer PTR_W = $clog2(DEPTH);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    reg [PTR_W-1:0] wr_ptr;
    reg [PTR_W-1:0] rd_ptr;

    wire read_allow;
    wire write_allow;

    integer i;

    assign full = (count >= DEPTH);
    assign empty = (count == 0);
    assign read_allow = read_en && (count > 0);
    assign write_allow = write_en && ((count < DEPTH) || read_allow);
    assign write_ready = write_allow;

    always @(posedge clk) begin
        if (!rst_n || clear) begin
            wr_ptr <= {PTR_W{1'b0}};
            rd_ptr <= {PTR_W{1'b0}};
            count <= {($clog2(DEPTH)+1){1'b0}};
            for (i = 0; i < DEPTH; i = i + 1) begin
                mem[i] <= {DATA_WIDTH{1'b0}};
            end
        end else begin
            // Write
            if (write_allow) begin
                mem[wr_ptr] <= write_data;
                if (wr_ptr == DEPTH - 1) begin
                    wr_ptr <= {PTR_W{1'b0}};
                end else begin
                    wr_ptr <= wr_ptr + 1'b1;
                end
            end

            // Read
            if (read_allow) begin
                if (rd_ptr == DEPTH - 1) begin
                    rd_ptr <= {PTR_W{1'b0}};
                end else begin
                    rd_ptr <= rd_ptr + 1;
                end
            end

            // Update count
            case ({write_allow, read_allow})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1;
                2'b11: count <= count + 1'b1 - 1;
                default: count <= count;
            endcase
        end
    end
    assign read_data = write_allow && empty ? write_data : mem[rd_ptr];
endmodule
