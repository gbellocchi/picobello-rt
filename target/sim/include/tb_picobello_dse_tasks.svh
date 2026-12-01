// Copyright 2025 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

import picobello_pkg::*;
import sim_picobello_pkg::*;
import axi_rt_reg_pkg::* ;

///////////
// Timer //
///////////

// Reset and initialize timer
task automatic dse_reset_timer(
  ref timer_cfg_t timer_cfg
);
  // Reset the timer first
  @(posedge `CLK_SIGNAL);
  timer_cfg.write_counter_i = 1'b0;
  timer_cfg.counter_value_i = 32'b0;
  timer_cfg.reset_count_i = 1'b1;
  timer_cfg.enable_count_i = 1'b0;
  timer_cfg.compare_value_i = 32'b0;

  // Release reset and initialize to known state
  @(posedge `CLK_SIGNAL);
  timer_cfg.write_counter_i = 1'b0;
  timer_cfg.counter_value_i = 32'b0;
  timer_cfg.reset_count_i = 1'b0;
  timer_cfg.enable_count_i = 1'b0;
  timer_cfg.compare_value_i = 32'b0;
endtask

// Start timer
task automatic dse_start_timer(
  ref timer_cfg_t timer_cfg
);
  @(posedge `CLK_SIGNAL);
  timer_cfg.write_counter_i = 1'b0;
  timer_cfg.counter_value_i = 32'b0;
  timer_cfg.reset_count_i = 1'b0;
  timer_cfg.enable_count_i = 1'b1;
  timer_cfg.compare_value_i = 32'b0;
endtask

// Stop timer
task automatic dse_stop_timer(
  ref timer_cfg_t timer_cfg
);
  @(posedge `CLK_SIGNAL);
  timer_cfg.write_counter_i = 1'b0;
  timer_cfg.counter_value_i = 32'b0;
  timer_cfg.reset_count_i = 1'b0;
  timer_cfg.enable_count_i = 1'b0;
  timer_cfg.compare_value_i = 32'b0;
endtask

/////////////////////
// AXI4 Read/Write //
/////////////////////

// Write to Picobello through the AXI4 host interface
task automatic dse_write(
  input axi_host_addr_t write_addr,
  input axi_host_data_t write_data,
  input axi_host_strb_t write_strb,
  output axi_host_rsp_t write_rsp
);
  // 32-bit access on the 64-bit host port: the address selects the byte lanes
  int unsigned lane;
  lane = (write_addr[2]) ? 4 : 0;
  // AW channel
  tb_axi_host_req.aw.id = '0;
  tb_axi_host_req.aw.addr = write_addr;
  tb_axi_host_req.aw.len = '0;
  tb_axi_host_req.aw.size = 3'd2;
  tb_axi_host_req.aw.burst = axi_pkg::BURST_INCR;
  tb_axi_host_req.aw.lock = 1'b0;
  tb_axi_host_req.aw.cache = '0;
  tb_axi_host_req.aw.prot = '0;
  tb_axi_host_req.aw.qos = '0;
  tb_axi_host_req.aw.region = '0;
  tb_axi_host_req.aw.atop = axi_pkg::ATOP_NONE;
  tb_axi_host_req.aw.user = '0;
  tb_axi_host_req.aw_valid = 1'b1;
  `wait_for(tb_axi_host_rsp.aw_ready)
  tb_axi_host_req.aw_valid = 1'b0;
  // W channel
  tb_axi_host_req.w.data = write_data << (8 * lane);
  tb_axi_host_req.w.strb = write_strb << lane;
  tb_axi_host_req.w.last = 1'b1;
  tb_axi_host_req.w.user = '0;
  tb_axi_host_req.w_valid = 1'b1;
  `wait_for(tb_axi_host_rsp.w_ready)
  tb_axi_host_req.w_valid = 1'b0;
  // B channel
  tb_axi_host_req.b_ready = 1'b1;
  `wait_for(tb_axi_host_rsp.b_valid)
  write_rsp = tb_axi_host_rsp.b.resp;
  tb_axi_host_req.b_ready = 1'b0;
`ifdef VERBOSE
  $display ("[%0tns] dse_write - Write 0x%h to address location 0x%h", $time, write_data, write_addr);
