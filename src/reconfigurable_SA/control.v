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
    input  wire                     local_valid,
    input  wire                     local_ready,
    input  wire                     share_valid,
    input  wire                     share_ready,

    // Optional external immediate-return control to IDLE
    input  wire                     force_idle,

    // One-hot state output: [IDLE, CONFIG, PRELOAD, COMPUTE]
    output reg  [3:0]               state,

    // Convenience stage flags
    output wire                     idle_active,
    output wire                     config_active,
    output wire                     preload_active,
    output wire                     compute_active,

    input  wire                     lb_preload_end,
    input  wire                     sb_compute_end,  
    input  wire                     result_end,

    // Latched M/K/N values after successful CONFIG entry
    output reg  [MKN_WIDTH-1:0]     m_cfg,
    output reg  [MKN_WIDTH-1:0]     k_cfg,
    output reg  [MKN_WIDTH-1:0]     n_cfg,

    // Reconfigurable mode outputs
    output wire                     k_mode,
    output wire                     n_mode
);

    // One-hot state encoding
    localparam [3:0] S_IDLE    = 4'b0001;
    localparam [3:0] S_CONFIG  = 4'b0010;
    localparam [3:0] S_PRELOAD = 4'b0100;
    localparam [3:0] S_COMPUTE = 4'b1000;

    reg [3:0] next_state;

    reg [MKN_WIDTH-1:0] preload_valid_count;
    reg [MKN_WIDTH-1:0] compute_valid_count;
    reg k_mode_cfg;
    reg n_mode_cfg;

    assign config_ready = next_state == S_CONFIG;

    wire preload_end;
    wire compute_end;

    assign preload_end = lb_preload_end && (preload_valid_count == {!k_mode && !n_mode, 
                                                                    k_mode && !n_mode || !k_mode && n_mode,
                                                                    k_mode && n_mode, 1'b0});
    assign compute_end = sb_compute_end && result_end && (compute_valid_count == (m_cfg >> k_mode));

    // =====================================================================
    // Combinational next-state logic
    // =====================================================================
    always @(*) begin
        next_state = state;

        case (state)
            S_IDLE: begin
                // IDLE -> CONFIG
                if (mkn_valid) begin
                    next_state = S_CONFIG;
                end
            end

            S_CONFIG: begin
                // CONFIG can end at any time.
                // Prefer progressing to PRELOAD once local data activity is seen.
                // Optional force back to IDLE for host-side abort.
                if (local_valid) begin
                    next_state = S_PRELOAD;
                end else if (force_idle) begin
                    next_state = S_IDLE;
                end else if (mkn_valid) begin
                    // Allow re-entering CONFIG to update M/K/N if needed
                    next_state = S_CONFIG;
                end
            end

            S_PRELOAD: begin
                // PRELOAD <-> COMPUTE
                // PRELOAD ends when local_valid has risen n times.
                if (preload_end && share_valid) begin
                    next_state = S_COMPUTE;
                end else if (preload_end && force_idle) begin
                    next_state = S_IDLE;
                end
            end

            S_COMPUTE: begin
                // COMPUTE ends when sharebuffer_valid has risen m times.
                // Allowed outgoing edges: to PRELOAD, IDLE, CONFIG.
                if (compute_end && local_valid) begin
                    next_state = S_PRELOAD;
                end else if (compute_end && mkn_valid) begin
                    next_state = S_CONFIG;
                end else if (compute_end && force_idle) begin
                    next_state = S_IDLE;
                end else if (compute_end && share_valid) begin
                    next_state = S_COMPUTE;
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
            k_mode_cfg <= 1'b0;
            n_mode_cfg <= 1'b0;
        end else begin
            state <= next_state;

            // Latch M/K/N when entering CONFIG.
            if (mkn_valid && config_ready) begin
                m_cfg <= m_in;
                k_cfg <= k_in;
                n_cfg <= n_in;
                n_mode_cfg <= (n_in <= 16'd4);
                k_mode_cfg <= (k_in <= 16'd16);
            end

            // PRELOAD计数：仅在PRELOAD状态统计local_valid上升沿
            if (state != S_PRELOAD) begin
                preload_valid_count <= {MKN_WIDTH{1'b0}};
            end else if (local_ready && local_valid) begin
                preload_valid_count <= preload_valid_count + {{(MKN_WIDTH-1){1'b0}}, 1'b1};
            end

            // COMPUTE计数：仅在COMPUTE状态统计sharebuffer_valid上升沿
            if (state != S_COMPUTE) begin
                compute_valid_count <= {MKN_WIDTH{1'b0}};
            end else if (share_ready && share_valid) begin
                compute_valid_count <= compute_valid_count + {{(MKN_WIDTH-1){1'b0}}, 1'b1};
            end
        end
    end

    // Convenience stage flags
    assign idle_active    = (state == S_IDLE);
    assign config_active  = (state == S_CONFIG);
    assign preload_active = (state == S_PRELOAD);
    assign compute_active = (state == S_COMPUTE);
    assign n_mode = (preload_active || compute_active) ? n_mode_cfg : 1'b0;
    assign k_mode = (preload_active || compute_active) ? k_mode_cfg : 1'b0;

endmodule