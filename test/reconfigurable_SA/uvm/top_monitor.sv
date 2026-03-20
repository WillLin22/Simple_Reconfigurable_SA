`ifndef TOP_MONITOR_SV
`define TOP_MONITOR_SV

`uvm_analysis_imp_decl(_reqmon)

class top_result_monitor extends uvm_component;
    `uvm_component_utils(top_result_monitor)

    virtual top_if vif;
    uvm_analysis_port#(top_result_beat) ap;
    uvm_analysis_imp_reqmon#(top_matmul_item, top_result_monitor) req_imp;

    top_matmul_item req_q[$];
    top_matmul_item current_req;
    int unsigned current_row;
    int unsigned current_out_rows;

    function new(string name = "top_result_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
        req_imp = new("req_imp", this);
        current_req = null;
        current_row = 0;
        current_out_rows = 0;
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual top_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "monitor cannot get virtual interface")
        end
    endfunction

    function void write_reqmon(top_matmul_item tr);
        top_matmul_item cache;
        cache = top_matmul_item::type_id::create($sformatf("monitor_case_%0d", tr.case_id));
        cache.copy(tr);
        req_q.push_back(cache);
    endfunction

    task automatic append_actual_row(input top_result_beat beat);
        integer fd;
        string path;
        string mode_dir;

        mode_dir = current_req.result_random_on ? "output/result_random_on" : "output/result_random_off";
        path = $sformatf("%s/case_%04d_actual_hw.txt", mode_dir, beat.case_id);
        fd = $fopen(path, "a");
        if (fd == 0) begin
            `uvm_fatal("ACTUAL_OPEN", $sformatf("Cannot open actual result file: %s", path))
        end

        for (int j = 0; j < 8; j++) begin
            if (j == (8 - 1)) begin
                $fwrite(fd, "%0d", beat.vals[j]);
            end else begin
                $fwrite(fd, "%0d ", beat.vals[j]);
            end
        end
        $fwrite(fd, "\n");
        $fclose(fd);
    endtask

    virtual task run_phase(uvm_phase phase);
        top_result_beat beat;
        forever begin
            @(posedge vif.clk);
            if (vif.result_out_valid) begin
                if (current_req == null) begin
                    if (req_q.size() == 0) begin
                        `uvm_fatal("ACTUAL_NO_REQ", "Observed result_out_valid before monitor received request metadata")
                    end
                    current_req = req_q.pop_front();
                    current_row = 0;
                    current_out_rows = (current_req.n <= 4) ? (current_req.m/2) : current_req.m;
                end

                beat = top_result_beat::type_id::create("beat");
                beat.case_id = current_req.case_id;
                beat.m = current_out_rows;
                beat.k = current_req.k;
                beat.n = current_req.n;
                beat.row_idx = current_row;
                for (int j = 0; j < 8; j++) begin
                    beat.vals[j] = vif.result_out[j*32 +: 32];
                end
                append_actual_row(beat);
                ap.write(beat);
                current_row++;
                if (current_row == current_out_rows) begin
                    current_req = null;
                    current_row = 0;
                    current_out_rows = 0;
                end
            end
        end
    endtask
endclass

`endif
