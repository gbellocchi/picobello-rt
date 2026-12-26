# Copyright 2025 ETH Zurich and University of Bologna.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# Author: Tim Fischer <fischeti@iis.ee.ethz.ch>

VSIM ?= vsim
VSIM_DIR = $(PB_ROOT)/target/sim/vsim

# Build directory and directory from which the simulator runs
ifeq ($(TB_DUT),tb_picobello_dse)
# One directory per scenario (select another one with VSIM_NAME)
VSIM_NAME ?= $(basename $(notdir $(FLOO_CFG)))
VSIM_BUILD = $(VSIM_DIR)/runs/$(VSIM_NAME)
VSIM_CWD = $(VSIM_BUILD)
else
VSIM_BUILD = $(VSIM_DIR)
VSIM_CWD = $(SIM_DIR)
endif
VSIM_WORK = $(VSIM_BUILD)/work

VLOG_ARGS = -work $(VSIM_WORK)
VLOG_ARGS += -suppress vlog-2583
VLOG_ARGS += -suppress vlog-13314
VLOG_ARGS += -suppress vlog-13233
VLOG_ARGS += -timescale 1ns/1ps

VSIM_FLAGS = -work $(VSIM_WORK)
VSIM_FLAGS += -suppress 3009
VSIM_FLAGS += -suppress 8386
VSIM_FLAGS += -suppress 13314
VSIM_FLAGS += -quiet
VSIM_FLAGS += -64

