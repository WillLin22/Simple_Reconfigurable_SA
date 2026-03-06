`ifndef TOP_TEST_SV
`define TOP_TEST_SV

class top_matmul_test extends uvm_test;
    `uvm_component_utils(top_matmul_test)

    top_matmul_env env;
    virtual top_if vif;

    function new(string name = "top_matmul_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = top_matmul_env::type_id::create("env", this);
        if (!uvm_config_db#(virtual top_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "test cannot get virtual interface")
        end
    endfunction

    virtual task run_phase(uvm_phase phase);
        top_matmul_sequence seq;
        int unsigned wait_cycles;
        bit done;

        phase.raise_objection(this);

        // Reset sequence
        vif.rst_n <= 1'b0;
        vif.local_in <= '0;
        vif.share_in <= '0;
        vif.local_valid <= 1'b0;
        vif.share_valid <= 1'b0;
        vif.result_in <= '0;
        vif.result_in_valid <= 1'b0;
        vif.config_valid <= 1'b0;
        vif.m_in <= '0;
        vif.k_in <= '0;
        vif.n_in <= '0;

        repeat (10) @(posedge vif.clk);
        vif.rst_n <= 1'b1;
        repeat (5) @(posedge vif.clk);

        seq = top_matmul_sequence::type_id::create("seq");
        seq.start(env.agent.sequencer);

        // Wait until all expected result beats are observed, with timeout guard.
        wait_cycles = 0;
        done = 0;
        while (!done && wait_cycles < 500000) begin
            @(posedge vif.clk);
            wait_cycles++;
            if (env.scoreboard.act_q.size() >= 256) begin
                done = 1;
            end
        end

        if (!done) begin
            `uvm_info("TIMEOUT", $sformatf("Result collection timeout, act beats=%0d", env.scoreboard.act_q.size()), UVM_LOW)
        end

        phase.drop_objection(this);
    endtask
endclass

`endif
