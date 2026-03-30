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

    top_matmul_item req_by_case[int unsigned];
    top_result_beat exp_q[$];
    top_result_beat act_q[$];
    int unsigned compared_beats;
    int unsigned passed_cases;
    int unsigned pending_cases;
    int error;
    int error_UNEXPECTED_ACT;
    int error_NO_REQ_CACHE;
    int error_MATMUL_ROW_MISMATCH;

    function new(string name = "top_matmul_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        req_imp = new("req_imp", this);
        exp_imp = new("exp_imp", this);
        act_imp = new("act_imp", this);
        compared_beats = 0;
        passed_cases = 0;
        pending_cases = 0;
        error = 0;
        error_UNEXPECTED_ACT = 0;
        error_NO_REQ_CACHE = 0;
        error_MATMUL_ROW_MISMATCH = 0;
    endfunction

    function void write_req(top_matmul_item tr);
        top_matmul_item cache;
        cache = top_matmul_item::type_id::create($sformatf("req_case_%0d", tr.case_id));
        cache.copy(tr);
        req_by_case[tr.case_id] = cache;
        pending_cases++;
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
        compare_next();
    endfunction

    function string format_a_row(input top_matmul_item req, input int unsigned row_idx);
        string s;
        s = "";
        for (int kk = 0; kk < req.k; kk++) begin
            s = {s, $sformatf("%0d ", req.a_mat[row_idx][kk])};
        end
        return s;
    endfunction

    function string format_b_col(input top_matmul_item req, input int unsigned col_idx);
        string s;
        s = "";
        for (int kk = 0; kk < req.k; kk++) begin
            s = {s, $sformatf("%0d ", req.b_mat[kk][col_idx])};
        end
        return s;
    endfunction

    function string format_row_vals(input top_result_beat beat, input int unsigned n);
        string s;
        s = "";
        for (int j = 0; j < n; j++) begin
            s = {s, $sformatf("%0d ", beat.vals[j])};
        end
        return s;
    endfunction

    function void compare_next();
        top_result_beat exp_b;
        top_result_beat act_b;
        top_matmul_item req;

        if (act_q.size() == 0) return;
        if (exp_q.size() == 0) begin
            `uvm_fatal("UNEXPECTED_ACT", "Observed actual result beat before expected beat is available")
            error_UNEXPECTED_ACT++;
            error++;
            return;
        end

        exp_b = exp_q.pop_front();
        act_b = act_q.pop_front();
        compared_beats++;

        if (!req_by_case.exists(exp_b.case_id)) begin
            `uvm_fatal("NO_REQ_CACHE", $sformatf("Missing cached request for case_id=%0d", exp_b.case_id))
            error_NO_REQ_CACHE++;
            error++;
            return;
        end
        req = req_by_case[exp_b.case_id];

        // `uvm_info("MATMUL_ROW_COMP", $sformatf({
            // "\n",
            // "Expected row: %s\n",
            // "Actual row  : %s"
        // }, 
        // format_row_vals(exp_b, 8),
        // format_row_vals(act_b, 8)), UVM_LOW);
        for (int j = 0; j < 8; j++) begin
            if (exp_b.vals[j] !== act_b.vals[j]) begin
                `uvm_fatal("MATMUL_ROW_MISMATCH",
                    $sformatf({
                        "Mismatch at case=%0d row=%0d col=%0d\n",
                        "Expected row: %s\n",
                        "Actual row  : %s\n",
                        "A row[%0d] (len K=%0d): %s\n",
                        "B column[%0d] uses B rows [0..%0d], values: %s\n",
                        "This element is A row[%0d] dot B column[%0d]"
                    },
                    exp_b.case_id, exp_b.row_idx, j,
                    format_row_vals(exp_b, 8),
                    format_row_vals(act_b, 8),
                    exp_b.row_idx, exp_b.k, format_a_row(req, exp_b.row_idx),
                    j, (exp_b.k == 0) ? 0 : (exp_b.k - 1), format_b_col(req, j),
                    exp_b.row_idx, j))
                error_MATMUL_ROW_MISMATCH++;
                error++;
                return;
            end
        end

        if ((exp_b.row_idx + 1) == exp_b.m) begin
            passed_cases++;
            if (pending_cases > 0) pending_cases--;
            `uvm_info("CASE_PASS", $sformatf("case=%0d passed (M=%0d K=%0d N=%0d)", exp_b.case_id, exp_b.n > 4 ? exp_b.m : exp_b.m*2, exp_b.k, exp_b.n), UVM_LOW)
        end
    endfunction

    virtual function void check_phase(uvm_phase phase);
        if ((exp_q.size() != 0) || (act_q.size() != 0) || (pending_cases != 0)) begin
            `uvm_fatal("CHECK_PENDING",
                $sformatf("Simulation ended with pending data: exp_q=%0d act_q=%0d pending_cases=%0d",
                          exp_q.size(), act_q.size(), pending_cases))
        end else begin
            `uvm_info("MATMUL_PASS",
                $sformatf("Streaming compare passed: compared_beats=%0d passed_cases=%0d", compared_beats, passed_cases),
                UVM_LOW)
        end
    endfunction
endclass

`endif