`endif
endtask

// Read from Picobello through the AXI4 host interface
task automatic dse_read(
  input axi_host_addr_t read_addr,
  output axi_host_data_t read_data,
  output axi_host_rsp_t read_rsp
);
  // 32-bit access on the 64-bit host port: the address selects the byte lanes
  int unsigned lane;
  lane = (read_addr[2]) ? 4 : 0;
  // AR channel
  tb_axi_host_req.ar.id = '0;
  tb_axi_host_req.ar.addr = read_addr;
  tb_axi_host_req.ar.len = '0;
  tb_axi_host_req.ar.size = 3'd2;
  tb_axi_host_req.ar.burst = axi_pkg::BURST_INCR;
  tb_axi_host_req.ar.lock = 1'b0;
  tb_axi_host_req.ar.cache = '0;
  tb_axi_host_req.ar.prot = '0;
  tb_axi_host_req.ar.qos = '0;
  tb_axi_host_req.ar.region = '0;
  tb_axi_host_req.ar.user = '0;
  tb_axi_host_req.ar_valid = 1'b1;
  `wait_for(tb_axi_host_rsp.ar_ready)
  tb_axi_host_req.ar_valid = 1'b0;
  // R channel
  tb_axi_host_req.r_ready = 1'b1;
  `wait_for(tb_axi_host_rsp.r_valid)
  read_data = (tb_axi_host_rsp.r.data >> (8 * lane)) & 32'hFFFF_FFFF;
  read_rsp = tb_axi_host_rsp.r.resp;
  tb_axi_host_req.r_ready = 1'b0;
`ifdef VERBOSE
  $display ("[%0tns] dse_read - Read 0x%h from address location 0x%h", $time, read_data, read_addr);
