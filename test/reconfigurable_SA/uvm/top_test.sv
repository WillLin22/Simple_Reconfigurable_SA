`ifndef TOP_TEST_SV
`define TOP_TEST_SV

class top_matmul_test extends uvm_test;
    `uvm_component_utils(top_matmul_test)

    top_matmul_env env;
    virtual top_if vif;

    function new(string name = "top_matmul_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = top_matmul_env::type_id::create("env", this);
        if (!uvm_config_db#(virtual top_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "test cannot get virtual interface")
        end
    endfunction

    virtual task run_phase(uvm_phase phase);
        top_matmul_sequence seq;
        int unsigned m_plus;
        int unsigned k_plus;
        int unsigned n_plus;
        int unsigned case_num;
        int unsigned expected_compared;
        int unsigned wait_cycles;
        int unsigned result_mode_i;
        bit has_m;
        bit has_k;
        bit has_n;
        bit result_random_on;
        bit done;
        bit force_single_size;
        int unsigned size_m[$];
        int unsigned size_k[$];
        int unsigned size_n[$];
        string result_mode_s;
        int unsigned global_case_id;
        int fd;
        time test_start_time;
        time test_end_time;
        time test_duration;
        string log_path;

        has_m = $value$plusargs("M=%d", m_plus);
        has_k = $value$plusargs("K=%d", k_plus);
        has_n = $value$plusargs("N=%d", n_plus);

        force_single_size = has_m || has_k || has_n;
        if (!has_m) m_plus = 256;
        if (!has_k) k_plus = 32;
        if (!has_n) n_plus = 8;

        if (m_plus < 1) m_plus = 1;
        if (m_plus > 256) m_plus = 256;
        if (k_plus < 1) k_plus = 1;
        if (k_plus > 32) k_plus = 32;
        if (n_plus < 1) n_plus = 1;
        if (n_plus > 8) n_plus = 8;

        case_num = 32;
        void'($value$plusargs("CASE_NUM=%d", case_num));
        if (case_num < 1) case_num = 1;

        result_random_on = 1'b0;
        if ($value$plusargs("RESULT_ON=%s", result_mode_s)) begin
            if ((result_mode_s == "RAND") || (result_mode_s == "RANDOM") || (result_mode_s == "random") || (result_mode_s == "1")) begin
                result_random_on = 1'b1;
            end
        end else if ($value$plusargs("RESULT_ON=%d", result_mode_i)) begin
            result_random_on = (result_mode_i != 0);
        end

        if (force_single_size) begin
            size_m.push_back(m_plus);
            size_k.push_back(k_plus);
            size_n.push_back(n_plus);
        end else begin
            size_m.push_back(1024); size_k.push_back(32); size_n.push_back(8);
            size_m.push_back(1024); size_k.push_back(16); size_n.push_back(8);
            size_m.push_back(1024); size_k.push_back(32); size_n.push_back(4);
            size_m.push_back(1024); size_k.push_back(16); size_n.push_back(4);
            size_m.push_back(256); size_k.push_back(32); size_n.push_back(8);
            size_m.push_back(256); size_k.push_back(16); size_n.push_back(8);
            size_m.push_back(256); size_k.push_back(32); size_n.push_back(4);
            size_m.push_back(256); size_k.push_back(16); size_n.push_back(4);
            size_m.push_back(128); size_k.push_back(32); size_n.push_back(8);
            size_m.push_back(128); size_k.push_back(16); size_n.push_back(8);
            size_m.push_back(128); size_k.push_back(32); size_n.push_back(4);
            size_m.push_back(128); size_k.push_back(16); size_n.push_back(4);
            size_m.push_back(64); size_k.push_back(32); size_n.push_back(8);
            size_m.push_back(64); size_k.push_back(16); size_n.push_back(8);
            size_m.push_back(64); size_k.push_back(32); size_n.push_back(4);
            size_m.push_back(64); size_k.push_back(16); size_n.push_back(4);
            size_m.push_back(32); size_k.push_back(32); size_n.push_back(8);
            size_m.push_back(32); size_k.push_back(16); size_n.push_back(8);
            size_m.push_back(32); size_k.push_back(32); size_n.push_back(4);
            size_m.push_back(32); size_k.push_back(16); size_n.push_back(4);
        end

        log_path = "../../data/reconfigurable_SA_test_report.log";
        fd = $fopen(log_path, "w");
        if (fd == 0) begin
            `uvm_fatal("LOG_OPEN", $sformatf("Cannot open log file: %s", log_path))
        end

        test_start_time = $time;
        $fdisplay(fd, "============================================================");
        $fdisplay(fd, "ARCH                : reconfigurable_SA");
        $fdisplay(fd, "TEST_NAME           : %s", get_type_name());
        $fdisplay(fd, "TEST_START_TIME(ns) : %0t", test_start_time);
        $fdisplay(fd, "RESULT_RANDOM_ON    : %0d", result_random_on);
        $fdisplay(fd, "CASE_NUM_PER_SHAPE  : %0d", case_num);
        $fdisplay(fd, "SHAPE_GROUPS        : %0d", size_m.size());
        $fdisplay(fd, "TOTAL_CASES         : %0d", size_m.size() * case_num);
        for (int s = 0; s < size_m.size(); s++) begin
            $fdisplay(fd, "SHAPE[%0d]            : M=%0d K=%0d N=%0d CASES=%0d",
                     s, size_m[s], size_k[s], size_n[s], case_num);
        end
        $fflush(fd);

        phase.raise_objection(this);

        vif.rst_n <= 1'b0;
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

        repeat (10) @(posedge vif.clk);
        vif.rst_n <= 1'b1;
        repeat (5) @(posedge vif.clk);

        `uvm_info("TEST_CFG", $sformatf("CASE_NUM=%0d RESULT_ON(random=%0d)", case_num, result_random_on), UVM_LOW)

        global_case_id = 0;
        expected_compared = 0;

        for (int s = 0; s < size_m.size(); s++) begin
            `uvm_info("SIZE_CFG", $sformatf("Running size group %0d: M=%0d K=%0d N=%0d", s, size_m[s], size_k[s], size_n[s]), UVM_LOW)
            $fdisplay(fd, "SHAPE[%0d]_START(ns)   : %0t", s, $time);
            for (int c = 0; c < case_num; c++) begin
                seq = top_matmul_sequence::type_id::create($sformatf("seq_s%0d_c%0d", s, c));
                seq.case_id = global_case_id;
                seq.cfg_m = size_m[s];
                seq.cfg_k = size_k[s];
                seq.cfg_n = size_n[s];
                seq.result_random_on = result_random_on;
                seq.start(env.agent.sequencer);

                expected_compared += (size_n[s] <= 4) ? (size_m[s]/2) : size_m[s];
                wait_cycles = 0;
                done = 0;
                while (!done && wait_cycles < 800000) begin
                    @(posedge vif.clk);
                    wait_cycles++;
                    if (env.scoreboard.compared_beats >= expected_compared) begin
                        done = 1;
                    end
                end

                if (!done) begin
                    `uvm_fatal("TIMEOUT",
                        $sformatf("Case timeout: case=%0d size(M=%0d,K=%0d,N=%0d) compared=%0d expected=%0d",
                                  global_case_id, size_m[s], size_k[s], size_n[s],
                                  env.scoreboard.compared_beats, expected_compared))
                end

                global_case_id++;
            end
            $fdisplay(fd, "SHAPE[%0d]_END(ns)     : %0t", s, $time);
            $fflush(fd);
        end

        test_end_time = $time;
        test_duration = test_end_time - test_start_time;
        $fdisplay(fd, "TEST_END_TIME(ns)   : %0t", test_end_time);
        $fdisplay(fd, "TEST_DURATION(ns)   : %0t", test_duration);
        $fdisplay(fd, "FINAL_COMPARED      : %0d", env.scoreboard.compared_beats);
        $fdisplay(fd, "============================================================");
        $fflush(fd);
        $fclose(fd);

        phase.drop_objection(this);
    endtask
endclass

`endif
