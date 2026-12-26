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
  localparam int unsigned IdTestCl[NumClustersActive] = '{cl_idx(ClusterX1Y1SamIdx)};
  localparam int unsigned IdTestMem = L2Spm0SamIdx;  // Memory tile of the AXI-REALM address region

  // Burst length for critical tasks
  localparam int CriticalBurstLengthMin = 32'd256;  // max allowed by AXI4
  localparam int CriticalBurstLengthMax = 32'd256;  // max allowed by AXI4

  // Budget for critical tasks
  localparam int CriticalBudgetMin = 32'd16384;  // 16 kB
  localparam int CriticalBudgetMax = 32'd16384;  // 16 kB

  // Period for critical tasks
  localparam int CriticalPeriodMin = 32'd0;  // 0 Ck
  localparam int CriticalPeriodMax = 32'd0;  // 0 Ck

  // Interferer flow
  localparam int unsigned NumClustersInterf = 29;
  localparam int unsigned NumClustersInterfActive = 29;
  localparam int unsigned IdTestClInterf[NumClustersInterf] = '{
      cl_idx(ClusterX0Y0SamIdx),
      cl_idx(ClusterX0Y1SamIdx),
      cl_idx(ClusterX0Y2SamIdx),
      cl_idx(ClusterX0Y3SamIdx),
      cl_idx(ClusterX0Y4SamIdx),
      cl_idx(ClusterX0Y5SamIdx),
      cl_idx(ClusterX0Y6SamIdx),
      cl_idx(ClusterX0Y7SamIdx),
      cl_idx(ClusterX0Y8SamIdx),
      cl_idx(ClusterX0Y9SamIdx),
      cl_idx(ClusterX1Y0SamIdx),
      cl_idx(ClusterX1Y2SamIdx),
      cl_idx(ClusterX1Y3SamIdx),
      cl_idx(ClusterX1Y4SamIdx),
      cl_idx(ClusterX1Y5SamIdx),
      cl_idx(ClusterX1Y6SamIdx),
      cl_idx(ClusterX1Y7SamIdx),
      cl_idx(ClusterX1Y8SamIdx),
      cl_idx(ClusterX1Y9SamIdx),
      cl_idx(ClusterX2Y0SamIdx),
      cl_idx(ClusterX2Y1SamIdx),
      cl_idx(ClusterX2Y2SamIdx),
      cl_idx(ClusterX2Y3SamIdx),
      cl_idx(ClusterX2Y4SamIdx),
      cl_idx(ClusterX2Y5SamIdx),
      cl_idx(ClusterX2Y6SamIdx),
      cl_idx(ClusterX2Y7SamIdx),
      cl_idx(ClusterX2Y8SamIdx),
      cl_idx(ClusterX2Y9SamIdx)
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
  };  // Memory tiles of the AXI-REALM address regions

  // Burst length for interferer tasks
  localparam int InterfBurstLengthMin = 32'd16;  // 16 beats
  localparam int InterfBurstLengthMax = 32'd16;  // 16 beats

  // Budget for interferer tasks
  localparam int InterfBudgetMin = 32'd256;  // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
  localparam int InterfBudgetMax = 32'd256;  // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats

  // Period for interferer tasks
  localparam int InterfPeriodMin = 32'd2048;  // 2048 Ck = 128 burst periods @FL-BE=16Beats
  localparam int InterfPeriodMax = 32'd2048;  // 2048 Ck = 128 burst periods @FL-BE=16Beats

endpackage