`endif
endtask

////////////////
// BW monitor //
////////////////

// Reset and initialize BW monitor
task automatic dse_reset_bw_monitor(
  ref sim_picobello_pkg::bw_monitor_cfg_t bw_monitor [picobello_pkg::NumClusters-1:0],
  input int cl_idx
);
  bw_monitor[cl_idx].rst_r_cnt = 1'b1;
  bw_monitor[cl_idx].rst_w_cnt = 1'b1;
  @(posedge `CLK_SIGNAL);
  bw_monitor[cl_idx].rst_r_cnt = 1'b0;
  bw_monitor[cl_idx].rst_w_cnt = 1'b0;
  @(posedge `CLK_SIGNAL);
endtask

// Start BW monitor on read channels
task automatic dse_start_bw_r_monitor(
  ref sim_picobello_pkg::bw_monitor_cfg_t bw_monitor [picobello_pkg::NumClusters-1:0],
  input int cl_idx
);
  bw_monitor[cl_idx].en_r_cnt = 1'b1;
  bw_monitor[cl_idx].rst_r_cnt = 1'b0;
endtask

// Start BW monitor on write channels
task automatic dse_start_bw_w_monitor(
  ref sim_picobello_pkg::bw_monitor_cfg_t bw_monitor [picobello_pkg::NumClusters-1:0],
  input int cl_idx
);
  bw_monitor[cl_idx].en_w_cnt = 1'b1;
  bw_monitor[cl_idx].rst_w_cnt = 1'b0;
endtask

// Stop BW monitor on read channels
task automatic dse_stop_bw_r_monitor(
  ref sim_picobello_pkg::bw_monitor_cfg_t bw_monitor [picobello_pkg::NumClusters-1:0],
  input int cl_idx
);
  bw_monitor[cl_idx].en_r_cnt = 1'b0;
  bw_monitor[cl_idx].rst_r_cnt = 1'b0;
endtask

// Stop BW monitor on write channels
task automatic dse_stop_bw_w_monitor(
  ref sim_picobello_pkg::bw_monitor_cfg_t bw_monitor [picobello_pkg::NumClusters-1:0],
  input int cl_idx
);
  bw_monitor[cl_idx].en_w_cnt = 1'b0;
  bw_monitor[cl_idx].rst_w_cnt = 1'b0;
endtask

//////////////////////////////////////
// Injection regulation (AXI-REALM) //
//////////////////////////////////////

// Check that the AXI-REALM configuration is valid
task automatic dse_realm_check_cfg(
  input realm_cfg_t tb_realm_cfg
);
  // Check that the address region ID is consistent
  assert (tb_realm_cfg.sbr_addr_reg_id < NumReg) else
    $fatal(1, "Address region ID %0d is not supported! A maximum of %0d regions are supported.", tb_realm_cfg.sbr_addr_reg_id, axi_rt_reg_pkg::NumReg);

  // Check that the manager ID is consistent
  assert (tb_realm_cfg.mgr_id < NumMrg) else
    $fatal(1, "RT manager ID %0d is not supported! A maximum of %0d RT managers are supported.", tb_realm_cfg.mgr_id, axi_rt_reg_pkg::NumMrg);
endtask

// Configure AXI-REALM guard register
task automatic dse_realm_guard_init(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_read_data, int_write_data;
  axi_host_rsp_t int_rsp;

  // Special guard register
  localparam axi_host_addr_t guard_addr_auth = ('1 << 2);
  int excl_w, excl_r, valid;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // Configure guard register and claim ID
  // Bit 0 = 1: enables write exclusion (excl_w)
  // Bit 1 = 1: enables read exclusion (excl_r)
  // Bit 2 = 1: sets the valid bit (valid)
  int_addr       = tb_realm_cfg.regfile_addr_base + guard_addr_auth[(axi_rt_reg_pkg::BlockAw+1)-1:0];

  excl_w = 0;
  excl_r = 0;
  valid  = 1;
  int_write_data = (excl_w << 0) | (excl_r << 1) | (valid << 2);
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // Read guard register
  // Note: ID is not readable at present
  int_addr       = tb_realm_cfg.regfile_addr_base + guard_addr_auth[(axi_rt_reg_pkg::BlockAw+1)-1:0];
  dse_read(int_addr, int_read_data, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
`ifdef VERBOSE
  $display ("[%0tns] dse_realm_guard_init - Guard ID: 0x%h", $time, int_read_data);
`endif
endtask

// Configure AXI-REALM address region
task automatic dse_realm_set_addr_reg(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_write_data;
  axi_host_rsp_t int_rsp;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // Start address sub low (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_START_ADDR_SUB_LOW_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_START_ADDR_SUB_LOW_1_OFFSET - AXI_RT_START_ADDR_SUB_LOW_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.start_addr_sub_low[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // Start address sub high (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_START_ADDR_SUB_HIGH_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_START_ADDR_SUB_HIGH_1_OFFSET - AXI_RT_START_ADDR_SUB_HIGH_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.start_addr_sub_high[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // End address sub low (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_END_ADDR_SUB_LOW_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_END_ADDR_SUB_LOW_1_OFFSET - AXI_RT_END_ADDR_SUB_LOW_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.end_addr_sub_low[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // End address sub high (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_END_ADDR_SUB_HIGH_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_END_ADDR_SUB_HIGH_1_OFFSET - AXI_RT_END_ADDR_SUB_HIGH_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.end_addr_sub_high[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
endtask

// Configure AXI-REALM period-budget QoS service
task automatic dse_realm_set_period_budget(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_write_data;
  axi_host_rsp_t int_rsp;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // Read budget (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_READ_BUDGET_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_READ_BUDGET_1_OFFSET - AXI_RT_READ_BUDGET_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.read_budget[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // Write budget (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_WRITE_BUDGET_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_WRITE_BUDGET_1_OFFSET - AXI_RT_WRITE_BUDGET_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.write_budget[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // Read period (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_READ_PERIOD_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_READ_PERIOD_1_OFFSET - AXI_RT_READ_PERIOD_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.read_period[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // Write period (32b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_WRITE_PERIOD_0_OFFSET + (tb_realm_cfg.mgr_id * axi_rt_reg_pkg::NumSub + tb_realm_cfg.sbr_addr_reg_id) * (AXI_RT_WRITE_PERIOD_1_OFFSET - AXI_RT_WRITE_PERIOD_0_OFFSET);
  int_write_data = tb_realm_cfg.regfile_cfg.write_period[tb_realm_cfg.sbr_addr_reg_id] & 32'hFFFF_FFFF;
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
endtask

// Configure AXI-REALM burst splitter
task automatic dse_realm_set_burst_length(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_read_data, int_write_data;
  axi_host_rsp_t int_rsp;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // Each AXI-REALM unit has a single manager (one traffic generator per NoC plane): its
  // len_limit value is the 8-bit field [7:0] of the un-suffixed AXI_RT_LEN_LIMIT register
  // (8 bits, since AXI4 bursts are up to 256 beats long).
  int_addr = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_LEN_LIMIT_OFFSET;

  // Read-modify-write the len_limit field, preserving the rest of the register
  dse_read(int_addr, int_read_data, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
  int_write_data = (int_read_data & ~32'hFF) |
                   (tb_realm_cfg.regfile_cfg.len_limit[tb_realm_cfg.mgr_id] & 32'hFF);
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
endtask

// Enable IMTU mode
task automatic dse_realm_enable_imtu(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_read_data, int_write_data;
  axi_host_rsp_t int_rsp;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // IMTU enable (1b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_IMTU_ENABLE_OFFSET;
  dse_read(int_addr, int_read_data, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
  int_write_data = (int_read_data & ~(1'b1 << tb_realm_cfg.mgr_id)) |
                   ((tb_realm_cfg.regfile_cfg.imtu_enable[tb_realm_cfg.mgr_id] & 1'b1) << tb_realm_cfg.mgr_id);
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
endtask

// Abort IMTU mode
task automatic dse_realm_abort_imtu(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_read_data, int_write_data;
  axi_host_rsp_t int_rsp;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // IMTU abort (1b)
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_IMTU_ABORT_OFFSET;
  dse_read(int_addr, int_read_data, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
  int_write_data = (int_read_data & ~(1'b1 << tb_realm_cfg.mgr_id)) |
                   ((tb_realm_cfg.regfile_cfg.imtu_abort[tb_realm_cfg.mgr_id] & 1'b1) << tb_realm_cfg.mgr_id);
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

endtask

// Enable AXI-REALM regulation (rt_enable)
task automatic dse_realm_enable_rt(
  input realm_cfg_t tb_realm_cfg
);
  axi_host_addr_t int_addr;
  axi_host_data_t int_read_data, int_write_data;
  axi_host_rsp_t int_rsp;

  // Check that the AXI-REALM configuration is valid
  dse_realm_check_cfg(tb_realm_cfg);

  // rt_enable register address
  int_addr       = tb_realm_cfg.regfile_addr_base + axi_rt_reg_pkg::AXI_RT_RT_ENABLE_OFFSET;

  // Read old enable register value to preserve other manager entries
  dse_read(int_addr, int_read_data, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);

  // Preserve the entries of the other managers: clear the enable bit of this manager
  // with a mask, then set it to the new value and write back.
  int_write_data = (int_read_data & ~(1'b1 << tb_realm_cfg.mgr_id)) |
                   ((tb_realm_cfg.regfile_cfg.rt_enable[tb_realm_cfg.mgr_id] & 1'b1) << tb_realm_cfg.mgr_id);
  dse_write(int_addr, int_write_data, 8'hf, int_rsp);
  assert(int_rsp == axi_pkg::RESP_OKAY);
endtask
