`ifndef TOP_ENV_SV
`define TOP_ENV_SV

class top_matmul_env extends uvm_env;
    `uvm_component_utils(top_matmul_env)

    top_matmul_agent      agent;
    top_reference_model   ref_model;
    top_matmul_scoreboard scoreboard;

    function new(string name = "top_matmul_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent      = top_matmul_agent::type_id::create("agent", this);
        ref_model  = top_reference_model::type_id::create("ref_model", this);
        scoreboard = top_matmul_scoreboard::type_id::create("scoreboard", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.driver.req_ap.connect(ref_model.req_imp);
        agent.driver.req_ap.connect(scoreboard.req_imp);
        agent.driver.req_ap.connect(agent.monitor.req_imp);
        ref_model.exp_ap.connect(scoreboard.exp_imp);
        agent.monitor.ap.connect(scoreboard.act_imp);
    endfunction
endclass

`endif
