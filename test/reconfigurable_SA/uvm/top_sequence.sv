`ifndef TOP_SEQUENCE_SV
`define TOP_SEQUENCE_SV

class top_matmul_sequence extends uvm_sequence#(top_matmul_item);
    `uvm_object_utils(top_matmul_sequence)

    int unsigned case_id;
    int unsigned cfg_m;
    int unsigned cfg_k;
    int unsigned cfg_n;
    bit result_random_on;

    function new(string name = "top_matmul_sequence");
        super.new(name);
        case_id = 0;
        cfg_m = 256;
        cfg_k = 32;
        cfg_n = 8;
        result_random_on = 0;
    endfunction

    virtual task body();
        int r1 = 1;
        int r2 = 1;
        int r3 = 1;
        top_matmul_item req;
        req = top_matmul_item::type_id::create("req");

        req.case_id = case_id;
        req.m = cfg_m;
        req.k = cfg_k;
        req.n = cfg_n;
        req.result_random_on = result_random_on;

        for (int i = 0; i < 256; i++) begin
            for (int k = 0; k < 32; k++) begin
                if ((i < cfg_m) && (k < cfg_k)) begin
                    req.a_mat[i][k] = $urandom_range(0, 16'h00ff);
                    // req.a_mat[i][k] = r1;
                    r1 = r1 + 1;
                end else begin
                    req.a_mat[i][k] = 0;
                end
            end
        end
        for (int k = 0; k < 32; k++) begin
            for (int j = 0; j < 8; j++) begin
                if ((k < cfg_k) && (j < cfg_n)) begin
                    req.b_mat[k][j] = $urandom_range(0, 16'h00ff);
                    // req.b_mat[k][j] = r2;
                    r2 = r2 + 1;
                end else begin
                    req.b_mat[k][j] = 0;
                end
            end
        end

        for (int i = 0; i < 256; i++) begin
            for (int j = 0; j < 8; j++) begin
                if ((i < cfg_m) && result_random_on) begin
                    req.result_in_mat[i][j] = $urandom();
                    // req.result_in_mat[i][j] = r3;
                    r3 = r3 + 1;
                end else begin
                    req.result_in_mat[i][j] = 0;
                end
            end
        end

        req.build_expected(cfg_m, cfg_k, cfg_n);

        start_item(req);
        finish_item(req);
    endtask
endclass

`endif
