`ifndef TOP_DRIVER_SV
`define TOP_DRIVER_SV

class top_matmul_driver extends uvm_driver#(top_matmul_item);
    `uvm_component_utils(top_matmul_driver)

    virtual top_if vif;
    uvm_analysis_port#(top_matmul_item) req_ap;

    function new(string name = "top_matmul_driver", uvm_component parent = null);
        super.new(name, parent);
        req_ap = new("req_ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual top_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "driver cannot get virtual interface")
        end
    endfunction

    task automatic drive_config();
        vif.config_valid <= 1'b1;
        vif.m_in <= 16'd256;
        vif.k_in <= 16'd32;
        vif.n_in <= 16'd8;
        do @(posedge vif.clk); while (!(vif.config_valid && vif.config_ready));
        vif.config_valid <= 1'b0;
    endtask

    task automatic drive_local_b(input top_matmul_item tr);
        logic [1023:0] beat;
        int idx;
        int r;
        int c;

        for (int b = 0; b < 8; b++) begin
            beat = '0;
            for (int e = 0; e < 32; e++) begin
                idx = b * 32 + e;
                r = idx / 8;
                c = idx % 8;
                beat[e*32 +: 32] = tr.b_mat[r][c];
            end

            vif.local_in <= beat;
            vif.local_valid <= 1'b1;
            do @(posedge vif.clk); while (!(vif.local_valid && vif.local_ready));
            vif.local_valid <= 1'b0;
            vif.local_in <= '0;
            @(posedge vif.clk);
        end
    endtask

    task automatic drive_share_a(input top_matmul_item tr);
        logic [1023:0] beat;

        for (int row = 0; row < 256; row++) begin
            beat = '0;
            for (int e = 0; e < 32; e++) begin
                beat[e*32 +: 32] = tr.a_mat[row][e];
            end

            vif.share_in <= beat;
            vif.share_valid <= 1'b1;
            do @(posedge vif.clk); while (!(vif.share_valid && vif.share_ready));
            vif.share_valid <= 1'b0;
            vif.share_in <= '0;
            @(posedge vif.clk);
        end
    endtask

    task automatic clear_drive();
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
    endtask

    virtual task run_phase(uvm_phase phase);
        top_matmul_item tr;
        clear_drive();

        forever begin
            seq_item_port.get_next_item(tr);

            drive_config();
            drive_local_b(tr);
            drive_share_a(tr);

            req_ap.write(tr);
            seq_item_port.item_done();
        end
    endtask
endclass

`endif
