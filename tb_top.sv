// ============================================================================
// Module: tb_top
// Description: Top-level simulation harness for AXI4-Lite to APB UVM testbench
// ============================================================================
`timescale 1ns/1ps

module tb_top;
    import uvm_pkg::*;
    import axi_apb_uvm_pkg::*;

    logic aclk;
    logic aresetn;

    // 100 MHz clock
    initial aclk = 1'b0;
    always #5 aclk = ~aclk;

    // Active-low reset
    initial begin
        aresetn = 1'b0;
        repeat (5) @(posedge aclk);
        aresetn = 1'b1;
    end

    // Interface instantiation
    axi_apb_if #(.ADDR_WIDTH(32), .DATA_WIDTH(32)) vif (
        .aclk    (aclk),
        .aresetn (aresetn)
    );

    // DUT instantiation
    axi4lite_to_apb_bridge #(.ADDR_WIDTH(32), .DATA_WIDTH(32)) dut (
        .aclk          (aclk),
        .aresetn       (aresetn),
        .s_axi_awaddr  (vif.awaddr),
        .s_axi_awprot  (vif.awprot),
        .s_axi_awvalid (vif.awvalid),
        .s_axi_awready (vif.awready),
        .s_axi_wdata   (vif.wdata),
        .s_axi_wstrb   (vif.wstrb),
        .s_axi_wvalid  (vif.wvalid),
        .s_axi_wready  (vif.wready),
        .s_axi_bresp   (vif.bresp),
        .s_axi_bvalid  (vif.bvalid),
        .s_axi_bready  (vif.bready),
        .s_axi_araddr  (vif.araddr),
        .s_axi_arprot  (vif.arprot),
        .s_axi_arvalid (vif.arvalid),
        .s_axi_arready (vif.arready),
        .s_axi_rdata   (vif.rdata),
        .s_axi_rresp   (vif.rresp),
        .s_axi_rvalid  (vif.rvalid),
        .s_axi_rready  (vif.rready),
        .m_apb_paddr   (vif.paddr),
        .m_apb_pprot   (vif.pprot),
        .m_apb_psel    (vif.psel),
        .m_apb_penable (vif.penable),
        .m_apb_pwrite  (vif.pwrite),
        .m_apb_pwdata  (vif.pwdata),
        .m_apb_pstrb   (vif.pstrb),
        .m_apb_prdata  (vif.prdata),
        .m_apb_pready  (vif.pready),
        .m_apb_pslverr (vif.pslverr)
    );

    // SVA Protocol Checker Binding
    axi_apb_assertions u_sva (
        .aclk    (aclk),
        .aresetn (aresetn),
        .psel    (vif.psel),
        .penable (vif.penable),
        .pwrite  (vif.pwrite),
        .paddr   (vif.paddr),
        .pready  (vif.pready),
        .pslverr (vif.pslverr),
        .bvalid  (vif.bvalid),
        .bready  (vif.bready),
        .bresp   (vif.bresp),
        .rvalid  (vif.rvalid),
        .rready  (vif.rready),
        .rresp   (vif.rresp)
    );

    // Waveform dump & UVM test launch
    initial begin
        $dumpfile("axi_apb_sim.vcd");
        $dumpvars(0, tb_top);
        uvm_config_db#(virtual axi_apb_if)::set(null, "*", "vif", vif);
        run_test("axi_apb_base_test");
    end
endmodule
