`ifndef TOP_MONITOR_SV
`define TOP_MONITOR_SV

class top_result_monitor extends uvm_component;
    `uvm_component_utils(top_result_monitor)

    virtual top_if vif;
    uvm_analysis_port#(top_result_beat) ap;

    int unsigned row_count;

    function new(string name = "top_result_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
        row_count = 0;
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual top_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "monitor cannot get virtual interface")
        end
    endfunction

    virtual task run_phase(uvm_phase phase);
        top_result_beat beat;
        forever begin
            @(posedge vif.clk);
            if (vif.result_out_valid) begin
                beat = top_result_beat::type_id::create("beat");
                beat.row_idx = row_count;
                for (int j = 0; j < 8; j++) begin
                    beat.vals[j] = vif.result_out[j*32 +: 32];
                end
                ap.write(beat);
                row_count++;
            end
        end
    endtask
endclass

`endif
