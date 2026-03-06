`ifndef TOP_SCOREBOARD_SV
`define TOP_SCOREBOARD_SV

`uvm_analysis_imp_decl(_req)
`uvm_analysis_imp_decl(_exp)
`uvm_analysis_imp_decl(_act)

class top_matmul_scoreboard extends uvm_component;
    `uvm_component_utils(top_matmul_scoreboard)

    uvm_analysis_imp_req#(top_matmul_item, top_matmul_scoreboard) req_imp;
    uvm_analysis_imp_exp#(top_result_beat, top_matmul_scoreboard) exp_imp;
    uvm_analysis_imp_act#(top_result_beat, top_matmul_scoreboard) act_imp;

    top_matmul_item req_cache;
    top_result_beat exp_q[$];
    top_result_beat act_q[$];

    function new(string name = "top_matmul_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        req_imp = new("req_imp", this);
        exp_imp = new("exp_imp", this);
        act_imp = new("act_imp", this);
    endfunction

    function void write_req(top_matmul_item tr);
        req_cache = top_matmul_item::type_id::create("req_cache");
        req_cache.copy(tr);
    endfunction

    function void write_exp(top_result_beat t);
        top_result_beat c;
        c = top_result_beat::type_id::create("exp_clone");
        c.copy(t);
        exp_q.push_back(c);
    endfunction

    function void write_act(top_result_beat t);
        top_result_beat c;
        c = top_result_beat::type_id::create("act_clone");
        c.copy(t);
        act_q.push_back(c);
    endfunction

    function string format_matrix_a();
        string s;
        s = "A(256x32) =\n";
        if (req_cache == null) return "A unavailable\n";
        for (int i = 0; i < 256; i++) begin
            s = {s, $sformatf("row %0d: ", i)};
            for (int k = 0; k < 32; k++) begin
                s = {s, $sformatf("%0d ", req_cache.a_mat[i][k])};
            end
            s = {s, "\n"};
        end
        return s;
    endfunction

    function string format_matrix_b();
        string s;
        s = "B(32x8) =\n";
        if (req_cache == null) return "B unavailable\n";
        for (int k = 0; k < 32; k++) begin
            s = {s, $sformatf("row %0d: ", k)};
            for (int j = 0; j < 8; j++) begin
                s = {s, $sformatf("%0d ", req_cache.b_mat[k][j])};
            end
            s = {s, "\n"};
        end
        return s;
    endfunction

    function string format_matrix_c_exp();
        string s;
        s = "C_expected(256x8) =\n";
        if (req_cache == null) return "C_expected unavailable\n";
        for (int i = 0; i < 256; i++) begin
            s = {s, $sformatf("row %0d: ", i)};
            for (int j = 0; j < 8; j++) begin
                s = {s, $sformatf("%0d ", req_cache.c_exp[i][j])};
            end
            s = {s, "\n"};
        end
        return s;
    endfunction

    function string format_matrix_c_act();
        string s;
        s = "C_actual(256x8) =\n";
        for (int i = 0; i < 256; i++) begin
            s = {s, $sformatf("row %0d: ", i)};
            if (i < act_q.size()) begin
                for (int j = 0; j < 8; j++) begin
                    s = {s, $sformatf("%0d ", act_q[i].vals[j])};
                end
            end else begin
                for (int j = 0; j < 8; j++) begin
                    s = {s, "X "};
                end
            end
            s = {s, "\n"};
        end
        return s;
    endfunction

    virtual function void check_phase(uvm_phase phase);
        int mismatch_cnt;
        int n;

        mismatch_cnt = 0;
        n = (exp_q.size() < act_q.size()) ? exp_q.size() : act_q.size();

        for (int i = 0; i < n; i++) begin
            for (int j = 0; j < 8; j++) begin
                if (exp_q[i].vals[j] !== act_q[i].vals[j]) begin
                    mismatch_cnt++;
                end
            end
        end

        if (exp_q.size() != act_q.size()) begin
            `uvm_info("SIZE", $sformatf("Result beat count mismatch exp=%0d act=%0d", exp_q.size(), act_q.size()), UVM_LOW)
            mismatch_cnt++;
        end

        if (mismatch_cnt != 0) begin
            `uvm_info("MATMUL_MISMATCH",
                {"Matrix check failed.\n", format_matrix_a(), format_matrix_b(),
                 format_matrix_c_exp(), format_matrix_c_act()}, UVM_LOW)
        end else begin
            `uvm_info("MATMUL_PASS", $sformatf("Matrix check passed with %0d beats", n), UVM_LOW)
        end
    endfunction
endclass

`endif
