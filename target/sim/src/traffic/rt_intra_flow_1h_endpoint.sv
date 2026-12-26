// Copyright 2026 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

package dse_scenario_pkg;  // verilog_lint: waive package-filename

  import floo_picobello_noc_pkg::*;
  import sim_picobello_pkg::cl_idx;

  // Order and time displacement between critical and interferer groups.
  // -- CriticalFirst=1: critical clusters start first; 0: interferers start first.
  // -- InterGroupDelay: clock cycles inserted between the first and second group launch.
  localparam bit CriticalFirst = 1'b1;
  localparam int unsigned InterGroupDelay = 0;

  // AXI-REALM features
  localparam bit CriticalBudgetPeriodActive = 1'b0;
  localparam bit InterfBudgetPeriodActive = 1'b1;

  // Critical flow
  localparam int unsigned NumClustersActive = 1;
  localparam int unsigned IdTestCl[NumClustersActive] = '{cl_idx(ClusterX0Y0SamIdx)};
  localparam int unsigned IdTestMem = L2Spm0SamIdx;  // Memory tile of the AXI-REALM address region

  // Burst length for critical tasks
  localparam int CriticalBurstLengthMin = 32'd1;  // single beat
  localparam int CriticalBurstLengthMax = 32'd256;  // max allowed by AXI4

  // Budget for critical tasks
  localparam int CriticalBudgetMin = 32'd16384;  // 16 kB = 64 bursts @FL-BE=16Beats
  localparam int CriticalBudgetMax = 32'd16384;  // 16 kB = 64 bursts @FL-BE=16Beats

  // Period for critical tasks
  localparam int CriticalPeriodMin = 32'd2048;  // 2048 Ck = 128 burst periods @FL-BE=16Beats
  localparam int CriticalPeriodMax = 32'd2048;  // 2048 Ck = 128 burst periods @FL-BE=16Beats

  // Interferer flow
  localparam int unsigned NumClustersInterf = 1;
  localparam int unsigned NumClustersInterfActive = 0;
  localparam int unsigned IdTestClInterf[NumClustersInterf] = '{cl_idx(ClusterX0Y0SamIdx)};
  // Memory tiles of the AXI-REALM address regions
  localparam int unsigned IdTestMemInterf[NumClustersInterf] = '{L2Spm0SamIdx};

  // Burst length for interferer tasks
  localparam int InterfBurstLengthMin = 32'd1;  // single beat
  localparam int InterfBurstLengthMax = 32'd1;  // single beat

  // Budget for interferer tasks
  localparam int InterfBudgetMin = 32'd16384;  // 16 kB
  localparam int InterfBudgetMax = 32'd16384;  // 16 kB

  // Period for interferer tasks
  localparam int InterfPeriodMin = 32'd0;  // 0 Ck
  localparam int InterfPeriodMax = 32'd0;  // 0 Ck

endpackage
