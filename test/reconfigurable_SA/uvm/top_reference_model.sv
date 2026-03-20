`ifndef TOP_REFERENCE_MODEL_SV
`define TOP_REFERENCE_MODEL_SV

`uvm_analysis_imp_decl(_rmreq)

class top_reference_model extends uvm_component;
    `uvm_component_utils(top_reference_model)

    uvm_analysis_imp_rmreq#(top_matmul_item, top_reference_model) req_imp;
    uvm_analysis_port#(top_result_beat) exp_ap;

    function new(string name = "top_reference_model", uvm_component parent = null);
        super.new(name, parent);
        req_imp = new("req_imp", this);
        exp_ap = new("exp_ap", this);
    endfunction

    function void write_rmreq(top_matmul_item tr);
        top_result_beat beat;
        int unsigned out_rows;

        out_rows = (tr.n <= 4) ? (tr.m/2) : tr.m;
        for (int i = 0; i < out_rows; i++) begin
            beat = top_result_beat::type_id::create($sformatf("exp_beat_%0d", i));
            beat.case_id = tr.case_id;
            beat.m = out_rows;
            beat.k = tr.k;
            beat.n = tr.n;
            beat.row_idx = i;
            for (int j = 0; j < 8; j++) begin
                beat.vals[j] = tr.c_exp[i][j];
            end
            exp_ap.write(beat);
        end
    endfunction
endclass

`endif
