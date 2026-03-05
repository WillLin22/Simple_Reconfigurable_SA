// Control Module - Global Stage Controller for Systolic Array
//
// Description:
//   Controls the global execution stage of the array using an FSM.
//   States are one-hot encoded and include:
//     - IDLE
//     - CONFIG
//     - PRELOAD
//     - COMPUTE
//
// Notes on interface assumptions:
//   The requirement document defines state transition conditions but does not
//   provide a complete pin-level interface. This module exposes explicit
//   condition signals so it can be integrated with existing local/share buffer
//   handshakes and status flags.

module control #(
    parameter MKN_WIDTH = 16
)(
    input  wire                     clk,
    input  wire                     rst_n,

    // M/K/N configuration input from external host
    input  wire                     mkn_valid,
    input  wire [MKN_WIDTH-1:0]     m_in,
    input  wire [MKN_WIDTH-1:0]     k_in,
    input  wire [MKN_WIDTH-1:0]     n_in,
    output wire                     config_ready,

    // Stage entry conditions from external side
    input  wire                     local_input_seen,
    input  wire                     share_input_seen,
    input  wire                     local_valid,
    input  wire                     sharebuffer_valid,

    // Optional external immediate-return control to IDLE
    input  wire                     force_idle,

    // One-hot state output: [IDLE, CONFIG, PRELOAD, COMPUTE]
    output reg  [3:0]               state,

    // Convenience stage flags
    output wire                     idle_active,
    output wire                     config_active,
    output wire                     preload_active,
    output wire                     compute_active,

    // Latched M/K/N values after successful CONFIG entry
    output reg  [MKN_WIDTH-1:0]     m_cfg,
    output reg  [MKN_WIDTH-1:0]     k_cfg,
    output reg  [MKN_WIDTH-1:0]     n_cfg
);

    // One-hot state encoding
    localparam [3:0] S_IDLE    = 4'b0001;
    localparam [3:0] S_CONFIG  = 4'b0010;
    localparam [3:0] S_PRELOAD = 4'b0100;
    localparam [3:0] S_COMPUTE = 4'b1000;

    reg [3:0] next_state;

    reg [MKN_WIDTH-1:0] preload_valid_count;
    reg [MKN_WIDTH-1:0] compute_valid_count;
    reg local_valid_d;
    reg sharebuffer_valid_d;

    wire local_valid_rise;
    wire sharebuffer_valid_rise;
    wire preload_end;
    wire compute_end;

    assign local_valid_rise = local_valid & ~local_valid_d;
    assign sharebuffer_valid_rise = sharebuffer_valid & ~sharebuffer_valid_d;

    // PRELOAD结束条件：local_valid 拉高 n 次
    assign preload_end = (preload_valid_count >= n_cfg) && (n_cfg != {MKN_WIDTH{1'b0}});

    // COMPUTE结束条件：sharebuffer_valid 拉高 m 次
    assign compute_end = (compute_valid_count >= m_cfg) && (m_cfg != {MKN_WIDTH{1'b0}});

    // =====================================================================
    // Combinational next-state logic
    // =====================================================================
    always @(*) begin
        next_state = state;
        config_ready = 1'b0;

        case (state)
            S_IDLE: begin
                // IDLE -> CONFIG
                if (mkn_valid) begin
                    next_state = S_CONFIG;
                    config_ready = 1'b1; // Indicate we are ready to accept config
                end
            end

            S_CONFIG: begin
                // CONFIG can end at any time.
                // Prefer progressing to PRELOAD once local data activity is seen.
                // Optional force back to IDLE for host-side abort.
                if (local_input_seen) begin
                    next_state = S_PRELOAD;
                end else if (force_idle) begin
                    next_state = S_IDLE;
                end
            end

            S_PRELOAD: begin
                // PRELOAD <-> COMPUTE
                // PRELOAD ends when local_valid has risen n times.
                if (preload_end && share_input_seen) begin
                    next_state = S_COMPUTE;
                end else if (preload_end && force_idle) begin
                    next_state = S_IDLE;
                end
            end

            S_COMPUTE: begin
                // COMPUTE ends when sharebuffer_valid has risen m times.
                // Allowed outgoing edges: to PRELOAD, IDLE, CONFIG.
                if (compute_end && local_input_seen) begin
                    next_state = S_PRELOAD;
                end else if (compute_end && mkn_valid) begin
                    next_state = S_CONFIG;
                    config_ready = 1'b1; // Indicate we are ready to accept new config
                end else if (compute_end && force_idle) begin
                    next_state = S_IDLE;
                end else if (compute_end) begin
                    next_state = S_IDLE;
                end
            end

            default: begin
                next_state = S_IDLE;
            end
        endcase
    end

    // =====================================================================
    // Sequential state/control register updates
    // =====================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            state          <= S_IDLE;
            m_cfg          <= {MKN_WIDTH{1'b0}};
            k_cfg          <= {MKN_WIDTH{1'b0}};
            n_cfg          <= {MKN_WIDTH{1'b0}};
            preload_valid_count <= {MKN_WIDTH{1'b0}};
            compute_valid_count <= {MKN_WIDTH{1'b0}};
            local_valid_d <= 1'b0;
            sharebuffer_valid_d <= 1'b0;
        end else begin
            state <= next_state;

            // Rising-edge sampling history
            local_valid_d <= local_valid;
            sharebuffer_valid_d <= sharebuffer_valid;

            // Latch M/K/N when entering CONFIG.
            if ((state != S_CONFIG) && (next_state == S_CONFIG)) begin
                m_cfg <= m_in;
                k_cfg <= k_in;
                n_cfg <= n_in;
            end

            // PRELOAD计数：仅在PRELOAD状态统计local_valid上升沿
            if (next_state != S_PRELOAD) begin
                preload_valid_count <= {MKN_WIDTH{1'b0}};
            end else if (local_valid_rise) begin
                preload_valid_count <= preload_valid_count + {{(MKN_WIDTH-1){1'b0}}, 1'b1};
            end

            // COMPUTE计数：仅在COMPUTE状态统计sharebuffer_valid上升沿
            if (next_state != S_COMPUTE) begin
                compute_valid_count <= {MKN_WIDTH{1'b0}};
            end else if (sharebuffer_valid_rise) begin
                compute_valid_count <= compute_valid_count + {{(MKN_WIDTH-1){1'b0}}, 1'b1};
            end
        end
    end

    // Convenience stage flags
    assign idle_active    = (state == S_IDLE);
    assign config_active  = (state == S_CONFIG);
    assign preload_active = (state == S_PRELOAD);
    assign compute_active = (state == S_COMPUTE);

endmodule