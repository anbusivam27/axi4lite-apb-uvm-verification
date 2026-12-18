// ============================================================================
// Module: axi_apb_assertions
// Description: SystemVerilog Assertions (SVA) for AXI4-Lite & APB Protocol
// ============================================================================
module axi_apb_assertions (
    input logic        aclk,
    input logic        aresetn,
    // APB signals
    input logic        psel,
    input logic        penable,
    input logic        pwrite,
    input logic [31:0] paddr,
    input logic        pready,
    input logic        pslverr,
    // AXI response signals
    input logic        bvalid,
    input logic        bready,
    input logic [1:0]  bresp,
    input logic        rvalid,
    input logic        rready,
    input logic [1:0]  rresp
);

    // 1. PENABLE must never be asserted without PSEL
    property p_penable_requires_psel;
        @(posedge aclk) disable iff (!aresetn)
        penable |-> psel;
    endproperty
    assert_penable_requires_psel: assert property (p_penable_requires_psel)
        else $error("[SVA] APB violation: PENABLE high while PSEL is low!");

    // 2. APB Setup phase (PSEL=1, PENABLE=0) must transition to Access phase (PSEL=1, PENABLE=1)
    property p_setup_to_access;
        @(posedge aclk) disable iff (!aresetn)
        (psel && !penable) |=> (psel && penable);
    endproperty
    assert_setup_to_access: assert property (p_setup_to_access)
        else $error("[SVA] APB violation: Setup phase did not transition to Access phase!");

    // 3. PADDR and PWRITE must stay stable during APB wait states (PREADY=0)
    property p_apb_stable_during_wait;
        @(posedge aclk) disable iff (!aresetn)
        (psel && penable && !pready) |=> ($stable(paddr) && $stable(pwrite) && $stable(psel));
    endproperty
    assert_apb_stable_during_wait: assert property (p_apb_stable_during_wait)
        else $error("[SVA] APB violation: Control signals changed during wait state!");

    // 4. AXI BVALID must remain asserted until BREADY is sampled high
    property p_bvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (bvalid && !bready) |=> (bvalid && $stable(bresp));
    endproperty
    assert_bvalid_stable: assert property (p_bvalid_stable)
        else $error("[SVA] AXI violation: BVALID/BRESP dropped before BREADY!");

    // 5. AXI RVALID must remain asserted until RREADY is sampled high
    property p_rvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (rvalid && !rready) |=> (rvalid && $stable(rresp));
    endproperty
    assert_rvalid_stable: assert property (p_rvalid_stable)
        else $error("[SVA] AXI violation: RVALID/RRESP dropped before RREADY!");

    // Functional cover properties
    cov_apb_wait_state: cover property (@(posedge aclk) disable iff (!aresetn) psel && penable && !pready);
    cov_apb_slverr:     cover property (@(posedge aclk) disable iff (!aresetn) psel && penable && pready && pslverr);

endmodule
