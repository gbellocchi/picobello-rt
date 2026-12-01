// Copyright 2025 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

// Clock used by the testbench macros and tasks
`define CLK_SIGNAL clk

// Traffic flow setup
`define INTRA_FLOW_1H_ENDPOINT
// `define INTER_FLOW_1H_ENDPOINT
// `define INTER_FLOW_1H
// `define INTER_FLOW_2H
// `define INTER_FLOW_4H
// `define INTER_FLOW_8H

module tb_picobello_dse
  import picobello_pkg::*;
  import sim_picobello_pkg::*;
  import floo_pkg::*;
  import floo_picobello_noc_pkg::*;
();

  ///////////////////
  // TB parameters //
  ///////////////////

  // Wait time between testbench phases [clock cycles], not tied to hardware functionality
  localparam int unsigned TbWaitCycles = 5;

  // Experimental results
  localparam bit PrintResults          = 1'b1; // Print the results of every test
  localparam bit SaveExperimentGeneral = 1'b1; // Save the setup and execution times to file
  localparam bit SaveExperimentStats   = 1'b1; // Save the BW monitor statistics to file
  localparam bit SaveBurstTimestamps   = 1'b1; // Save the burst timestamps to file

  ////////////////
  // TB signals //
  ////////////////

  // Clock and reset
  logic clk;
  logic rst_n;

  // Host AXI4 port
  picobello_pkg::axi_host_req_t tb_axi_host_req;
  picobello_pkg::axi_host_rsp_t tb_axi_host_rsp;

  // AXI-REALM configuration
  sim_picobello_pkg::realm_cfg_t tb_realm_cfg;

  // Timer
  sim_picobello_pkg::timer_cfg_t tb_timer_cfg; // Timer configuration
  sim_picobello_pkg::timer_val_t t_total; // Total execution time [clock cycles]
  sim_picobello_pkg::timer_val_t t_critical; // Critical task execution time [clock cycles]
  sim_picobello_pkg::timer_val_t t_interferer; // Interferer execution time [clock cycles]
  logic [31:0] tb_timer_cnt_value; // Timer output counter value - Experiment latency

  // BW monitoring
  floo_picobello_noc_pkg::axi_wide_in_req_t bw_noc_ni_wide_req [picobello_pkg::NumClusters-1:0];
  floo_picobello_noc_pkg::axi_wide_in_rsp_t bw_noc_ni_wide_rsp [picobello_pkg::NumClusters-1:0];
  sim_picobello_pkg::bw_monitor_cfg_t bw_noc_ni_wide_cfg [picobello_pkg::NumClusters-1:0];
  sim_picobello_pkg::bw_monitor_stats_t bw_noc_ni_wide_stats [picobello_pkg::NumClusters-1:0];

  floo_picobello_noc_pkg::axi_narrow_in_req_t bw_noc_ni_narrow_req [picobello_pkg::NumClusters-1:0];
  floo_picobello_noc_pkg::axi_narrow_in_rsp_t bw_noc_ni_narrow_rsp [picobello_pkg::NumClusters-1:0];
  sim_picobello_pkg::bw_monitor_cfg_t bw_noc_ni_narrow_cfg [picobello_pkg::NumClusters-1:0];
  sim_picobello_pkg::bw_monitor_stats_t bw_noc_ni_narrow_stats [picobello_pkg::NumClusters-1:0];

  // Experimental statistics
  sim_picobello_pkg::experimental_stats_t experimental_stats;

  // Cluster peripheral address map
  axi_host_addr_t cluster_rt_addr_offset = 32'h0000_0000; // AXI-REALM register file offset

  // File IO
  int fileDescriptor;
  string filePath;
  string fileDir;

  /////////////////////////
  // TB macros and tasks //
  /////////////////////////

  `include "tb_picobello_sim_macros.svh"
  `include "tb_picobello_dse_tasks.svh"

  /////////////////////
  // Traffic Streams //
  /////////////////////

  // Set order and time displacement between critical and interferer groups.
  // -- CriticalFirst=1: critical clusters start first; 0: interferers start first.
  // -- InterGroupDelay: clock cycles inserted between the first and second group launch.
  localparam bit          CriticalFirst       = 1'b1;
  localparam int unsigned InterGroupDelay     = 0;

  // AXI-REALM features
  localparam bit CriticalBudgetPeriodActive   = 1'b0;
  localparam bit InterfBudgetPeriodActive     = 1'b1;

  // ------------------------------------------------------------- //
  // Intra-flow setup
  `ifdef INTRA_FLOW_1H_ENDPOINT
    // Critical flow
    localparam int unsigned NumClustersActive = 1;
    localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX0Y0SamIdx};
    localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

    // Burst length for critical tasks
    int CriticalBurstLengthMin = 32'd1; // single beat
    int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

    // Budget for critical tasks
    int CriticalBudgetMin = 32'd16384; // 16 kB = 64 bursts @FL-BE=16Beats
    int CriticalBudgetMax = 32'd16384; // 16 kB = 64 bursts @FL-BE=16Beats

    // Period for critical tasks
    int CriticalPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
    int CriticalPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats

    // Interferer flow
    localparam int unsigned NumClustersInterf = 1;
    localparam int unsigned NumClustersInterfActive = 0;
    localparam int unsigned IdTestClInterf[NumClustersInterf] = '{ClusterX0Y0SamIdx};
    localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{L2Spm0SamIdx}; // Memory tiles of the AXI-REALM address regions

    // Burst length for interferer tasks
    int InterfBurstLengthMin = 32'd1; // single beat
    int InterfBurstLengthMax = 32'd1; // single beat

    // Budget for interferer tasks
    int InterfBudgetMin = 32'd16384; // 16 kB
    int InterfBudgetMax = 32'd16384; // 16 kB

    // Period for interferer tasks
    int InterfPeriodMin = 32'd0; // 0 Ck
    int InterfPeriodMax = 32'd0; // 0 Ck
  `endif
  // ------------------------------------------------------------- //
  // Inter-flow setup - 1 hop (interference at endpoint only, so 1 task per memory router port)
  `ifdef INTER_FLOW_1H_ENDPOINT
    // Critical flow
    localparam int unsigned NumClustersActive = 1;
    localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX0Y0SamIdx};
    localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

    // Burst length for critical tasks
    int CriticalBurstLengthMin = 32'd256; // max allowed by AXI4
    int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

    // Budget for critical tasks
    int CriticalBudgetMin = 32'd16384; // 16 kB
    int CriticalBudgetMax = 32'd16384; // 16 kB

    // Period for critical tasks
    int CriticalPeriodMin = 32'd0; // 0 Ck
    int CriticalPeriodMax = 32'd0; // 0 Ck

    // Interferer flow
    localparam int unsigned NumClustersInterf = 3;
    localparam int unsigned NumClustersInterfActive = 3;
    localparam int unsigned IdTestClInterf[NumClustersInterf] = '{
      ClusterX0Y1SamIdx,
      ClusterX0Y2SamIdx,
      ClusterX0Y3SamIdx
    };
    localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx
    }; // Memory tiles of the AXI-REALM address regions

    // Burst length for interferer tasks
    int InterfBurstLengthMin = 32'd16; // 16 beats
    int InterfBurstLengthMax = 32'd16; // 16 beats

    // Budget for interferer tasks
    int InterfBudgetMin = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
    int InterfBudgetMax = 32'd16384; // 16 kB = 64 bursts @FL-BE=16Beats

    // Period for interferer tasks
    int InterfPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
    int InterfPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
  `endif
  // ------------------------------------------------------------- //
  // Inter-flow setup - 1 hop
  `ifdef INTER_FLOW_1H
    // Critical flow
    localparam int unsigned NumClustersActive = 1;
    localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX1Y1SamIdx};
    localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

    // Burst length for critical tasks
    int CriticalBurstLengthMin = 32'd256; // max allowed by AXI4
    int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

    // Budget for critical tasks
    int CriticalBudgetMin = 32'd16384; // 16 kB
    int CriticalBudgetMax = 32'd16384; // 16 kB

    // Period for critical tasks
    int CriticalPeriodMin = 32'd0; // 0 Ck
    int CriticalPeriodMax = 32'd0; // 0 Ck

    // Interferer flow
    localparam int unsigned NumClustersInterf = 8;
    localparam int unsigned NumClustersInterfActive = 8;
    localparam int unsigned IdTestClInterf[NumClustersInterf] = '{
      ClusterX0Y0SamIdx,
      ClusterX0Y1SamIdx,
      ClusterX0Y2SamIdx,
      ClusterX1Y0SamIdx,
      ClusterX1Y2SamIdx,
      ClusterX2Y0SamIdx,
      ClusterX2Y1SamIdx,
      ClusterX2Y2SamIdx
    };
    localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx
    }; // Memory tiles of the AXI-REALM address regions

    // Burst length for interferer tasks
    int InterfBurstLengthMin = 32'd16; // 16 beats
    int InterfBurstLengthMax = 32'd16; // 16 beats

    // Budget for interferer tasks
    int InterfBudgetMin = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
    int InterfBudgetMax = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats

    // Period for interferer tasks
    int InterfPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
    int InterfPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
  `endif
  // ------------------------------------------------------------- //
  // Inter-flow setup - 2 hops
  `ifdef INTER_FLOW_2H
    // Critical flow
    localparam int unsigned NumClustersActive = 1;
    localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX1Y1SamIdx};
    localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

    // Burst length for critical tasks
    int CriticalBurstLengthMin = 32'd256; // max allowed by AXI4
    int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

    // Budget for critical tasks
    int CriticalBudgetMin = 32'd16384; // 16 kB
    int CriticalBudgetMax = 32'd16384; // 16 kB

    // Period for critical tasks
    int CriticalPeriodMin = 32'd0; // 0 Ck
    int CriticalPeriodMax = 32'd0; // 0 Ck

    // Interferer flow
    localparam int unsigned NumClustersInterf = 11;
    localparam int unsigned NumClustersInterfActive = 11;
    localparam int unsigned IdTestClInterf[NumClustersInterf] = '{
      ClusterX0Y0SamIdx,
      ClusterX0Y1SamIdx,
      ClusterX0Y2SamIdx,
      ClusterX0Y3SamIdx,
      ClusterX1Y0SamIdx,
      ClusterX1Y2SamIdx,
      ClusterX1Y3SamIdx,
      ClusterX2Y0SamIdx,
      ClusterX2Y1SamIdx,
      ClusterX2Y2SamIdx,
      ClusterX2Y3SamIdx
    };
    localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx
    }; // Memory tiles of the AXI-REALM address regions

    // Burst length for interferer tasks
    int InterfBurstLengthMin = 32'd16; // 16 beats
    int InterfBurstLengthMax = 32'd16; // 16 beats

    // Budget for interferer tasks
    int InterfBudgetMin = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
    int InterfBudgetMax = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats

    // Period for interferer tasks
    int InterfPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
    int InterfPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
  `endif
  // ------------------------------------------------------------- //
  // Inter-flow setup - 4 hops
  `ifdef INTER_FLOW_4H
    // Critical flow
    localparam int unsigned NumClustersActive = 1;
    localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX1Y1SamIdx};
    localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

    // Burst length for critical tasks
    int CriticalBurstLengthMin = 32'd256; // max allowed by AXI4
    int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

    // Budget for critical tasks
    int CriticalBudgetMin = 32'd16384; // 16 kB
    int CriticalBudgetMax = 32'd16384; // 16 kB

    // Period for critical tasks
    int CriticalPeriodMin = 32'd0; // 0 Ck
    int CriticalPeriodMax = 32'd0; // 0 Ck

    // Interferer flow
    localparam int unsigned NumClustersInterf = 17;
    localparam int unsigned NumClustersInterfActive = 17;
    localparam int unsigned IdTestClInterf[NumClustersInterf] = '{
      ClusterX0Y0SamIdx,
      ClusterX0Y1SamIdx,
      ClusterX0Y2SamIdx,
      ClusterX0Y3SamIdx,
      ClusterX0Y4SamIdx,
      ClusterX0Y5SamIdx,
      ClusterX1Y0SamIdx,
      ClusterX1Y2SamIdx,
      ClusterX1Y3SamIdx,
      ClusterX1Y4SamIdx,
      ClusterX1Y5SamIdx,
      ClusterX2Y0SamIdx,
      ClusterX2Y1SamIdx,
      ClusterX2Y2SamIdx,
      ClusterX2Y3SamIdx,
      ClusterX2Y4SamIdx,
      ClusterX2Y5SamIdx
    };
    localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx
    }; // Memory tiles of the AXI-REALM address regions

    // Burst length for interferer tasks
    int InterfBurstLengthMin = 32'd16; // 16 beats
    int InterfBurstLengthMax = 32'd16; // 16 beats

    // Budget for interferer tasks
    int InterfBudgetMin = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
    int InterfBudgetMax = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats

    // Period for interferer tasks
    int InterfPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
    int InterfPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
  `endif
  // ------------------------------------------------------------- //
  // Inter-flow setup - 8 hops
  `ifdef INTER_FLOW_8H
    // Critical flow
    localparam int unsigned NumClustersActive = 1;
    localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX1Y1SamIdx};
    localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

    // Burst length for critical tasks
    int CriticalBurstLengthMin = 32'd256; // max allowed by AXI4
    int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

    // Budget for critical tasks
    int CriticalBudgetMin = 32'd16384; // 16 kB
    int CriticalBudgetMax = 32'd16384; // 16 kB

    // Period for critical tasks
    int CriticalPeriodMin = 32'd0; // 0 Ck
    int CriticalPeriodMax = 32'd0; // 0 Ck

    // Interferer flow
    localparam int unsigned NumClustersInterf = 29;
    localparam int unsigned NumClustersInterfActive = 29;
    localparam int unsigned IdTestClInterf[NumClustersInterf] = '{
      ClusterX0Y0SamIdx,
      ClusterX0Y1SamIdx,
      ClusterX0Y2SamIdx,
      ClusterX0Y3SamIdx,
      ClusterX0Y4SamIdx,
      ClusterX0Y5SamIdx,
      ClusterX0Y6SamIdx,
      ClusterX0Y7SamIdx,
      ClusterX0Y8SamIdx,
      ClusterX0Y9SamIdx,
      ClusterX1Y0SamIdx,
      ClusterX1Y2SamIdx,
      ClusterX1Y3SamIdx,
      ClusterX1Y4SamIdx,
      ClusterX1Y5SamIdx,
      ClusterX1Y6SamIdx,
      ClusterX1Y7SamIdx,
      ClusterX1Y8SamIdx,
      ClusterX1Y9SamIdx,
      ClusterX2Y0SamIdx,
      ClusterX2Y1SamIdx,
      ClusterX2Y2SamIdx,
      ClusterX2Y3SamIdx,
      ClusterX2Y4SamIdx,
      ClusterX2Y5SamIdx,
      ClusterX2Y6SamIdx,
      ClusterX2Y7SamIdx,
      ClusterX2Y8SamIdx,
      ClusterX2Y9SamIdx
    };
    localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx,
      L2Spm0SamIdx
    }; // Memory tiles of the AXI-REALM address regions

    // Burst length for interferer tasks
    int InterfBurstLengthMin = 32'd16; // 16 beats
    int InterfBurstLengthMax = 32'd16; // 16 beats

    // Budget for interferer tasks
    int InterfBudgetMin = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
    int InterfBudgetMax = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats

    // Period for interferer tasks
    int InterfPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
    int InterfPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
  `endif
  // ------------------------------------------------------------- //

  ///////////////////////////////
  // TB exploration variables  //
  ///////////////////////////////

  // Number of performed tests
  int NTest = 0;

  /////////
  // DUT //
  /////////

  picobello_dse_top #(
    // AXI4 channel types
    .axi_host_req_t           (picobello_pkg::axi_host_req_t),
    .axi_host_rsp_t           (picobello_pkg::axi_host_rsp_t)
  ) dut (
    .clk_i                (clk),
    .rst_ni               (rst_n),
    .test_mode_i          (1'b0),
    .ext_axi_host_req_i   (tb_axi_host_req),
    .ext_axi_host_rsp_o   (tb_axi_host_rsp)
  );

  // Clock and reset generation
  clk_rst_gen #(
    .ClkPeriod        (sim_picobello_pkg::ClkPeriod),
    .RstClkCycles     (5)
  ) i_clk_gen (
    .clk_o            (clk),
    .rst_no           (rst_n)
  );

  /////////////////
  // DPI toolkit //
  /////////////////

  dpi_dse i_dpi_dse (
    .*
  );

  ///////////
  // Timer //
  ///////////

  // TB counter
  timer_unit_counter timer_i (
    .clk_i            (clk),
    .rst_ni           (rst_n),
    .write_counter_i  (tb_timer_cfg.write_counter_i),
    .counter_value_i  (tb_timer_cfg.counter_value_i),
    .reset_count_i    (tb_timer_cfg.reset_count_i),
    .enable_count_i   (tb_timer_cfg.enable_count_i),
    .compare_value_i  (tb_timer_cfg.compare_value_i),
    .counter_value_o  (tb_timer_cnt_value),
    .target_reached_o ()
  );

  ////////////////
  // BW monitor //
  ////////////////

  // FlooNoC NI AXI4 wide input
  for (genvar cl_id = 0; cl_id < picobello_pkg::NumClusters; cl_id++) begin : gen_noc_ni_bw_monitor_loop_0
    assign bw_noc_ni_wide_req[cl_id] = dut.gen_clusters[cl_id].i_traffic_gen_tile.chimney_wide_in_req;
    assign bw_noc_ni_wide_rsp[cl_id] = dut.gen_clusters[cl_id].i_traffic_gen_tile.chimney_wide_in_rsp;

    axi_bw_monitor #(
      .req_t        ( floo_picobello_noc_pkg::axi_wide_in_req_t       ),
      .rsp_t        ( floo_picobello_noc_pkg::axi_wide_in_rsp_t       ),
      .cfg_t        ( sim_picobello_pkg::bw_monitor_cfg_t             ),
      .stat_t       ( sim_picobello_pkg::bw_monitor_stats_t           ),
      .AxiIdWidth   ( floo_picobello_noc_pkg::AxiCfgW.InIdWidth       )
    ) i_axi_bw_monitor (
      .clk_i          ( clk                             ),
      .rst_ni         ( rst_n                           ),
      .req_i          ( bw_noc_ni_wide_req[cl_id]    ),
      .rsp_i          ( bw_noc_ni_wide_rsp[cl_id]    ),
      .ar_in_flight_o (                                 ),
      .aw_in_flight_o (                                 ),
      .cfg_i          ( bw_noc_ni_wide_cfg[cl_id]    ),
      .stats_o        ( bw_noc_ni_wide_stats[cl_id]  )
    );
  end

  // FlooNoC NI AXI4 narrow input
  for (genvar cl_id = 0; cl_id < picobello_pkg::NumClusters; cl_id++) begin : gen_noc_ni_narrow_bw_monitor_loop_0
    assign bw_noc_ni_narrow_req[cl_id] = dut.gen_clusters[cl_id].i_traffic_gen_tile.chimney_narrow_in_req;
    assign bw_noc_ni_narrow_rsp[cl_id] = dut.gen_clusters[cl_id].i_traffic_gen_tile.chimney_narrow_in_rsp;

    axi_bw_monitor #(
      .req_t        ( floo_picobello_noc_pkg::axi_narrow_in_req_t     ),
      .rsp_t        ( floo_picobello_noc_pkg::axi_narrow_in_rsp_t     ),
      .cfg_t        ( sim_picobello_pkg::bw_monitor_cfg_t             ),
      .stat_t       ( sim_picobello_pkg::bw_monitor_stats_t           ),
      .AxiIdWidth   ( floo_picobello_noc_pkg::AxiCfgN.InIdWidth       )
    ) i_axi_bw_monitor (
      .clk_i          ( clk                                    ),
      .rst_ni         ( rst_n                                  ),
      .req_i          ( bw_noc_ni_narrow_req[cl_id]         ),
      .rsp_i          ( bw_noc_ni_narrow_rsp[cl_id]         ),
      .ar_in_flight_o (                                        ),
      .aw_in_flight_o (                                        ),
      .cfg_i          ( bw_noc_ni_narrow_cfg[cl_id]         ),
      .stats_o        ( bw_noc_ni_narrow_stats[cl_id]       )
    );
  end

  //////////////////
  // TB execution //
  //////////////////

  initial begin
    // Initialization - axi req
    tb_axi_host_req = '{default: '0};
    tb_timer_cfg = '{default: '0};
    // Initialization - axi-realm
    tb_realm_cfg = '{default: '0};
    // Initialization - bw monitors
    for (int i = 0; i < picobello_pkg::NumClusters; i++) begin
      bw_noc_ni_wide_cfg[i] = '{default: '0};
      bw_noc_ni_narrow_cfg[i] = '{default: '0};
    end

    // Wait for reset
    wait(rst_n);
    `wait_n_clk(TbWaitCycles);

    //////////////////////////////
    // Design space exploration //
    //////////////////////////////

    // Loop over burst length values of critical tasks (geometric progression)
    critical_task_burst_length_loop: for (int CriticalBurstLength = CriticalBurstLengthMin; CriticalBurstLength <= CriticalBurstLengthMax; CriticalBurstLength = CriticalBurstLength * 2) begin

      // Loop over burst length values of interferer tasks (geometric progression)
      interferer_task_burst_length_loop: for (int InterfBurstLength = InterfBurstLengthMin; InterfBurstLength <= InterfBurstLengthMax; InterfBurstLength = InterfBurstLength * 2) begin

        // Loop over budget values of critical tasks (geometric progression)
        critical_task_budget_loop: for (int CriticalBudget = CriticalBudgetMin; CriticalBudget <= CriticalBudgetMax; CriticalBudget = (CriticalBudget == 0) ? 1 : CriticalBudget * 2) begin

          // Loop over period values of critical tasks (geometric progression)
          critical_task_period_loop: for (int CriticalPeriod = CriticalPeriodMin; CriticalPeriod <= CriticalPeriodMax; CriticalPeriod = (CriticalPeriod == 0) ? 1 : CriticalPeriod * 2) begin

            // Loop over budget values of interferer tasks (geometric progression)
            interferer_task_budget_loop: for (int InterfBudget = InterfBudgetMin; InterfBudget <= InterfBudgetMax; InterfBudget = (InterfBudget == 0) ? 1 : InterfBudget * 2) begin

              // Loop over period values of interferer tasks (geometric progression)
              interferer_task_period_loop: for (int InterfPeriod = InterfPeriodMin; InterfPeriod <= InterfPeriodMax; InterfPeriod = (InterfPeriod == 0) ? 1 : InterfPeriod * 2) begin

                // Configure AXI-REALM for critical tasks
                realm_cfg_loop_0: for (int i = 0; i < NumClustersActive; i++) begin
                  automatic int cl_id = IdTestCl[i];

                  // Set register file base address
                  tb_realm_cfg.regfile_addr_base                                              = Sam[cl_id + ClusterX0Y0SamIdx].start_addr + cluster_rt_addr_offset;

                  // Initialize manager ID
                  tb_realm_cfg.mgr_id                                                        = 0;

                  // Set address region - Memory tile
                  tb_realm_cfg.sbr_addr_reg_id                                               = 0;

                  // Set the read budget (32b)
                  tb_realm_cfg.regfile_cfg.read_budget[tb_realm_cfg.sbr_addr_reg_id]         = CriticalBudget;
                  // Set the write budget (32b)
                  tb_realm_cfg.regfile_cfg.write_budget[tb_realm_cfg.sbr_addr_reg_id]        = CriticalBudget;

                  // Set the read period (32b)
                  tb_realm_cfg.regfile_cfg.read_period[tb_realm_cfg.sbr_addr_reg_id]         = CriticalPeriod;
                  // Set the write period (32b)
                  tb_realm_cfg.regfile_cfg.write_period[tb_realm_cfg.sbr_addr_reg_id]        = CriticalPeriod;

                  // Set the start address (32b, low)
                  tb_realm_cfg.regfile_cfg.start_addr_sub_low[tb_realm_cfg.sbr_addr_reg_id]  = Sam[IdTestMem].start_addr;
                  // Set the start address (32b, high)
                  tb_realm_cfg.regfile_cfg.start_addr_sub_high[tb_realm_cfg.sbr_addr_reg_id] = '0;
                  // Set the end address (32b, low)
                  tb_realm_cfg.regfile_cfg.end_addr_sub_low[tb_realm_cfg.sbr_addr_reg_id]    = Sam[IdTestMem].start_addr + 32'h0010_0000;
                  // Set the end address (32b, high)
                  tb_realm_cfg.regfile_cfg.end_addr_sub_high[tb_realm_cfg.sbr_addr_reg_id]   = '0;

                  // Configure AXI-REALM guard registers
                  dse_realm_guard_init(tb_realm_cfg);

                  // Configure AXI-REALM subordinate address regions
                  dse_realm_set_addr_reg(tb_realm_cfg);

                  // Configure AXI-REALM period-budget QoS service
                  dse_realm_set_period_budget(tb_realm_cfg);

                  // Set and configure AXI-REALM manager registers
                  // Set manager ID
                  tb_realm_cfg.mgr_id                                                    = 0;

                  // Set the burst length limit (8b)
                  tb_realm_cfg.regfile_cfg.len_limit[tb_realm_cfg.mgr_id]                = (CriticalBurstLength - 1) & 8'hFF;

                  // Set IMTU abort (1b)
                  tb_realm_cfg.regfile_cfg.imtu_abort[tb_realm_cfg.mgr_id]               = '0;

                  // Set IMTU enable (1b)
                  tb_realm_cfg.regfile_cfg.imtu_enable[tb_realm_cfg.mgr_id]              = CriticalBudgetPeriodActive;

                  // Enable real-time mode (1b)
                  tb_realm_cfg.regfile_cfg.rt_enable[tb_realm_cfg.mgr_id]                = '1;

                  // Activate AXI-REALM

                  // Set burst length
                  dse_realm_set_burst_length(tb_realm_cfg);

                  // Enable IMTU
                  if(CriticalBudgetPeriodActive) begin
                    dse_realm_enable_imtu(tb_realm_cfg);
                  end

                  // Enable real-time mode
                  dse_realm_enable_rt(tb_realm_cfg);
                end

                // Configure AXI-REALM for interferers
                realm_interf_cfg_loop_0: for (int i = 0; i < NumClustersInterfActive; i++) begin
                  automatic int cl_id = IdTestClInterf[i];

                  // Set register file base address
                  tb_realm_cfg.regfile_addr_base                                              = Sam[cl_id + ClusterX0Y0SamIdx].start_addr + cluster_rt_addr_offset;

                  // Initialize manager ID
                  tb_realm_cfg.mgr_id                                                        = 0;

                  // Set address region - Memory tile
                  tb_realm_cfg.sbr_addr_reg_id                                               = 0;

                  // Set the read budget (32b)
                  tb_realm_cfg.regfile_cfg.read_budget[tb_realm_cfg.sbr_addr_reg_id]         = InterfBudget;
                  // Set the write budget (32b)
                  tb_realm_cfg.regfile_cfg.write_budget[tb_realm_cfg.sbr_addr_reg_id]        = InterfBudget;

                  // Set the read period (32b)
                  tb_realm_cfg.regfile_cfg.read_period[tb_realm_cfg.sbr_addr_reg_id]         = InterfPeriod;
                  // Set the write period (32b)
                  tb_realm_cfg.regfile_cfg.write_period[tb_realm_cfg.sbr_addr_reg_id]        = InterfPeriod;

                  // Set the start address (32b, low)
                  tb_realm_cfg.regfile_cfg.start_addr_sub_low[tb_realm_cfg.sbr_addr_reg_id]  = Sam[IdTestMemInterf[i]].start_addr;
                  // Set the start address (32b, high)
                  tb_realm_cfg.regfile_cfg.start_addr_sub_high[tb_realm_cfg.sbr_addr_reg_id] = '0;
                  // Set the end address (32b, low)
                  tb_realm_cfg.regfile_cfg.end_addr_sub_low[tb_realm_cfg.sbr_addr_reg_id]    = Sam[IdTestMemInterf[i]].start_addr + 32'h0010_0000;
                  // Set the end address (32b, high)
                  tb_realm_cfg.regfile_cfg.end_addr_sub_high[tb_realm_cfg.sbr_addr_reg_id]   = '0;

                  // Configure AXI-REALM guard registers
                  dse_realm_guard_init(tb_realm_cfg);

                  // Configure AXI-REALM subordinate address regions
                  dse_realm_set_addr_reg(tb_realm_cfg);

                  // Configure AXI-REALM period-budget QoS service
                  dse_realm_set_period_budget(tb_realm_cfg);

                  // Set and configure AXI-REALM manager registers
                  // Set manager ID
                  tb_realm_cfg.mgr_id                                                    = 0;

                  // Set the burst length limit (8b)
                  tb_realm_cfg.regfile_cfg.len_limit[tb_realm_cfg.mgr_id]                = (InterfBurstLength - 1) & 8'hFF;

                  // Set IMTU abort (1b)
                  tb_realm_cfg.regfile_cfg.imtu_abort[tb_realm_cfg.mgr_id]               = '0;

                  // Set IMTU enable (1b)
                  tb_realm_cfg.regfile_cfg.imtu_enable[tb_realm_cfg.mgr_id]              = InterfBudgetPeriodActive;

                  // Enable real-time mode (1b)
                  tb_realm_cfg.regfile_cfg.rt_enable[tb_realm_cfg.mgr_id]                = '1;

                  // Set burst length
                  dse_realm_set_burst_length(tb_realm_cfg);

                  // Enable IMTU
                  if(InterfBudgetPeriodActive) begin
                    dse_realm_enable_imtu(tb_realm_cfg);
                  end

                  // Enable real-time mode
                  dse_realm_enable_rt(tb_realm_cfg);
                end

                `wait_n_clk(TbWaitCycles + 2);

                // Initialize timer
                dse_reset_timer(tb_timer_cfg);

                // Initialize BW monitor for critical tasks
                bw_monitor_init_loop_0: for (int i = 0; i < NumClustersActive; i++) begin
                  automatic int cl_id = IdTestCl[i];
                  dse_reset_bw_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_reset_bw_monitor(bw_noc_ni_narrow_cfg, cl_id);
                end

                // Initialize BW monitor for interferers
                bw_interf_monitor_init_loop_0: for (int i = 0; i < NumClustersInterfActive; i++) begin
                  automatic int cl_id = IdTestClInterf[i];
                  dse_reset_bw_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_reset_bw_monitor(bw_noc_ni_narrow_cfg, cl_id);
                end

                `wait_n_clk(1);

                // Start timer
                dse_start_timer(tb_timer_cfg);

                `wait_n_clk(1);

                // Store total start time
                t_total.t0 = tb_timer_cnt_value;

                // DMA: launch first group (critical if CriticalFirst, else interferer)
                if (CriticalFirst) t_critical.t0   = tb_timer_cnt_value;
                else               t_interferer.t0 = tb_timer_cnt_value;

                dma_in_start_first_loop_0: for (int i = 0; i < (CriticalFirst ? NumClustersActive : NumClustersInterfActive); i++) begin
                  automatic int cl_id = CriticalFirst ? IdTestCl[i] : IdTestClInterf[i];

                  dse_start_bw_r_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_start_bw_r_monitor(bw_noc_ni_narrow_cfg, cl_id);
                  dse_start_bw_w_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_start_bw_w_monitor(bw_noc_ni_narrow_cfg, cl_id);

                  for (int noc_plane_id = 0; noc_plane_id < NumNoCPlanes; noc_plane_id++) begin
                    i_dpi_dse.dma_start(cl_id, noc_plane_id);
                  end
                end

                // Inter-group displacement
                `wait_n_clk(InterGroupDelay);

                // DMA: launch second group (interferer if CriticalFirst, else critical)
                if (CriticalFirst) t_interferer.t0 = tb_timer_cnt_value;
                else               t_critical.t0   = tb_timer_cnt_value;

                dma_in_start_second_loop_0: for (int i = 0; i < (CriticalFirst ? NumClustersInterfActive : NumClustersActive); i++) begin
                  automatic int cl_id = CriticalFirst ? IdTestClInterf[i] : IdTestCl[i];

                  dse_start_bw_r_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_start_bw_r_monitor(bw_noc_ni_narrow_cfg, cl_id);
                  dse_start_bw_w_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_start_bw_w_monitor(bw_noc_ni_narrow_cfg, cl_id);

                  for (int noc_plane_id = 0; noc_plane_id < NumNoCPlanes; noc_plane_id++) begin
                    i_dpi_dse.dma_start(cl_id, noc_plane_id);
                  end
                end

                // DMA: lower start signal
                // Wait one cycle before lowering start signal to ensure DMAs have been triggered
                `wait_n_clk(1);

                dma_in_release_loop_0: for (int i = 0; i < NumClustersActive + NumClustersInterfActive; i++) begin
                  automatic int cl_id;
                  if(i < NumClustersActive) begin
                    cl_id = IdTestCl[i];
                  end else begin
                    cl_id = IdTestClInterf[i - NumClustersActive];
                  end

                  for (int noc_plane_id = 0; noc_plane_id < NumNoCPlanes; noc_plane_id++) begin
                    i_dpi_dse.dma_release(cl_id, noc_plane_id);
                  end
                end

                `wait_n_clk(5);

                // DMA: wait for completion (critical tasks only)
                dma_in_idle_loop_0: for (int i = 0; i < NumClustersActive; i++) begin
                  automatic int cl_id = IdTestCl[i];

                  // Wait for DMA idles
                  for (int noc_plane_id = 0; noc_plane_id < NumNoCPlanes; noc_plane_id++) begin
                    i_dpi_dse.dma_wait_idle(cl_id, noc_plane_id);
                  end
                end

                `wait_n_clk(1);

                // Store timer value for critical tasks
                t_critical.t1 = tb_timer_cnt_value;

                `wait_n_clk(1);

                // Stop BW monitors for critical tasks
                critical_task_stop_bw_monitors_loop_0: for (int i = 0; i < NumClustersActive; i++) begin
                  automatic int cl_id = IdTestCl[i];
                  dse_stop_bw_r_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_stop_bw_r_monitor(bw_noc_ni_narrow_cfg, cl_id);
                  dse_stop_bw_w_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_stop_bw_w_monitor(bw_noc_ni_narrow_cfg, cl_id);
                end

                // Wait for interferer clusters to terminate
                interferer_task_dma_in_idle_loop_0: for (int i = 0; i < NumClustersInterfActive; i++) begin
                  automatic int cl_id = IdTestClInterf[i];
                  // Wait for DMA idles
                  for (int noc_plane_id = 0; noc_plane_id < NumNoCPlanes; noc_plane_id++) begin
                    i_dpi_dse.dma_wait_idle(cl_id, noc_plane_id);
                  end
                end

                // Store timer value for interferer tasks
                t_interferer.t1 = tb_timer_cnt_value;

                // Store timer value for total execution time
                t_total.t1 = tb_timer_cnt_value;

                // Stop BW monitors for interferer tasks
                interferer_task_stop_bw_monitors_loop_0: for (int i = 0; i < NumClustersInterfActive; i++) begin
                  automatic int cl_id = IdTestClInterf[i];
                  dse_stop_bw_r_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_stop_bw_r_monitor(bw_noc_ni_narrow_cfg, cl_id);
                  dse_stop_bw_w_monitor(bw_noc_ni_wide_cfg, cl_id);
                  dse_stop_bw_w_monitor(bw_noc_ni_narrow_cfg, cl_id);
                end

                // Stop timer
                dse_stop_timer(tb_timer_cfg);

                `wait_n_clk(10);

                //////////////////////////////////
                // Display experimental results //
                //////////////////////////////////

                // Print experimental setup statistics
                experimental_stats.id_test                  = NTest;
                experimental_stats.n_cl_critical            = NumClustersActive;
                experimental_stats.n_cl_interf              = NumClustersInterfActive;
                experimental_stats.router_fifo_in_depth     = picobello_pkg::RouterInFifoDepth;
                experimental_stats.router_fifo_out_depth    = picobello_pkg::RouterOutFifoDepth;
                experimental_stats.ni_max_outstanding_txns  = picobello_pkg::ChimneyL2Cfg.MaxTxns;
                experimental_stats.ni_max_unique_ids        = picobello_pkg::ChimneyL2Cfg.MaxUniqueIds;
                experimental_stats.t_exec_time_ck[0]        = t_total.t1 - t_total.t0;
                experimental_stats.t_exec_time_ck[1]        = t_critical.t1 - t_critical.t0;
                experimental_stats.t_exec_time_ck[2]        = t_interferer.t1 - t_interferer.t0;

                if (PrintResults) begin
                  $display ("\n Test #%0d",                       experimental_stats.id_test);
                  $display (" - SoC -- NClCritical:             %8d", experimental_stats.n_cl_critical);
                  $display (" - SoC -- NClInterf:               %8d", experimental_stats.n_cl_interf);
                  $display (" - NoC -- RouterInFifoDepth:       %8d", experimental_stats.router_fifo_in_depth);
                  $display (" - NoC -- RouterOutFifoDepth:      %8d", experimental_stats.router_fifo_out_depth);
                  $display (" - NoC -- NIMaxTxns:               %8d", experimental_stats.ni_max_outstanding_txns);
                  $display (" - NoC -- NIMaxUniqueIds:          %8d", experimental_stats.ni_max_unique_ids);
                  $display (" - Realm -- CriticalBurstLength:   %8d", CriticalBurstLength);
                  $display (" - Realm -- InterfBurstLength:     %8d", InterfBurstLength);
                  $display (" - Realm -- CriticalBudget:        %8d", CriticalBudget);
                  $display (" - Realm -- CriticalPeriod:        %8d", CriticalPeriod);
                  $display (" - Realm -- InterfBudget:          %8d", InterfBudget);
                  $display (" - Realm -- InterfPeriod:          %8d", InterfPeriod);
                  $display (" - Results -- TotalExecTime:       %8d", experimental_stats.t_exec_time_ck[0]);
                  $display (" - Results -- CriticalExecTime:    %8d", experimental_stats.t_exec_time_ck[1]);
                  $display (" - Results -- InterfExecTime:      %8d", experimental_stats.t_exec_time_ck[2]);
                end

                ///////////////////////////////////////
                // Save experimental results to file //
                ///////////////////////////////////////

                if (SaveExperimentGeneral) begin
                  // Save experimental setup statistics to file
                  if ($value$plusargs("VSIM_LOG=%s", fileDir)) begin
                    // Experimental setup - Open file
                    $sformat(filePath, "%s/test%0d_experimental.txt", fileDir, experimental_stats.id_test);
                    fileDescriptor = $fopen(filePath, "w");
                    // Experimental setup - Write values
                    $fwrite(fileDescriptor, "id_test: %0d\n",                     experimental_stats.id_test);
                    $fwrite(fileDescriptor, "n_cl_critical: %0d\n",               experimental_stats.n_cl_critical);
                    $fwrite(fileDescriptor, "n_cl_interf: %0d\n",                 experimental_stats.n_cl_interf);
                    $fwrite(fileDescriptor, "noc_router_fifo_in_depth: %0d\n",    experimental_stats.router_fifo_in_depth);
                    $fwrite(fileDescriptor, "noc_router_fifo_out_depth: %0d\n",   experimental_stats.router_fifo_out_depth);
                    $fwrite(fileDescriptor, "noc_ni_max_outstanding_txns: %0d\n", experimental_stats.ni_max_outstanding_txns);
                    $fwrite(fileDescriptor, "noc_ni_max_unique_ids: %0d\n",       experimental_stats.ni_max_unique_ids);
                    $fwrite(fileDescriptor, "burst_length: %0d\n",                CriticalBurstLength);
                    $fwrite(fileDescriptor, "burst_length_interf: %0d\n",         InterfBurstLength);
                    $fwrite(fileDescriptor, "budget: %0d\n",                      CriticalBudget);
                    $fwrite(fileDescriptor, "period: %0d\n",                      CriticalPeriod);
                    $fwrite(fileDescriptor, "budget_interf: %0d\n",               InterfBudget);
                    $fwrite(fileDescriptor, "period_interf: %0d\n",               InterfPeriod);
                    $fwrite(fileDescriptor, "total_exec_time_ck: %0d\n",          experimental_stats.t_exec_time_ck[0]);
                    $fwrite(fileDescriptor, "critical_exec_time_ck: %0d\n",       experimental_stats.t_exec_time_ck[1]);
                    $fwrite(fileDescriptor, "interf_exec_time_ck: %0d\n",         experimental_stats.t_exec_time_ck[2]);
                    // Experimental setup - Close file
                    $fclose(fileDescriptor);
                  end
                end
                if (SaveExperimentStats) begin
                  // Save experiment statistics to file
                  if ($value$plusargs("VSIM_LOG=%s", fileDir)) begin
                    f_bw_stats_loop_0: for (int i = 0; i < (NumClustersActive + NumClustersInterfActive); i++) begin
                      automatic int cl_id;
                      if(i < NumClustersActive) begin
                        cl_id = IdTestCl[i];
                      end else begin
                        cl_id = IdTestClInterf[i - NumClustersActive];
                      end

                      // BW stats (wide) - Open file
                      $sformat(filePath, "%s/test%0d_noc_ni_statistics_cl_%0d.txt", fileDir, experimental_stats.id_test, cl_id);
                      fileDescriptor = $fopen(filePath, "w");

                      // BW stats (wide) - Write values
                      $fwrite(fileDescriptor, "id_test: %0d\n",               experimental_stats.id_test);
                      $fwrite(fileDescriptor, "r_latency_mean: %0.2f\n",      bw_noc_ni_wide_stats[cl_id].r_latency_mean);
                      $fwrite(fileDescriptor, "r_latency_stddev: %0.2f\n",    bw_noc_ni_wide_stats[cl_id].r_latency_stddev);
                      $fwrite(fileDescriptor, "r_bw_mean: %0.2f\n",           bw_noc_ni_wide_stats[cl_id].r_bw_mean);
                      $fwrite(fileDescriptor, "r_bw_stddev: %0.2f\n",         bw_noc_ni_wide_stats[cl_id].r_bw_stddev);
                      $fwrite(fileDescriptor, "r_util_mean: %0.2f\n",         bw_noc_ni_wide_stats[cl_id].r_util_mean);
                      $fwrite(fileDescriptor, "r_util_stddev: %0.2f\n",       bw_noc_ni_wide_stats[cl_id].r_util_stddev);
                      $fwrite(fileDescriptor, "w_latency_mean: %0.2f\n",      bw_noc_ni_wide_stats[cl_id].w_latency_mean);
                      $fwrite(fileDescriptor, "w_latency_stddev: %0.2f\n",    bw_noc_ni_wide_stats[cl_id].w_latency_stddev);
                      $fwrite(fileDescriptor, "w_bw_mean: %0.2f\n",           bw_noc_ni_wide_stats[cl_id].w_bw_mean);
                      $fwrite(fileDescriptor, "w_bw_stddev: %0.2f\n",         bw_noc_ni_wide_stats[cl_id].w_bw_stddev);
                      $fwrite(fileDescriptor, "w_util_mean: %0.2f\n",         bw_noc_ni_wide_stats[cl_id].w_util_mean);
                      $fwrite(fileDescriptor, "w_util_stddev: %0.2f\n",       bw_noc_ni_wide_stats[cl_id].w_util_stddev);

                      // BW stats (wide) - Close file
                      $fclose(fileDescriptor);

                      // BW stats (narrow) - Open file
                      $sformat(filePath, "%s/test%0d_noc_ni_narrow_statistics_cl_%0d.txt", fileDir, experimental_stats.id_test, cl_id);
                      fileDescriptor = $fopen(filePath, "w");

                      // BW stats (narrow) - Write values
                      $fwrite(fileDescriptor, "id_test: %0d\n",               experimental_stats.id_test);
                      $fwrite(fileDescriptor, "r_latency_mean: %0.2f\n",      bw_noc_ni_narrow_stats[cl_id].r_latency_mean);
                      $fwrite(fileDescriptor, "r_latency_stddev: %0.2f\n",    bw_noc_ni_narrow_stats[cl_id].r_latency_stddev);
                      $fwrite(fileDescriptor, "r_bw_mean: %0.2f\n",           bw_noc_ni_narrow_stats[cl_id].r_bw_mean);
                      $fwrite(fileDescriptor, "r_bw_stddev: %0.2f\n",         bw_noc_ni_narrow_stats[cl_id].r_bw_stddev);
                      $fwrite(fileDescriptor, "r_util_mean: %0.2f\n",         bw_noc_ni_narrow_stats[cl_id].r_util_mean);
                      $fwrite(fileDescriptor, "r_util_stddev: %0.2f\n",       bw_noc_ni_narrow_stats[cl_id].r_util_stddev);
                      $fwrite(fileDescriptor, "w_latency_mean: %0.2f\n",      bw_noc_ni_narrow_stats[cl_id].w_latency_mean);
                      $fwrite(fileDescriptor, "w_latency_stddev: %0.2f\n",    bw_noc_ni_narrow_stats[cl_id].w_latency_stddev);
                      $fwrite(fileDescriptor, "w_bw_mean: %0.2f\n",           bw_noc_ni_narrow_stats[cl_id].w_bw_mean);
                      $fwrite(fileDescriptor, "w_bw_stddev: %0.2f\n",         bw_noc_ni_narrow_stats[cl_id].w_bw_stddev);
                      $fwrite(fileDescriptor, "w_util_mean: %0.2f\n",         bw_noc_ni_narrow_stats[cl_id].w_util_mean);
                      $fwrite(fileDescriptor, "w_util_stddev: %0.2f\n",       bw_noc_ni_narrow_stats[cl_id].w_util_stddev);

                      // BW stats (narrow) - Close file
                      $fclose(fileDescriptor);
                    end
                  end
                end
                if (SaveBurstTimestamps) begin
                  // Save burst timestamps to file
                  if ($value$plusargs("VSIM_LOG=%s", fileDir)) begin
                    f_latency_loop_0: for (int i = 0; i < (NumClustersActive + NumClustersInterfActive); i++) begin
                      automatic int cl_id;
                      if(i < NumClustersActive) begin
                        cl_id = IdTestCl[i];
                      end else begin
                        cl_id = IdTestClInterf[i - NumClustersActive];
                      end

                      // Latency (wide) - Open file
                      $sformat(filePath, "%s/test%0d_noc_ni_burst_stats_cl_%0d.txt", fileDir, experimental_stats.id_test, cl_id);
                      fileDescriptor = $fopen(filePath, "w");

                      // Latency (wide) - Write header
                      $fwrite(fileDescriptor, "iter, t0, t1, lat, bw, n_beats, dw_bit\n");

                      // Latency (wide) - Write values
                      foreach (bw_noc_ni_wide_stats[cl_id].r_burst_t0[bi]) begin
                        $fwrite(fileDescriptor, "%0d, %0.2f, %0.2f, %0.2f, %0.2f, %0d, %0d\n",
                          bi,
                          bw_noc_ni_wide_stats[cl_id].r_burst_t0[bi],
                          bw_noc_ni_wide_stats[cl_id].r_burst_t1[bi],
                          bw_noc_ni_wide_stats[cl_id].r_latency_val[bi],
                          bw_noc_ni_wide_stats[cl_id].r_bw_val[bi],
                          bw_noc_ni_wide_stats[cl_id].r_burst_n_beats[bi],
                          bw_noc_ni_wide_stats[cl_id].r_burst_dw[bi]
                        );
                      end
                      foreach (bw_noc_ni_wide_stats[cl_id].w_burst_t0[bi]) begin
                        $fwrite(fileDescriptor, "%0d, %0.2f, %0.2f, %0.2f, %0.2f, %0d, %0d\n",
                          bi,
                          bw_noc_ni_wide_stats[cl_id].w_burst_t0[bi],
                          bw_noc_ni_wide_stats[cl_id].w_burst_t1[bi],
                          bw_noc_ni_wide_stats[cl_id].w_latency_val[bi],
                          bw_noc_ni_wide_stats[cl_id].w_bw_val[bi],
                          bw_noc_ni_wide_stats[cl_id].w_burst_n_beats[bi],
                          bw_noc_ni_wide_stats[cl_id].w_burst_dw[bi]
                        );
                      end

                      // Latency (wide) - Close file
                      $fclose(fileDescriptor);

                      // Latency (narrow) - Open file
                      $sformat(filePath, "%s/test%0d_noc_ni_narrow_burst_stats_cl_%0d.txt", fileDir, experimental_stats.id_test, cl_id);
                      fileDescriptor = $fopen(filePath, "w");

                      // Latency (narrow) - Write header
                      $fwrite(fileDescriptor, "iter, t0, t1, lat, bw, n_beats, dw_bit\n");

                      // Latency (narrow) - Write values
                      foreach (bw_noc_ni_narrow_stats[cl_id].r_burst_t0[bi]) begin
                        $fwrite(fileDescriptor, "%0d, %0.2f, %0.2f, %0.2f, %0.2f, %0d, %0d\n",
                          bi,
                          bw_noc_ni_narrow_stats[cl_id].r_burst_t0[bi],
                          bw_noc_ni_narrow_stats[cl_id].r_burst_t1[bi],
                          bw_noc_ni_narrow_stats[cl_id].r_latency_val[bi],
                          bw_noc_ni_narrow_stats[cl_id].r_bw_val[bi],
                          bw_noc_ni_narrow_stats[cl_id].r_burst_n_beats[bi],
                          bw_noc_ni_narrow_stats[cl_id].r_burst_dw[bi]
                        );
                      end
                      foreach (bw_noc_ni_narrow_stats[cl_id].w_burst_t0[bi]) begin
                        $fwrite(fileDescriptor, "%0d, %0.2f, %0.2f, %0.2f, %0.2f, %0d, %0d\n",
                          bi,
                          bw_noc_ni_narrow_stats[cl_id].w_burst_t0[bi],
                          bw_noc_ni_narrow_stats[cl_id].w_burst_t1[bi],
                          bw_noc_ni_narrow_stats[cl_id].w_latency_val[bi],
                          bw_noc_ni_narrow_stats[cl_id].w_bw_val[bi],
                          bw_noc_ni_narrow_stats[cl_id].w_burst_n_beats[bi],
                          bw_noc_ni_narrow_stats[cl_id].w_burst_dw[bi]
                        );
                      end

                      // Latency (narrow) - Close file
                      $fclose(fileDescriptor);
                    end
                  end
                end

                NTest = NTest + 1;

                `wait_n_clk(1);
              end // interferer_task_period_loop
            end // interferer_task_budget_loop
          end // critical_task_period_loop
        end // critical_task_budget_loop
      end // interferer_task_burst_length_loop
    end // critical_task_burst_length_loop

    #1us;
    $finish();
  end

endmodule

// Do not leak the testbench macros into the files compiled after this one
`undef CLK_SIGNAL
`ifdef INTRA_FLOW_1H_ENDPOINT `undef INTRA_FLOW_1H_ENDPOINT `endif
`ifdef INTER_FLOW_1H_ENDPOINT `undef INTER_FLOW_1H_ENDPOINT `endif
`ifdef INTER_FLOW_1H `undef INTER_FLOW_1H `endif
`ifdef INTER_FLOW_2H `undef INTER_FLOW_2H `endif
`ifdef INTER_FLOW_4H `undef INTER_FLOW_4H `endif
`ifdef INTER_FLOW_8H `undef INTER_FLOW_8H `endif
