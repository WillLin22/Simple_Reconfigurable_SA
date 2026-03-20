CC_RED    := 
CC_GREEN  := 
CC_YELLOW := 
CC_CYAN   := 
CC_RESET  := 

SRC_DIR   := src/simple_SA
TEST_DIR  := test/simple_SA
BUILD_DIR := build/simple_SA

ifndef TEST_SIMPLE
	SRC_DIR   := src/reconfigurable_SA
	TEST_DIR  := test/reconfigurable_SA
	BUILD_DIR := build/reconfigurable_SA
endif



TOP       ?= top_tb
UVM_TEST  ?= top_matmul_test
SIMV      := $(BUILD_DIR)/simv
FILELIST  := $(BUILD_DIR)/filelist.f
FSDB      := $(BUILD_DIR)/top_matmul.fsdb

RTL_V_SRCS  := $(wildcard $(SRC_DIR)/*.v)
RTL_SV_SRCS := $(wildcard $(SRC_DIR)/*.sv)
RTL_SRCS := $(RTL_V_SRCS) $(RTL_SV_SRCS)
TB_PKG_SRCS := $(wildcard $(TEST_DIR)/*_pkg.sv)
TB_IF_SRCS  := $(wildcard $(TEST_DIR)/*_if.sv)
TB_TB_SRCS  := $(wildcard $(TEST_DIR)/*_tb.sv)
TB_SRCS  := $(TB_PKG_SRCS) $(TB_IF_SRCS) $(TB_TB_SRCS)

VCS_FLAGS := -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps -debug_access+all -kdb

VCS_PLI :=
ifdef VERDI_HOME
VCS_PLI += -P $(VERDI_HOME)/share/PLI/VCS/LINUX64/novas.tab $(VERDI_HOME)/share/PLI/VCS/LINUX64/pli.a
endif

all: run

$(BUILD_DIR):
	@mkdir -p $(BUILD_DIR)

$(FILELIST): $(RTL_SRCS) $(TB_SRCS) | $(BUILD_DIR)
	@echo "$(CC_YELLOW)Generating filelist: $@$(CC_RESET)"
	@rm -f $@
	@echo "+incdir+$(abspath $(TEST_DIR))" >> $@
	@echo "+incdir+$(abspath $(TEST_DIR))/uvm" >> $@
	@for f in $(RTL_SRCS) $(TB_SRCS); do readlink -f $$f >> $@; done

vcs: $(FILELIST)
	@echo "$(CC_YELLOW)Compiling with VCS$(CC_RESET)"
	@cd $(BUILD_DIR) && vcs $(VCS_FLAGS) $(VCS_PLI) -f filelist.f -top $(TOP) -o simv \
		-l vcs.log -notice

run: vcs
	@echo "$(CC_CYAN)Running simulation (UVM_TEST=$(UVM_TEST))$(CC_RESET)"
	@mkdir -p $(BUILD_DIR)/output/result_random_on $(BUILD_DIR)/output/result_random_off
	@cd $(BUILD_DIR) && rm -f *.slock && ./simv +UVM_TESTNAME=$(UVM_TEST) $(RUN_PLUSARGS) -l sim.log && chmod -R a+rwX output

verdi: 
	@echo "$(CC_GREEN)Opening Verdi with FSDB$(CC_RESET)"
	@cd $(BUILD_DIR) && test -f $(notdir $(FSDB))
	@cd $(BUILD_DIR) && verdi -sv -ntb_opts uvm-1.2 -f filelist.f -top $(TOP) -ssf $(notdir $(FSDB))

clean:
	rm -rf $(BUILD_DIR) csrc simv.daidir vc_hdrs.h verdiLog novas* ucli.key *.log
