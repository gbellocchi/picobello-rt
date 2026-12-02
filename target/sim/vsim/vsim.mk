# Copyright 2025 ETH Zurich and University of Bologna.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# Author: Tim Fischer <fischeti@iis.ee.ethz.ch>
# Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

VSIM ?= vsim
VSIM_SRC = $(PB_ROOT)/target/sim/src
VSIM_DIR = $(PB_ROOT)/target/sim/vsim

VSIM_NAME ?= $(basename $(notdir $(FLOO_CFG)))
VSIM_RUN = $(VSIM_DIR)/runs/$(VSIM_NAME)

VSIM_WORK = $(VSIM_RUN)/work
VSIM_LOG = $(VSIM_RUN)/log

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
VSIM_FLAGS += -voptargs=+acc
VSIM_FLAGS += -voptargs=+vpi

VSIM_FLAGS_GUI = -voptargs=+acc

VCD_VIEWER = surfer

VSIM_WLF_NAME = $(VSIM_RUN)/$(VSIM_NAME).wlf
VSIM_VCD_NAME = $(VSIM_RUN)/$(VSIM_NAME).vcd
VCD_COMMON_CMD = vcd file $(VSIM_VCD_NAME); vcd add -r /*;
VSIM_COMMON_CMD = log -r /*; run -a;
VSIM_WAVES_FILE = $(VSIM_DIR)/utils/$(TB_DUT).wave.do
VSIM_WAVES_CMD = $(if $(wildcard $(VSIM_WAVES_FILE)),source "$(VSIM_WAVES_FILE)";)

define add_vsim_flag
ifdef $(1)
	VSIM_FLAGS += +$(1)=$$($(1))
endif
endef

$(eval $(call add_vsim_flag,CHS_BINARY))
$(eval $(call add_vsim_flag,SN_BINARY))
$(eval $(call add_vsim_flag,BOOTMODE))
$(eval $(call add_vsim_flag,PRELMODE))
$(eval $(call add_vsim_flag,VSIM_LOG))

######################
# Traffic Generation #
######################

TRAFFIC_GEN = $(FLOO_ROOT)/util/gen_jobs.py
TRAFFIC_TB = import_traffic_cfg

TRAFFIC_CFG_NAME ?= $(basename $(notdir $(FLOO_CFG)))
TRAFFIC_CFG = $(VSIM_SRC)/traffic/$(TRAFFIC_CFG_NAME).yml

JOB_NAME = traffic
JOB_DIR = $(PB_GEN_DIR)/traffic/
$(eval $(call add_vsim_flag,JOB_NAME))
$(eval $(call add_vsim_flag,JOB_DIR))

# DSE testbench parameters
DSE_SCENARIO_SRC = $(VSIM_SRC)/traffic/$(TRAFFIC_CFG_NAME).sv
DSE_SCENARIO_PKG = $(PB_GEN_DIR)/dse_scenario_pkg.sv

# Only the DSE flow compiles the DSE testbench, its tiles, and the scenario package
ifeq ($(TB_DUT),tb_picobello_dse)
SIM_TARGS += -t dse
VSIM_COMPILE_DEPS += dse-scenario-pkg
# Regenerate what depends on `FLOO_CFG`
$(PB_GEN_DIR)/floo_picobello_noc_pkg.sv: FORCE
VSIM_RUN_DEPS += vsim-jobs-create
endif

FORCE:

.PHONY: dse-scenario-pkg vsim-jobs-create vsim-jobs-clean

dse-scenario-pkg:
	@test -f $(DSE_SCENARIO_SRC) || { echo "Error: no DSE scenario $(DSE_SCENARIO_SRC)" \
		"(TRAFFIC_CFG_NAME=$(TRAFFIC_CFG_NAME))"; exit 1; }
	@mkdir -p $(PB_GEN_DIR)
	cp $(DSE_SCENARIO_SRC) $(DSE_SCENARIO_PKG)

vsim-jobs-create: $(TRAFFIC_CFG) $(TRAFFIC_GEN) vsim-jobs-clean
	@mkdir -p $(JOB_DIR)
	$(BASE_PYTHON) $(TRAFFIC_GEN) \
		--out_dir $(JOB_DIR) \
		--tb $(TRAFFIC_TB) \
		--traffic_cfg $(TRAFFIC_CFG) \
		--floonoc_cfg $(FLOO_CFG)

vsim-jobs-clean:
	rm -f $(JOB_DIR)*.txt

##################
# RTL simulation #
##################

.PHONY: vsim-clean vsim-compile vsim-run-create vsim-run vsim-run-batch vsim-run-batch-waves
.PHONY: vsim-view-wlf vsim-view-vcd

vsim-clean:
	rm -rf $(VSIM_RUN)

vsim-compile: $(VSIM_RUN)/compile.tcl $(PB_HW_ALL)
	cd $(VSIM_RUN) && $(VSIM) -c $(VSIM_FLAGS) -do "source $<; quit"

# Create the run directory of the scenario (select another one with VSIM_NAME)
vsim-run-create:
	@mkdir -p $(VSIM_LOG)

$(VSIM_RUN)/compile.tcl: vsim-run-create $(BENDER_YML) $(BENDER_LOCK) \
		$(PB_GEN_DIR)/floo_picobello_noc_pkg.sv $(VSIM_COMPILE_DEPS)
	$(BENDER) script vsim --compilation-mode common $(COMMON_TARGS) $(SIM_TARGS) --vlog-arg="$(VLOG_ARGS)"> $@
	echo 'vlog -work $(VSIM_WORK) "$(realpath $(CHS_ROOT))/target/sim/src/elfloader.cpp" -ccflags "-std=c++11"' >> $@
	@for DPI_FILE in $(realpath $(VSIM_SRC))/dpi/*.cpp; do \
		echo "vlog -work $(VSIM_WORK) \"$$DPI_FILE\" -ccflags \"-std=c++11\"" >> $@; \
	done

vsim-run: $(VSIM_RUN_DEPS)
	cd $(VSIM_RUN) && $(VSIM) $(VSIM_FLAGS) $(VSIM_FLAGS_GUI) $(TB_DUT) -do "$(VSIM_WAVES_CMD) $(VSIM_COMMON_CMD)" &>/dev/null

vsim-run-batch: $(VSIM_RUN_DEPS)
	cd $(VSIM_RUN) && $(VSIM) -c $(VSIM_FLAGS) $(TB_DUT) -do "run -a; quit"

vsim-run-batch-waves: $(VSIM_RUN_DEPS)
	cd $(VSIM_RUN) && $(VSIM) -c $(VSIM_FLAGS) $(TB_DUT) -wlf $(VSIM_WLF_NAME) -do "$(VCD_COMMON_CMD) $(VSIM_COMMON_CMD) quit"

vsim-view-wlf:
	cd $(VSIM_RUN) && $(VSIM) -view $(VSIM_WLF_NAME) -do "$(VSIM_WAVES_CMD)" &>/dev/null

vsim-view-vcd:
	cd $(VSIM_RUN) && WGPU_BACKEND=gl $(VCD_VIEWER) $(VSIM_VCD_NAME) &>/dev/null
