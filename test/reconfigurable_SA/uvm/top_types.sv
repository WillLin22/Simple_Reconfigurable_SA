`ifndef TOP_TYPES_SV
`define TOP_TYPES_SV

class top_matmul_item extends uvm_sequence_item;
    `uvm_object_utils(top_matmul_item)

    int unsigned case_id;
    int unsigned m;
    int unsigned k;
    int unsigned n;
    bit result_random_on;

    int unsigned a_mat[1024][32];
    int unsigned b_mat[32][8];
    int unsigned result_in_mat[1024][8];
    int unsigned c_exp[1024][8];

    function new(string name = "top_matmul_item");
        super.new(name);
    endfunction

    function void build_expected(int m, int k, int n);
        int unsigned acc;
        for (int i = 0; i < 1024; i++) begin
            for (int j = 0; j < 8; j++) begin
                acc = result_in_mat[i][j];
                for (int kk = 0; kk < 32; kk++) begin
                    acc = acc + (a_mat[i][kk] * b_mat[kk][j]);
                end
                c_exp[i][j] = acc;
            end
        end
        if(n <= 4) begin
            for(int i = 0; i < 512; i++)begin
                for(int j = 0; j < 8; j++)begin
                    c_exp[i][j] = c_exp[2*i+j/4][j%4];
                end
            end
        end
    endfunction

    function void do_copy(uvm_object rhs);
        top_matmul_item r;
        if (!$cast(r, rhs)) return;
        super.do_copy(rhs);
        case_id = r.case_id;
        m = r.m;
        k = r.k;
        n = r.n;
        result_random_on = r.result_random_on;
        for (int i = 0; i < 1024; i++) begin
            for (int k = 0; k < 32; k++) a_mat[i][k] = r.a_mat[i][k];
        end
        for (int k = 0; k < 32; k++) begin
            for (int j = 0; j < 8; j++) b_mat[k][j] = r.b_mat[k][j];
        end
        for (int i = 0; i < 1024; i++) begin
            for (int j = 0; j < 8; j++) result_in_mat[i][j] = r.result_in_mat[i][j];
        end
        for (int i = 0; i < 1024; i++) begin
            for (int j = 0; j < 8; j++) c_exp[i][j] = r.c_exp[i][j];
        end
    endfunction
endclass

class top_result_beat extends uvm_sequence_item;
    `uvm_object_utils(top_result_beat)

    int unsigned case_id;
    int unsigned m;
    int unsigned k;
    int unsigned n;
    int unsigned row_idx;
    int unsigned vals[8];

    function new(string name = "top_result_beat");
        super.new(name);
    endfunction

    function void do_copy(uvm_object rhs);
        top_result_beat r;
        if (!$cast(r, rhs)) return;
        super.do_copy(rhs);
        case_id = r.case_id;
        m = r.m;
        k = r.k;
        n = r.n;
        row_idx = r.row_idx;
        for (int j = 0; j < 8; j++) vals[j] = r.vals[j];
    endfunction
endclass

`endif