VSIM_FLAGS_GUI = -voptargs=+acc
VSIM_CMD_GUI = log -r /*

define add_vsim_flag
ifdef $(1)
	VSIM_FLAGS += +$(1)=$$($(1))
endif
endef

$(eval $(call add_vsim_flag,CHS_BINARY))
$(eval $(call add_vsim_flag,SN_BINARY))
$(eval $(call add_vsim_flag,BOOTMODE))
$(eval $(call add_vsim_flag,PRELMODE))

VSIM_COMPILE_DEPS = $(PB_HW_ALL)

##############################
# Design-space exploration   #
##############################

ifeq ($(TB_DUT),tb_picobello_dse)

VSIM_SRC = $(PB_ROOT)/target/sim/src

# Statistics of the testbench
VSIM_LOG = $(VSIM_BUILD)/log
$(eval $(call add_vsim_flag,VSIM_LOG))

# Access of the DPI code to the design
VSIM_FLAGS += -voptargs=+acc
VSIM_FLAGS += -voptargs=+vpi

VSIM_COMPILE_DEPS = $(CHS_HW_ALL) $(CHS_SIM_ALL) $(PB_GEN_DIR)/floo_picobello_noc_pkg.sv dse-scenario-pkg \
	$(PB_GEN_DIR)/floo_dma_reg_pkg.sv $(PB_GEN_DIR)/floo_dma_reg_top.sv
VSIM_RUN_DEPS = vsim-jobs-create

# Bender needs the generated files
$(VSIM_BUILD)/compile.tcl: | $(VSIM_COMPILE_DEPS)

# The scenario can change between two runs: always regenerate what depends on `FLOO_CFG`
$(PB_GEN_DIR)/floo_picobello_noc_pkg.sv: FORCE
FORCE:

# Registers of the traffic generators (`regtool` writes both files)
$(PB_GEN_DIR)/floo_dma_reg_pkg.sv: $(PB_GEN_DIR)/floo_dma_reg_top.sv ;
$(PB_GEN_DIR)/floo_dma_reg_top.sv: $(VSIM_SRC)/floo_dma.hjson
	@mkdir -p $(PB_GEN_DIR)
	$(REGTOOL) -r -t $(PB_GEN_DIR) $<

# DMA jobs of the traffic generators
TRAFFIC_CFG_NAME ?= $(basename $(notdir $(FLOO_CFG)))
TRAFFIC_CFG = $(VSIM_SRC)/traffic/$(TRAFFIC_CFG_NAME).yml

# Testbench parameters of the scenario
DSE_SCENARIO_SRC = $(VSIM_SRC)/traffic/$(TRAFFIC_CFG_NAME).sv
DSE_SCENARIO_PKG = $(PB_GEN_DIR)/dse_scenario_pkg.sv

JOB_NAME = traffic
JOB_DIR = $(PB_GEN_DIR)/traffic/
$(eval $(call add_vsim_flag,JOB_NAME))
$(eval $(call add_vsim_flag,JOB_DIR))

.PHONY: dse-scenario-pkg vsim-jobs-create vsim-jobs-clean

dse-scenario-pkg:
	@test -f $(DSE_SCENARIO_SRC) || { echo "Error: no DSE scenario $(DSE_SCENARIO_SRC)" \
		"(TRAFFIC_CFG_NAME=$(TRAFFIC_CFG_NAME))"; exit 1; }
	@mkdir -p $(PB_GEN_DIR)
	cp $(DSE_SCENARIO_SRC) $(DSE_SCENARIO_PKG)

vsim-jobs-create: $(TRAFFIC_CFG) vsim-jobs-clean
	@mkdir -p $(JOB_DIR)
	$(FLOO_GEN) traffic -c $(FLOO_CFG) \
		--traffic-cfg $(TRAFFIC_CFG) \
		--traffic-name $(JOB_NAME) \
		-o $(JOB_DIR)

vsim-jobs-clean:
	rm -f $(JOB_DIR)*.txt

# Waves
VCD_VIEWER ?= surfer

VSIM_WLF_NAME = $(VSIM_BUILD)/$(VSIM_NAME).wlf
VSIM_VCD_NAME = $(VSIM_BUILD)/$(VSIM_NAME).vcd
VSIM_WAVES_FILE = $(VSIM_DIR)/utils/$(TB_DUT).wave.do
VSIM_CMD_GUI = source "$(VSIM_WAVES_FILE)"; log -r /*; run -all

.PHONY: vsim-run-batch-waves vsim-view-wlf vsim-view-vcd

vsim-run-batch-waves: $(VSIM_RUN_DEPS)
	cd $(VSIM_CWD) && $(VSIM) -c $(VSIM_FLAGS) $(TB_DUT) -wlf $(VSIM_WLF_NAME) \
		-do "vcd file $(VSIM_VCD_NAME); vcd add -r /*; log -r /*; run -all; quit"

vsim-view-wlf:
	cd $(VSIM_CWD) && $(VSIM) -view $(VSIM_WLF_NAME) -do "source \"$(VSIM_WAVES_FILE)\""

vsim-view-vcd:
	cd $(VSIM_CWD) && WGPU_BACKEND=gl $(VCD_VIEWER) $(VSIM_VCD_NAME)

endif

##################
# RTL simulation #
##################

.PHONY: vsim-compile vsim-clean vsim-run

vsim-clean:
	rm -rf $(VSIM_WORK)
	rm -f $(VSIM_BUILD)/transcript
	rm -f $(VSIM_BUILD)/compile.tcl
ifeq ($(TB_DUT),tb_picobello_dse)
	rm -rf $(VSIM_BUILD)
endif

vsim-compile: $(VSIM_BUILD)/compile.tcl $(VSIM_COMPILE_DEPS)
	cd $(VSIM_CWD) && $(VSIM) -c $(VSIM_FLAGS) -do "source $<; quit"

$(VSIM_BUILD)/compile.tcl: $(BENDER_YML) $(BENDER_LOCK)
	@mkdir -p $(VSIM_BUILD) $(VSIM_LOG)
	$(BENDER) script vsim --compilation-mode common $(COMMON_TARGS) $(SIM_TARGS) --vlog-arg="$(VLOG_ARGS)"> $@
	echo 'vlog -work $(VSIM_WORK) "$(realpath $(CHS_ROOT))/target/sim/src/elfloader.cpp" -ccflags "-std=c++11"' >> $@
ifeq ($(TB_DUT),tb_picobello_dse)
	@for DPI_FILE in $(realpath $(VSIM_SRC))/dpi/*.cpp; do \
		echo "vlog -work $(VSIM_WORK) \"$$DPI_FILE\" -ccflags \"-std=c++11\"" >> $@; \
	done
endif

vsim-run: $(VSIM_RUN_DEPS)
	cd $(VSIM_CWD) && $(VSIM) $(VSIM_FLAGS) $(VSIM_FLAGS_GUI) $(TB_DUT) -do "$(VSIM_CMD_GUI)"

vsim-run-batch: $(VSIM_RUN_DEPS)
	cd $(VSIM_CWD) && $(VSIM) -c $(VSIM_FLAGS) $(TB_DUT) -do "run -all; quit"

vsim-run-batch-verify: vsim-run-batch
ifdef VERIFY_PY
	cd $(SIM_DIR) && $(VERIFY_PY) placeholder $(SN_BINARY) --no-ipc --memdump l2mem.bin --memaddr 0x70000000
endif