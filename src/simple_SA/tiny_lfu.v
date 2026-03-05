// Tiny_LFU Module - Processing Element for Systolic Array
// Verilog implementation compatible with IVerilog
// 
// Description:
//   A basic processing element that performs integer multiply-accumulate.
//   In Preload phase: stores local data in registers
//   In Compute phase: performs multiplication with share data and accumulates results
// 一个可以支持流水延迟为4的简单PE单元
module Tiny_LFU#(
    parameter INPUT_DATA_WIDTH = 128,
    parameter RESULT_WIDTH = 32,
    parameter LAT = 4, // Compute latency in cycles
    parameter DIM = 8
) 
(
    input wire clk,
    input wire rst_n,
    
    // Input side
    input wire [INPUT_DATA_WIDTH-1:0] data_in,
    input wire local_in_valid,
    // TODO: 是否需要将减法换成右移，3位改成8位以减小PE面积
    input wire [$clog2(DIM) - 1:0] local_TTL, // Time-to-live for local data
    input wire share_in_valid,
    input wire [RESULT_WIDTH-1:0] result_in,
    input wire result_in_valid,
    
    // Output side
    output reg [INPUT_DATA_WIDTH - 1:0] data_out,
    output reg local_out_valid,
    output reg [$clog2(DIM) - 1:0] local_TTL_out,
    output reg share_out_valid,
    output reg [RESULT_WIDTH-1:0] result_out,
    output reg result_out_valid
);

    // Local data storage (for preload)
    reg [INPUT_DATA_WIDTH-1:0] local_reg;
    reg local_reg_valid;
    
    // Pipeline stages for 3-cycle compute latency
    reg [RESULT_WIDTH-1:0] mult_result[LAT - 2:0];// 1 stage for addition and LAT - 1 stage for multiplication
    reg [RESULT_WIDTH-1:0] result_pipe[LAT - 2:0];
    reg mult_valid[LAT - 2:0];
    reg result_valid_pipe[LAT - 2:0];
    
    integer i, j;
    
    // =========================================================================
    // Preload: Store local data when valid and not currently computing
    // =========================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            local_reg <= 128'b0;
            local_reg_valid <= 1'b0;
        end else begin
            // TODO:任何情况下均不阻止local的获取。未添加是否位于compute阶段的判断，由上层来保证local的值正确
            if (local_in_valid) begin
                local_reg <= data_in;
                local_reg_valid <= 1'b1;
            end 
        end
    end
    
    // =========================================================================
    // Data Passthrough: Pass local and share data to neighbors (1 cycle delay)
    // =========================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            data_out <= 0;
            local_out_valid <= 1'b0;
            share_out_valid <= 1'b0;
            local_TTL_out <= 0;
        end else begin
            data_out <= data_in;
            local_TTL_out <= local_TTL - 1; // Decrement TTL for local data
            local_out_valid <= local_in_valid && (local_TTL > 0); // Only valid if TTL > 0
            share_out_valid <= share_in_valid;
        end
    end
    
    // =========================================================================
    // Stage 0: Compute multiply accumulate (entry)
    // This is a 4x32-bit dot product: sum of (local[i] * share[i]) for i=0..3
    // =========================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            mult_result[0] <= 0;
            mult_valid[0] <= 1'b0;
            result_pipe[0] <= 0;
            result_valid_pipe[0] <= 1'b0;
        end else begin
            if (share_in_valid && local_reg_valid) begin
                // 无数据或者下一周期结果即将完成，允许开始新计算
                // Compute 4-way dot product
                // local_in[31:0]*data_in[31:0] + local_in[63:32]*data_in[63:32] +
                // local_in[95:64]*data_in[95:64] + local_in[127:96]*data_in[127:96]
                mult_result[0] <= (local_reg[31:0] * data_in[31:0]) +
                                  (local_reg[63:32] * data_in[63:32]) +
                                  (local_reg[95:64] * data_in[95:64]) +
                                  (local_reg[127:96] * data_in[127:96]);
                mult_valid[0] <= 1'b1;
                result_pipe[0] <= result_in;
                result_valid_pipe[0] <= result_in_valid;
            end else begin
                mult_valid[0] <= 1'b0;
                result_valid_pipe[0] <= 1'b0;
            end
        end
    end
    
    // =========================================================================
    // Stages 1-2: Pipeline stages for multiplication latency
    // =========================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            for(i = 1; i < LAT - 1; i = i + 1) begin
                mult_result[i] <= 0;
                mult_valid[i] <= 1'b0;
                result_pipe[i] <= 0;
                result_valid_pipe[i] <= 1'b0;
            end
        end else begin
            for(i = 1; i < LAT - 1; i = i + 1) begin
                mult_result[i] <= mult_result[i - 1];
                mult_valid[i] <= mult_valid[i - 1];
                result_pipe[i] <= result_pipe[i - 1];
                result_valid_pipe[i] <= result_valid_pipe[i - 1];
            end
        end
    end
    
    // =========================================================================
    // Final stage: Addition (accumulate result)
    // =========================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            result_out <= 0;
            result_out_valid <= 1'b0;
        end else begin
            if (mult_valid[LAT - 2]) begin
                // If result_valid_pipe[2] is 1, accumulate; otherwise use just mult result
                if (result_valid_pipe[LAT - 2]) begin
                    result_out <= mult_result[LAT - 2] + result_pipe[LAT - 2];
                end else begin
                    result_out <= mult_result[LAT - 2];
                end
                result_out_valid <= 1'b1;
            end else begin
                result_out_valid <= 1'b0;
            end
        end
    end

endmodule
