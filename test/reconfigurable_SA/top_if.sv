interface top_if;
    logic clk;
    logic rst_n;

    logic [1023:0] local_in;
    logic [1023:0] share_in;
    logic local_valid;
    logic share_valid;
    logic local_ready;
    logic share_ready;

    logic [255:0] result_in;
    logic result_in_valid;
    logic result_in_ready;

    logic config_valid;
    logic [15:0] m_in;
    logic [15:0] k_in;
    logic [15:0] n_in;
    logic config_ready;

    logic [255:0] result_out;
    logic result_out_valid;
endinterface
