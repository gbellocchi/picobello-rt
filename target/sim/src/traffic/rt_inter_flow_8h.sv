// Copyright 2026 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

package dse_scenario_pkg;

  import floo_picobello_noc_pkg::*;

  // Order and time displacement between critical and interferer groups.
  // -- CriticalFirst=1: critical clusters start first; 0: interferers start first.
  // -- InterGroupDelay: clock cycles inserted between the first and second group launch.
  localparam bit          CriticalFirst   = 1'b1;
  localparam int unsigned InterGroupDelay = 0;

  // AXI-REALM features
  localparam bit CriticalBudgetPeriodActive = 1'b0;
  localparam bit InterfBudgetPeriodActive   = 1'b1;

  // Critical flow
  localparam int unsigned NumClustersActive = 1;
  localparam int unsigned IdTestCl[NumClustersActive] = '{ClusterX1Y1SamIdx};
  localparam int unsigned IdTestMem = L2Spm0SamIdx; // Memory tile of the AXI-REALM address region

  // Burst length for critical tasks
  localparam int CriticalBurstLengthMin = 32'd256; // max allowed by AXI4
  localparam int CriticalBurstLengthMax = 32'd256; // max allowed by AXI4

  // Budget for critical tasks
  localparam int CriticalBudgetMin = 32'd16384; // 16 kB
  localparam int CriticalBudgetMax = 32'd16384; // 16 kB

  // Period for critical tasks
  localparam int CriticalPeriodMin = 32'd0; // 0 Ck
  localparam int CriticalPeriodMax = 32'd0; // 0 Ck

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
  localparam int InterfBurstLengthMin = 32'd16; // 16 beats
  localparam int InterfBurstLengthMax = 32'd16; // 16 beats

  // Budget for interferer tasks
  localparam int InterfBudgetMin = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats
  localparam int InterfBudgetMax = 32'd256; // 16 kB / 64 = 16 Beats = 1 Burst @FL-BE=16Beats

  // Period for interferer tasks
  localparam int InterfPeriodMin = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats
  localparam int InterfPeriodMax = 32'd2048; // 2048 Ck = 128 burst periods @FL-BE=16Beats

endpackage
