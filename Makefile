# Makefile for AXI4-Lite to APB Bridge UVM Verification
FILES = rtl/axi4lite_to_apb_bridge.sv \
        sva/axi_apb_assertions.sv \
        tb/axi_apb_if.sv \
        tb/axi_apb_uvm_pkg.sv \
        tb/tb_top.sv

vcs:
	vcs -full64 -sverilog -ntb_opts uvm-1.2 -debug_access+all -cm line+cond+fsm+tgl+branch $(FILES) -o simv
	./simv +UVM_TESTNAME=axi_apb_base_test -cm line+cond+fsm+tgl+branch

questa:
	vlib work
	vlog -sv +incdir+$(UVM_HOME) $(FILES)
	vsim -c -do "run -all; quit" tb_top +UVM_TESTNAME=axi_apb_base_test

clean:
	rm -rf simv* csrc ucli.key vc_hdrs.h work transcript *.vcd *.fsdb *.vdb
