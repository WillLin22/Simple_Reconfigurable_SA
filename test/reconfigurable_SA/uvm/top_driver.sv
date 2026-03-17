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

    task automatic dump_matrix_file(
        input string path,
        input string header,
        input int unsigned rows,
        input int unsigned cols,
        input int unsigned data[256][32]
    );
        integer fd;

        fd = $fopen(path, "w");
        if (fd == 0) begin
            `uvm_fatal("DUMP_OPEN", $sformatf("Cannot open dump file: %s", path))
        end

        $fdisplay(fd, "%s", header);
        for (int i = 0; i < rows; i++) begin
            for (int j = 0; j < cols; j++) begin
                if (j == (cols - 1)) begin
                    $fwrite(fd, "%0d", data[i][j]);
                end else begin
                    $fwrite(fd, "%0d ", data[i][j]);
                end
            end
            $fwrite(fd, "\n");
        end

        $fclose(fd);
    endtask

    task automatic dump_req_files(input top_matmul_item tr);
        int unsigned a_dump[256][32];
        int unsigned b_dump[256][32];
        int unsigned result_dump[256][32];
        int unsigned expected_dump[256][32];
        string meta_header;
        string base_path;
        string mode_dir;
        integer fd;

        mode_dir = tr.result_random_on ? "output/result_random_on" : "output/result_random_off";
        base_path = $sformatf("%s/case_%04d", mode_dir, tr.case_id);
        meta_header = $sformatf("# case_id=%0d m=%0d k=%0d n=%0d", tr.case_id, tr.m, tr.k, tr.n);

        for (int i = 0; i < tr.m; i++) begin
            for (int j = 0; j < tr.k; j++) begin
                a_dump[i][j] = tr.a_mat[i][j];
            end
        end

        for (int i = 0; i < tr.k; i++) begin
            for (int j = 0; j < tr.n; j++) begin
                b_dump[i][j] = tr.b_mat[i][j];
            end
        end

        for (int i = 0; i < tr.m; i++) begin
            for (int j = 0; j < tr.n; j++) begin
                result_dump[i][j] = tr.result_in_mat[i][j];
                expected_dump[i][j] = tr.c_exp[i][j];
            end
        end

        dump_matrix_file({base_path, "_A.txt"}, {meta_header, " rows=", $sformatf("%0d", tr.m), " cols=", $sformatf("%0d", tr.k)}, tr.m, tr.k, a_dump);
        dump_matrix_file({base_path, "_B.txt"}, {meta_header, " rows=", $sformatf("%0d", tr.k), " cols=", $sformatf("%0d", tr.n)}, tr.k, tr.n, b_dump);
        dump_matrix_file({base_path, "_result_in.txt"}, {meta_header, " rows=", $sformatf("%0d", tr.m), " cols=", $sformatf("%0d", tr.n)}, tr.m, tr.n, result_dump);
        dump_matrix_file({base_path, "_expected_uvm.txt"}, {meta_header, " rows=", $sformatf("%0d", tr.m), " cols=", $sformatf("%0d", tr.n)}, tr.m, tr.n, expected_dump);

        fd = $fopen({base_path, "_actual_hw.txt"}, "w");
        if (fd == 0) begin
            `uvm_fatal("DUMP_OPEN", $sformatf("Cannot open actual dump file: %s_actual_hw.txt", base_path))
        end
        $fdisplay(fd, "%s rows=%0d cols=%0d", meta_header, tr.m, tr.n);
        $fclose(fd);
    endtask

    task automatic drive_config(input top_matmul_item tr);
        vif.config_valid <= 1'b1;
        vif.m_in <= tr.m[15:0];
        vif.k_in <= tr.k[15:0];
        vif.n_in <= tr.n[15:0];
        do @(posedge vif.clk); while (!(vif.config_valid && vif.config_ready));
        vif.config_valid <= 1'b0;
    endtask

    task automatic drive_local_b(input top_matmul_item tr);
        logic [1023:0] beat;
        int idx;
        int r = 0;
        int c = 0;

        for (int b = 0; b < tr.n*tr.k*32/1024; b++) begin
            beat = '0;
            for (int e = 0; e < 32; e++) begin
                idx = b * 32 + e;
                r = idx / tr.n;
                c = idx % tr.n;
                beat[e*32 +: 32] = tr.b_mat[r][c];
            end

            vif.local_in <= beat;
            vif.local_valid <= 1'b1;
            do @(posedge vif.clk); while (!(vif.local_valid && vif.local_ready));
            vif.local_valid <= 1'b0;
            vif.local_in <= '0;
        end
    endtask

    task automatic drive_share_a(input top_matmul_item tr);
        logic [1023:0] beat;
        // logic [255:0] result_beat;
        int idx;
        int r, c;

        for (int row = 0; row < tr.m*tr.k*32/1024; row++) begin
            beat = '0;
            // result_beat = '0;
            for (int e = 0; e < 32; e++) begin
                idx = row * 32 + e;
                r = idx / tr.k;
                c = idx % tr.k;
                beat[e*32 +: 32] = tr.a_mat[r][c];
            end
            // for (int j = 0; j < 8; j++) begin
            //     result_beat[j*32 +: 32] = tr.result_in_mat[row][j];
            // end

            vif.share_in <= beat;
            // vif.result_in <= result_beat;
            vif.share_valid <= 1'b1;
            // vif.result_in_valid <= 1'b1;
            do @(posedge vif.clk); while (!((vif.share_valid && vif.share_ready) /* &&
                                            (vif.result_in_valid && vif.result_in_ready) */));
            vif.share_valid <= 1'b0;
            // vif.result_in_valid <= 1'b0;
            vif.share_in <= '0;
            // vif.result_in <= '0;
        end

        // vif.result_in_valid <= 1'b0;
        // vif.result_in <= '0;
    endtask
    task drive_result(input top_matmul_item tr);
        logic [255:0] result_beat;
        int idx;
        int r, c;

        for(int drive = 0; drive < tr.m * tr.n * 32 / 256; drive++)begin
            result_beat = '0;
            for(int e = 0; e < 8; e++)begin
                idx = drive * 8 + e;
                r = idx / tr.n;
                c = idx % tr.n;
                result_beat[e*32 +: 32] = tr.result_in_mat[r][c];
            end

            vif.result_in <= result_beat;
            vif.result_in_valid <= 1'b1;
            do @(posedge vif.clk); while (!(vif.result_in_valid && vif.result_in_ready));
            vif.result_in_valid <= 1'b0;
            vif.result_in <= '0;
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

            req_ap.write(tr);
            dump_req_files(tr);

            drive_config(tr);
            drive_local_b(tr);
            fork
                drive_result(tr);
                drive_share_a(tr);
            join

            seq_item_port.item_done();
        end
    endtask
endclass

`endif
