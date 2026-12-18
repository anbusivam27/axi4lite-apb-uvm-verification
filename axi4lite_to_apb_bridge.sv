// ============================================================================
// Module: axi4lite_to_apb_bridge
// Description: Synthesizable AXI4-Lite Slave to APB3/APB4 Master Bridge
// Supports single-beat read/write translation, wait states (PREADY),
// slave error propagation (PSLVERR -> SLVERR), and clean reset recovery.
// ============================================================================
module axi4lite_to_apb_bridge #(
    parameter int ADDR_WIDTH = 32,
    parameter int DATA_WIDTH = 32
) (
    input  logic                    aclk,
    input  logic                    aresetn,

    // AXI4-Lite Slave Interface
    // Write Address Channel
    input  logic [ADDR_WIDTH-1:0]   s_axi_awaddr,
    input  logic [2:0]              s_axi_awprot,
    input  logic                    s_axi_awvalid,
    output logic                    s_axi_awready,
    // Write Data Channel
    input  logic [DATA_WIDTH-1:0]   s_axi_wdata,
    input  logic [DATA_WIDTH/8-1:0] s_axi_wstrb,
    input  logic                    s_axi_wvalid,
    output logic                    s_axi_wready,
    // Write Response Channel
    output logic [1:0]              s_axi_bresp,
    output logic                    s_axi_bvalid,
    input  logic                    s_axi_bready,
    // Read Address Channel
    input  logic [ADDR_WIDTH-1:0]   s_axi_araddr,
    input  logic [2:0]              s_axi_arprot,
    input  logic                    s_axi_arvalid,
    output logic                    s_axi_arready,
    // Read Data Channel
    output logic [DATA_WIDTH-1:0]   s_axi_rdata,
    output logic [1:0]              s_axi_rresp,
    output logic                    s_axi_rvalid,
    input  logic                    s_axi_rready,

    // APB Master Interface
    output logic [ADDR_WIDTH-1:0]   m_apb_paddr,
    output logic [2:0]              m_apb_pprot,
    output logic                    m_apb_psel,
    output logic                    m_apb_penable,
    output logic                    m_apb_pwrite,
    output logic [DATA_WIDTH-1:0]   m_apb_pwdata,
    output logic [DATA_WIDTH/8-1:0] m_apb_pstrb,
    input  logic [DATA_WIDTH-1:0]   m_apb_prdata,
    input  logic                    m_apb_pready,
    input  logic                    m_apb_pslverr
);

    typedef enum logic [2:0] {
        ST_IDLE   = 3'b000,
        ST_SETUP  = 3'b001,
        ST_ACCESS = 3'b010,
        ST_WRESP  = 3'b011,
        ST_RRESP  = 3'b100
    } state_t;

    state_t state, next_state;

    logic [ADDR_WIDTH-1:0]   latched_addr;
    logic [2:0]              latched_prot;
    logic [DATA_WIDTH-1:0]   latched_wdata;
    logic [DATA_WIDTH/8-1:0] latched_wstrb;
    logic                    latched_write;
    logic [DATA_WIDTH-1:0]   latched_rdata;
    logic                    latched_err;

    // Sequential State & Datapath Registers
    always_ff @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            state         <= ST_IDLE;
            latched_addr  <= '0;
            latched_prot  <= '0;
            latched_wdata <= '0;
            latched_wstrb <= '0;
            latched_write <= 1'b0;
            latched_rdata <= '0;
            latched_err   <= 1'b0;
        end else begin
            state <= next_state;

            if (state == ST_IDLE) begin
                if (s_axi_awvalid && s_axi_wvalid) begin
                    latched_addr  <= s_axi_awaddr;
                    latched_prot  <= s_axi_awprot;
                    latched_wdata <= s_axi_wdata;
                    latched_wstrb <= s_axi_wstrb;
                    latched_write <= 1'b1;
                end else if (s_axi_arvalid) begin
                    latched_addr  <= s_axi_araddr;
                    latched_prot  <= s_axi_arprot;
                    latched_write <= 1'b0;
                end
            end else if (state == ST_ACCESS && m_apb_pready) begin
                latched_err <= m_apb_pslverr;
                if (!latched_write) begin
                    latched_rdata <= m_apb_prdata;
                end
            end
        end
    end

    // Next-State Logic
    always_comb begin
        next_state = state;
        case (state)
            ST_IDLE: begin
                if ((s_axi_awvalid && s_axi_wvalid) || s_axi_arvalid)
                    next_state = ST_SETUP;
            end
            ST_SETUP: begin
                next_state = ST_ACCESS;
            end
            ST_ACCESS: begin
                if (m_apb_pready)
                    next_state = latched_write ? ST_WRESP : ST_RRESP;
            end
            ST_WRESP: begin
                if (s_axi_bready)
                    next_state = ST_IDLE;
            end
            ST_RRESP: begin
                if (s_axi_rready)
                    next_state = ST_IDLE;
            end
            default: next_state = ST_IDLE;
        endcase
    end

    // AXI4-Lite Outputs
    assign s_axi_awready = (state == ST_IDLE) && s_axi_awvalid && s_axi_wvalid;
    assign s_axi_wready  = (state == ST_IDLE) && s_axi_awvalid && s_axi_wvalid;
    assign s_axi_arready = (state == ST_IDLE) && !(s_axi_awvalid && s_axi_wvalid) && s_axi_arvalid;

    assign s_axi_bvalid  = (state == ST_WRESP);
    assign s_axi_bresp   = latched_err ? 2'b10 : 2'b00; // SLVERR : OKAY

    assign s_axi_rvalid  = (state == ST_RRESP);
    assign s_axi_rdata   = latched_rdata;
    assign s_axi_rresp   = latched_err ? 2'b10 : 2'b00;

    // APB Outputs
    assign m_apb_psel    = (state == ST_SETUP) || (state == ST_ACCESS);
    assign m_apb_penable = (state == ST_ACCESS);
    assign m_apb_pwrite  = latched_write;
    assign m_apb_paddr   = latched_addr;
    assign m_apb_pprot   = latched_prot;
    assign m_apb_pwdata  = latched_wdata;
    assign m_apb_pstrb   = latched_write ? latched_wstrb : '0;

endmodule
