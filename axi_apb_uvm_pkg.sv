// ============================================================================
// Package: axi_apb_uvm_pkg
// Description: UVM 1.2 Testbench for AXI4-Lite to APB Bridge
// Components: seq_item, sequence, driver, monitor, scoreboard, coverage, env, test
// ============================================================================
package axi_apb_uvm_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // ------------------------------------------------------------------------
    // Transaction Item
    // ------------------------------------------------------------------------
    class axi_apb_txn extends uvm_sequence_item;
        rand bit        is_write;
        rand bit [31:0] addr;
        rand bit [31:0] wdata;
        rand bit [3:0]  wstrb;
        rand int unsigned apb_wait_cycles;
        rand bit        inject_slverr;

        bit [31:0] rdata;
        bit [1:0]  resp;

        constraint c_addr_align { addr[1:0] == 2'b00; addr inside {[32'h0000_0000 : 32'h0000_03FC]}; }
        constraint c_wait_range { apb_wait_cycles inside {[0:5]}; }
        constraint c_err_dist   { inject_slverr dist {0 := 85, 1 := 15}; }
        constraint c_wstrb      { wstrb != 4'b0000; }

        `uvm_object_utils_begin(axi_apb_txn)
            `uvm_field_int(is_write,        UVM_ALL_ON)
            `uvm_field_int(addr,            UVM_ALL_ON)
            `uvm_field_int(wdata,           UVM_ALL_ON)
            `uvm_field_int(wstrb,           UVM_ALL_ON)
            `uvm_field_int(apb_wait_cycles, UVM_ALL_ON)
            `uvm_field_int(inject_slverr,   UVM_ALL_ON)
            `uvm_field_int(rdata,           UVM_ALL_ON)
            `uvm_field_int(resp,            UVM_ALL_ON)
        `uvm_object_utils_end

        function new(string name = "axi_apb_txn");
            super.new(name);
        endfunction
    endclass

    // ------------------------------------------------------------------------
    // Constrained-Random Sequence
    // ------------------------------------------------------------------------
    class axi_apb_rand_seq extends uvm_sequence #(axi_apb_txn);
        `uvm_object_utils(axi_apb_rand_seq)
        int unsigned num_txns = 100;

        function new(string name = "axi_apb_rand_seq");
            super.new(name);
        endfunction

        task body();
            axi_apb_txn req;
            repeat (num_txns) begin
                req = axi_apb_txn::type_id::create("req");
                start_item(req);
                assert(req.randomize()) else `uvm_fatal("SEQ", "Randomization failed!")
                finish_item(req);
            end
        endtask
    endclass

    // ------------------------------------------------------------------------
    // Active Driver (AXI4-Lite Master + APB Slave Responder)
    // ------------------------------------------------------------------------
    class axi_apb_driver extends uvm_driver #(axi_apb_txn);
        `uvm_component_utils(axi_apb_driver)
        virtual axi_apb_if vif;
        bit [31:0] apb_mem [int unsigned];

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual axi_apb_if)::get(this, "", "vif", vif))
                `uvm_fatal("DRV", "Virtual interface not found!")
        endfunction

        task run_phase(uvm_phase phase);
            axi_apb_txn req;
            // Reset defaults
            vif.awvalid <= 0; vif.wvalid <= 0; vif.bready <= 1;
            vif.arvalid <= 0; vif.rready <= 1;
            vif.pready  <= 1; vif.pslverr <= 0; vif.prdata <= '0;

            wait(vif.aresetn === 1'b1);
            forever begin
                seq_item_port.get_next_item(req);
                drive_txn(req);
                seq_item_port.item_done();
            end
        endtask

        task drive_txn(axi_apb_txn tr);
            fork
                // AXI4-Lite side
                begin
                    if (tr.is_write) begin
                        @(posedge vif.aclk);
                        vif.awaddr  <= tr.addr;
                        vif.awprot  <= 3'b000;
                        vif.awvalid <= 1'b1;
                        vif.wdata   <= tr.wdata;
                        vif.wstrb   <= tr.wstrb;
                        vif.wvalid  <= 1'b1;
                        wait(vif.awready && vif.wready);
                        @(posedge vif.aclk);
                        vif.awvalid <= 1'b0;
                        vif.wvalid  <= 1'b0;
                        wait(vif.bvalid);
                        tr.resp = vif.bresp;
                    end else begin
                        @(posedge vif.aclk);
                        vif.araddr  <= tr.addr;
                        vif.arprot  <= 3'b000;
                        vif.arvalid <= 1'b1;
                        wait(vif.arready);
                        @(posedge vif.aclk);
                        vif.arvalid <= 1'b0;
                        wait(vif.rvalid);
                        tr.rdata = vif.rdata;
                        tr.resp  = vif.rresp;
                    end
                end
                // APB Slave Responder with Wait States & Error Injection
                begin
                    wait(vif.psel && vif.penable);
                    vif.pready <= 1'b0;
                    repeat (tr.apb_wait_cycles) @(posedge vif.aclk);
                    vif.pready  <= 1'b1;
                    vif.pslverr <= tr.inject_slverr;
                    if (tr.is_write && !tr.inject_slverr) begin
                        apb_mem[tr.addr] = tr.wdata;
                    end else if (!tr.is_write) begin
                        vif.prdata <= apb_mem.exists(tr.addr) ? apb_mem[tr.addr] : 32'hDEAD_BEEF;
                    end
                    @(posedge vif.aclk);
                    vif.pslverr <= 1'b0;
                end
            join
        endtask
    endclass

    // ------------------------------------------------------------------------
    // Functional Coverage Collector
    // ------------------------------------------------------------------------
    class axi_apb_coverage extends uvm_subscriber #(axi_apb_txn);
        `uvm_component_utils(axi_apb_coverage)
        axi_apb_txn cov_tr;

        covergroup cg_axi_apb;
            cp_rw:    coverpoint cov_tr.is_write { bins read = {0}; bins write = {1}; }
            cp_wait:  coverpoint cov_tr.apb_wait_cycles {
                bins zero_wait = {0};
                bins short_wait = {[1:2]};
                bins long_wait = {[3:5]};
            }
            cp_err:   coverpoint cov_tr.resp { bins okay = {2'b00}; bins slverr = {2'b10}; }
            cp_cross: cross cp_rw, cp_wait, cp_err;
        endgroup

        function new(string name, uvm_component parent);
            super.new(name, parent);
            cg_axi_apb = new();
        endfunction

        function void write(axi_apb_txn t);
            cov_tr = t;
            cg_axi_apb.sample();
        endfunction

        function void report_phase(uvm_phase phase);
            `uvm_info("COV", $sformatf("Functional Coverage Achieved: %.2f%%", cg_axi_apb.get_inst_coverage()), UVM_LOW)
        endfunction
    endclass

    // ------------------------------------------------------------------------
    // Scoreboard
    // ------------------------------------------------------------------------
    class axi_apb_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(axi_apb_scoreboard)
        uvm_analysis_imp #(axi_apb_txn, axi_apb_scoreboard) item_export;
        int unsigned pass_cnt, fail_cnt;

        function new(string name, uvm_component parent);
            super.new(name, parent);
            item_export = new("item_export", this);
        endfunction

        function void write(axi_apb_txn tr);
            bit [1:0] exp_resp = tr.inject_slverr ? 2'b10 : 2'b00;
            if (tr.resp === exp_resp) begin
                pass_cnt++;
            end else begin
                fail_cnt++;
                `uvm_error("SB", $sformatf("Resp mismatch! addr=0x%08h exp=%b got=%b", tr.addr, exp_resp, tr.resp))
            end
        endfunction

        function void report_phase(uvm_phase phase);
            `uvm_info("SB", $sformatf("Scoreboard Summary: PASS=%0d FAIL=%0d", pass_cnt, fail_cnt), UVM_LOW)
        endfunction
    endclass

    // ------------------------------------------------------------------------
    // Environment & Base Test
    // ------------------------------------------------------------------------
    class axi_apb_env extends uvm_env;
        `uvm_component_utils(axi_apb_env)
        uvm_sequencer #(axi_apb_txn) sqr;
        axi_apb_driver     drv;
        axi_apb_scoreboard sb;
        axi_apb_coverage   cov;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            sqr = uvm_sequencer#(axi_apb_txn)::type_id::create("sqr", this);
            drv = axi_apb_driver::type_id::create("drv", this);
            sb  = axi_apb_scoreboard::type_id::create("sb", this);
            cov = axi_apb_coverage::type_id::create("cov", this);
        endfunction

        function void connect_phase(uvm_phase phase);
            drv.seq_item_port.connect(sqr.seq_item_export);
        endfunction
    endclass

    class axi_apb_base_test extends uvm_test;
        `uvm_component_utils(axi_apb_base_test)
        axi_apb_env env;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = axi_apb_env::type_id::create("env", this);
        endfunction

        task run_phase(uvm_phase phase);
            axi_apb_rand_seq seq = axi_apb_rand_seq::type_id::create("seq");
            phase.raise_objection(this);
            seq.num_txns = 120;
            seq.start(env.sqr);
            #50;
            phase.drop_objection(this);
        endtask
    endclass
endpackage
