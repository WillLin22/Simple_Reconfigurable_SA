`ifndef TOP_SEQUENCE_SV
`define TOP_SEQUENCE_SV

class top_matmul_sequence extends uvm_sequence#(top_matmul_item);
    `uvm_object_utils(top_matmul_sequence)

    function new(string name = "top_matmul_sequence");
        super.new(name);
    endfunction

    virtual task body();
        top_matmul_item req;
        req = top_matmul_item::type_id::create("req");

        // A: 256x32, B: 32x8
        for (int i = 0; i < 256; i++) begin
            for (int k = 0; k < 32; k++) begin
                req.a_mat[i][k] = ((i + 1) * (k + 3)) & 32'h0000_FFFF;
            end
        end

        for (int k = 0; k < 32; k++) begin
            for (int j = 0; j < 8; j++) begin
                req.b_mat[k][j] = ((k + 5) * (j + 7)) & 32'h0000_00FF;
            end
        end

        req.build_expected();

        start_item(req);
        finish_item(req);
    endtask
endclass

`endif
