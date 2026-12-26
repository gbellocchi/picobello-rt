// Copyright 2025 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

`include "axi/typedef.svh"

package sim_picobello_pkg;

  import floo_pkg::*;

  /////////
  // NoC //
  /////////

  // Router FIFO depths of the traffic generator and memory tiles
  localparam int unsigned RouterInFifoDepth = 32;
  localparam int unsigned RouterOutFifoDepth = 32;

  ////////////////////////////
  // Traffic Generator Tile //
  ////////////////////////////

  // One traffic generator (DMA test node) per NoC plane, as a Snitch cluster has one DMA on the
  // wide plane and one narrow interface.

  // Number of NoC planes (narrow, wide)
  localparam int unsigned NumNoCPlanes = 2;

  // Indices of NoC planes
  localparam int unsigned IdxNoCPlaneWide = 0;
  localparam int unsigned IdxNoCPlaneNarrow = 1;

  // Address map of the tile
  localparam int unsigned TrafficGenAddrSpaceDim = 32'h0000_2000;
  // AXI-REALM register file offset
  localparam int unsigned TrafficGenRealmRegOffset = 32'h0000_0000;
  localparam int unsigned TrafficGenRealmRegDim = 32'h0000_1000;
  // Traffic generator control register file (start, done) offset
  localparam int unsigned TrafficGenCtrlRegOffset =
      TrafficGenRealmRegOffset + TrafficGenRealmRegDim;
  localparam int unsigned TrafficGenCtrlRegDim = 32'h0000_0100;

  // AXI4 narrow configuration of the traffic generators (traffic generator => AXI-REALM => NI)
  localparam axi_cfg_t AxiCfgNTrafficGen = '{
      AddrWidth: floo_picobello_noc_pkg::AxiCfgN.AddrWidth,
      DataWidth: floo_picobello_noc_pkg::AxiCfgN.DataWidth,
      UserWidth: floo_picobello_noc_pkg::AxiCfgN.UserWidth,
      InIdWidth: floo_picobello_noc_pkg::AxiCfgN.InIdWidth,
      OutIdWidth: floo_picobello_noc_pkg::AxiCfgN.InIdWidth
  };

  typedef logic [AxiCfgNTrafficGen.AddrWidth-1:0] axi_narrow_traffic_gen_addr_t;
  typedef logic [AxiCfgNTrafficGen.DataWidth-1:0] axi_narrow_traffic_gen_data_t;
  typedef logic [AxiCfgNTrafficGen.DataWidth/8-1:0] axi_narrow_traffic_gen_strb_t;
  typedef logic [AxiCfgNTrafficGen.OutIdWidth-1:0] axi_narrow_traffic_gen_id_t;
  typedef logic [AxiCfgNTrafficGen.UserWidth-1:0] axi_narrow_traffic_gen_user_t;
  `AXI_TYPEDEF_ALL_CT(axi_narrow_traffic_gen, axi_narrow_traffic_gen_req_t,
                      axi_narrow_traffic_gen_rsp_t, axi_narrow_traffic_gen_addr_t,
                      axi_narrow_traffic_gen_id_t, axi_narrow_traffic_gen_data_t,
                      axi_narrow_traffic_gen_strb_t, axi_narrow_traffic_gen_user_t)

  // AXI4 wide configuration of the traffic generators (traffic generator => AXI-REALM => NI)
  localparam axi_cfg_t AxiCfgWTrafficGen = '{
      AddrWidth: floo_picobello_noc_pkg::AxiCfgW.AddrWidth,
      DataWidth: floo_picobello_noc_pkg::AxiCfgW.DataWidth,
      UserWidth: floo_picobello_noc_pkg::AxiCfgW.UserWidth,
      InIdWidth: floo_picobello_noc_pkg::AxiCfgW.InIdWidth,
      OutIdWidth: floo_picobello_noc_pkg::AxiCfgW.InIdWidth
  };

  typedef logic [AxiCfgWTrafficGen.AddrWidth-1:0] axi_wide_traffic_gen_addr_t;
  typedef logic [AxiCfgWTrafficGen.DataWidth-1:0] axi_wide_traffic_gen_data_t;
  typedef logic [AxiCfgWTrafficGen.DataWidth/8-1:0] axi_wide_traffic_gen_strb_t;
  typedef logic [AxiCfgWTrafficGen.OutIdWidth-1:0] axi_wide_traffic_gen_id_t;
  typedef logic [AxiCfgWTrafficGen.UserWidth-1:0] axi_wide_traffic_gen_user_t;
  `AXI_TYPEDEF_ALL_CT(axi_wide_traffic_gen, axi_wide_traffic_gen_req_t, axi_wide_traffic_gen_rsp_t,
                      axi_wide_traffic_gen_addr_t, axi_wide_traffic_gen_id_t,
                      axi_wide_traffic_gen_data_t, axi_wide_traffic_gen_strb_t,
                      axi_wide_traffic_gen_user_t)

  /////////////////
  // Memory Tile //
  /////////////////

  // The DSE top passes these to `mem_tile`, whose defaults are those of the full SoC.

  // NI configuration
  localparam chimney_cfg_t ChimneyL2Cfg = '{
      EnSbrPort: 1'b1,  // Further customized within memory tile
      EnMgrPort: 1'b1,  // Further customized within memory tile
      MaxTxns: 32,  // Max outstanding transactions handled by meta buffer
      MaxUniqueIds: 1,  // Max unique non-atomic IDs handled by meta buffer (1 with atomics)
      MaxTxnsPerId: 4,  // Used by RoB
      BRoBType: NoRoB,
      BRoBSize: 0,
      RRoBType: NoRoB,
      RRoBSize: 0,
      CutAx: 1'b0,
      CutRsp: 1'b0
  };

  // AXI delay parameters (only the AW, W and AR channels can be delayed)
  localparam int unsigned MemRttInputExpected = 0;  // [Ck] AW, W, AR channels
  localparam int unsigned MemRttBase = 4;  // [Ck] Baseline memory round-trip time (calculated @NI)
  localparam int unsigned MemDelayOverhead = 0;  // [Ck] AXI delay overhead
  // [Ck] AW, W, AR channels
  localparam int unsigned MemDelayInput = (MemRttInputExpected > MemRttBase + MemDelayOverhead) ?
      (MemRttInputExpected - MemRttBase - MemDelayOverhead) : 0;

  // Max number of outstanding transactions
  // This should be larger than round-trip latency from converter to SRAM (approx 2Ck)
  localparam int unsigned ObiMaxTxns = (MemRttInputExpected > 32) ? MemRttInputExpected : 32;

  ////////////////////////
  // Experimental Setup //
  ////////////////////////

  // TB timing
  localparam time ClkPeriod = 10ns;  // Clock period
  parameter time ApplTime = 100ps;  // Delay value assignment
  parameter time TestTime = 500ps;  // Delay transaction start

  // Cluster index of the cluster tile
  function automatic int unsigned cl_idx(floo_picobello_noc_pkg::sam_idx_e sam_idx);
    return int'(sam_idx) - int'(floo_picobello_noc_pkg::ClusterX0Y0SamIdx);
  endfunction

  typedef struct {
    // Setup parameters
    int unsigned id_test;  // Test ID
    // SoC parameters
    int unsigned n_cl_critical;  // Number of critical task clusters
    int unsigned n_cl_interf;  // Number of interferer clusters
    // NoC parameters
    int unsigned router_fifo_in_depth;  // Router input FIFO depth
    int unsigned router_fifo_out_depth;  // Router output FIFO depth
    int unsigned ni_max_outstanding_txns;  // Network interface max outstanding transactions
    int unsigned ni_max_unique_ids;  // Network interface max unique IDs
    // Results
    int unsigned t_exec_time_ck[3];  // Execution time [clock cycles]: total, critical, interferer
  } experimental_stats_t;

  ///////////
  // Timer //
  ///////////

  // Timer counter (testbench timer of the DSE simulation)
  typedef struct packed {
    logic        write_counter_i;  // [Input] Counter overwrite control
    logic [31:0] counter_value_i;  // [Input] Counter value to set
    logic        reset_count_i;    // [Input] Counter reset control
    logic        enable_count_i;   // [Input] Counter enable control - to increase the counter value
    logic [31:0] compare_value_i;  // [Input] Comparator value - to compare with the counter value
  } timer_cfg_t;

  // Timer value
  typedef struct packed {
    logic [31:0] t0;
    logic [31:0] t1;
  } timer_val_t;

  /////////////////////
  // AXI BW Monitors //
  /////////////////////

  // AXI BW monitor configuration struct
  typedef struct packed {
    // Read channel
    logic en_r_cnt;
    logic rst_r_cnt;
    // Write channel
    logic en_w_cnt;
    logic rst_w_cnt;
  } bw_monitor_cfg_t;

  typedef struct {
    // Read channel
    int unsigned r_burst_t0[$];
    int unsigned r_burst_t1[$];
    int unsigned r_burst_n_beats[$];
    int unsigned r_burst_dw[$];
    real         r_latency_val[$];
    real         r_latency_mean;
    real         r_latency_stddev;
    real         r_bw_t[$];
    real         r_bw_val[$];
    real         r_bw_mean;
    real         r_bw_stddev;
    real         r_util_val[$];
    real         r_util_mean;
    real         r_util_stddev;
    // Write channel
    int unsigned w_burst_t0[$];
    int unsigned w_burst_t1[$];
    int unsigned w_burst_n_beats[$];
    int unsigned w_burst_dw[$];
    real         w_latency_val[$];
    real         w_latency_mean;
    real         w_latency_stddev;
    real         w_bw_t[$];
    real         w_bw_val[$];
    real         w_bw_mean;
    real         w_bw_stddev;
    real         w_util_val[$];
    real         w_util_mean;
    real         w_util_stddev;
  } bw_monitor_stats_t;

  ///////////////
  // AXI-REALM //
  ///////////////

  // AXI-REALM configuration struct
  typedef struct packed {
    // Register file base address
    picobello_pkg::axi_host_addr_t  regfile_addr_base;
    // Manager ID
    int                             mgr_id;
    // Subordinate address region ID
    int                             sbr_addr_reg_id;
    // Configuration registers
    axi_rt_reg_pkg::axi_rt_reg2hw_t regfile_cfg;
  } realm_cfg_t;

endpackage
