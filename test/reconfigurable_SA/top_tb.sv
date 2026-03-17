`timescale 1ns/1ps

module top_tb;
    import uvm_pkg::*;
    import top_uvm_pkg::*;

    top_if vif();

    TOP dut (
        .clk(vif.clk),
        .rst_n(vif.rst_n),
        .local_in(vif.local_in),
        .share_in(vif.share_in),
        .local_valid(vif.local_valid),
        .share_valid(vif.share_valid),
        .local_ready(vif.local_ready),
        .share_ready(vif.share_ready),
        .result_in(vif.result_in),
        .result_in_valid(vif.result_in_valid),
        .result_in_ready(vif.result_in_ready),
        .config_valid(vif.config_valid),
        .m_in(vif.m_in),
        .k_in(vif.k_in),
        .n_in(vif.n_in),
        .config_ready(vif.config_ready),
        .result_out(vif.result_out),
        .result_out_valid(vif.result_out_valid)
    );

    initial begin
        vif.clk = 1'b0;
        forever #5 vif.clk = ~vif.clk;
    end

    initial begin
        // FSDB waveform output (disable with +NO_FSDB)
        if (!$test$plusargs("NO_FSDB")) begin
            $fsdbDumpfile("top_matmul.fsdb");
            $fsdbDumpvars(0, top_tb, "+all");
            $fsdbDumpon;
        end
    end

    initial begin
        uvm_config_db#(virtual top_if)::set(null, "*", "vif", vif);
        run_test();
    end
endmodule
