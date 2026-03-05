`ifndef TOP_SEQUENCER_SV
`define TOP_SEQUENCER_SV

class top_matmul_sequencer extends uvm_sequencer#(top_matmul_item);
    `uvm_component_utils(top_matmul_sequencer)

    function new(string name = "top_matmul_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass

`endif
