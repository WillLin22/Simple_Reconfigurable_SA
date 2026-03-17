`ifndef TOP_AGENT_SV
`define TOP_AGENT_SV

class top_matmul_agent extends uvm_component;
    `uvm_component_utils(top_matmul_agent)

    top_matmul_sequencer sequencer;
    top_matmul_driver    driver;
    top_result_monitor   monitor;

    function new(string name = "top_matmul_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sequencer = top_matmul_sequencer::type_id::create("sequencer", this);
        driver    = top_matmul_driver::type_id::create("driver", this);
        monitor   = top_result_monitor::type_id::create("monitor", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass

`endif
