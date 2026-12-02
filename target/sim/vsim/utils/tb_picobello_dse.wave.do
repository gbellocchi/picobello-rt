# Copyright 2025 ETH Zurich and University of Bologna.
# Solderpad Hardware License, Version 0.51, see LICENSE for details.
# SPDX-License-Identifier: SHL-0.51
#
# Author: Gianluca Bellocchi <gianluca.bellocchi@unimore.it>

# Add waves without stopping at a missing path.
set wave_missing {}
proc add_wave {args} {
    global wave_missing
    if {[catch {add wave {*}$args}]} {
        lappend wave_missing [lindex $args end]
    }
}

# Parameters
set n_noc_planes 2

# Number of elaborated traffic generators (depends on FLOO_CFG)
set n_cl [llength [find instances -r /tb_picobello_dse/dut/gen_clusters*/i_traffic_gen_tile]]

set n_traffic_gen_regfiles 2

# Number of memory tiles actually elaborated (depends on FLOO_CFG)
set n_mem [llength [find instances -r /tb_picobello_dse/dut/gen_memtile*/i_mem_tile]]

# TB top
add_wave -noupdate -group {tb} {/tb_picobello_dse/*}

# TB BW monitors - NoC NI wide
for {set cl 0} {$cl < $n_cl} {incr cl} {
    add_wave -noupdate -group {noc_ni_bw_monitor_wide} -group "gen_noc_ni_bw_monitor_wide[$cl]" /tb_picobello_dse/gen_noc_ni_bw_monitor_loop_0\[$cl\]/i_axi_bw_monitor/*
}

# TB BW monitors - NoC NI narrow
for {set cl 0} {$cl < $n_cl} {incr cl} {
    add_wave -noupdate -group {noc_ni_bw_monitor_narrow} -group "gen_noc_ni_bw_monitor_narrow[$cl]" /tb_picobello_dse/gen_noc_ni_narrow_bw_monitor_loop_0\[$cl\]/i_axi_bw_monitor/*
}

# TB timer
add_wave -noupdate -group {tb_timer} {/tb_picobello_dse/timer_i/*}

# DUT top
add_wave -noupdate -group {top} {/tb_picobello_dse/dut/*}

# External host tile
add_wave -noupdate -group {host_tile} {/tb_picobello_dse/dut/i_ext_narrow_tile/*}
add_wave -noupdate -group {host_tile} -group {router} {/tb_picobello_dse/dut/i_ext_narrow_tile/i_router/*}
add_wave -noupdate -group {host_tile} -group {ni} {/tb_picobello_dse/dut/i_ext_narrow_tile/i_chimney/*}

# Traffic generator tiles - NI overview
for {set cl 0} {$cl < $n_cl} {incr cl} {
    set tile_path "/tb_picobello_dse/dut/gen_clusters\[$cl\]/i_traffic_gen_tile"
    add_wave -noupdate -group "dma_track" -group "cl_ni[$cl]" ${tile_path}/i_chimney/*
}

# Traffic generator tiles
for {set cl 0} {$cl < $n_cl} {incr cl} {
    set tile_path "/tb_picobello_dse/dut/gen_clusters\[$cl\]/i_traffic_gen_tile"

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {top} ${tile_path}/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {top} ${tile_path}/i_router/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {req_router} -group {top} ${tile_path}/i_router/i_req_floo_router/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {req_router} -group {fifo_out[0]} ${tile_path}/i_router/i_req_floo_router/gen_output[0]/gen_virt_output[0]/gen_out_fifo/i_stream_fifo/gen_fifo/i_stream_fifo/fifo_i/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {req_router} -group {fifo_out[1]} ${tile_path}/i_router/i_req_floo_router/gen_output[1]/gen_virt_output[0]/gen_out_fifo/i_stream_fifo/gen_fifo/i_stream_fifo/fifo_i/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {req_router} -group {fifo_out[2]} ${tile_path}/i_router/i_req_floo_router/gen_output[2]/gen_virt_output[0]/gen_out_fifo/i_stream_fifo/gen_fifo/i_stream_fifo/fifo_i/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {req_router} -group {fifo_out[3]} ${tile_path}/i_router/i_req_floo_router/gen_output[3]/gen_virt_output[0]/gen_out_fifo/i_stream_fifo/gen_fifo/i_stream_fifo/fifo_i/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {req_router} -group {fifo_out[4]} ${tile_path}/i_router/i_req_floo_router/gen_output[4]/gen_virt_output[0]/gen_out_fifo/i_stream_fifo/gen_fifo/i_stream_fifo/fifo_i/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {router} -group {rsp_router} ${tile_path}/i_router/i_rsp_floo_router/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {top} ${tile_path}/i_chimney/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {narrow_r_rob} ${tile_path}/i_chimney/i_narrow_r_rob/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {narrow_b_rob} ${tile_path}/i_chimney/i_narrow_b_rob/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {wide_r_rob} ${tile_path}/i_chimney/i_wide_r_rob/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {wide_b_rob} ${tile_path}/i_chimney/i_wide_b_rob/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {req_wormhole_arbiter} ${tile_path}/i_chimney/i_req_wormhole_arbiter/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {rsp_wormhole_arbiter} ${tile_path}/i_chimney/i_rsp_wormhole_arbiter/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {wide_wormhole_arbiter} ${tile_path}/i_chimney/i_wide_wormhole_arbiter/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {ni} -group {narrow_meta_buffer} ${tile_path}/i_chimney/gen_narrow_mgr_port/i_narrow_meta_buffer/*

    # Wide DMA test node
    set tile_tg_path "${tile_path}/i_wide_axi_traffic_gen_wrapper"

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {top} ${tile_tg_path}/i_dma_node/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {axi_rw_join} ${tile_tg_path}/i_dma_node/i_axi_rw_join/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {xbar} ${tile_tg_path}/i_dma_node/i_xbar/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {idma_backend} ${tile_tg_path}/i_dma_node/i_idma_backend/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {idma_transport_layer} -group {top} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {idma_transport_layer} -group {idma_axi_read} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/i_idma_axi_read/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {idma_transport_layer} -group {idma_axi_write} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/i_idma_axi_write/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {floo_dma} -group {idma_transport_layer} -group {idma_dataflow_element} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/i_dataflow_element/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_wide" -group {reg_top_ctrl} ${tile_tg_path}/i_reg_top_ctrl/*

    # Narrow DMA test node
    set tile_tg_path "${tile_path}/i_narrow_axi_traffic_gen_wrapper"

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {top} ${tile_tg_path}/i_dma_node/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {axi_rw_join} ${tile_tg_path}/i_dma_node/i_axi_rw_join/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {xbar} ${tile_tg_path}/i_dma_node/i_xbar/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {idma_backend} ${tile_tg_path}/i_dma_node/i_idma_backend/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {idma_transport_layer} -group {top} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {idma_transport_layer} -group {idma_axi_read} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/i_idma_axi_read/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {idma_transport_layer} -group {idma_axi_write} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/i_idma_axi_write/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {floo_dma} -group {idma_transport_layer} -group {idma_dataflow_element} ${tile_tg_path}/i_dma_node/i_idma_backend/i_idma_transport_layer/i_dataflow_element/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "floo_dma_narrow" -group {reg_top_ctrl} ${tile_tg_path}/i_reg_top_ctrl/*

    # Traffic generator tile - XBAR - NI --> traffic generators
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {xbar_ni2tg} ${tile_path}/i_ni2tg_xbar/*

    # Traffic generator tile - XBAR - traffic generator --> register files
    for {set plane 0} {$plane < $n_noc_planes} {incr plane} {
        add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "xbar_tg2regfile[$plane]" ${tile_path}/gen_tg2regfile_xbar\[$plane\]/i_tg2regfile_xbar/*
    }

    # Traffic generator tile - AXI to register bus, one per register file (realm, DMA control)
    for {set plane 0} {$plane < $n_noc_planes} {incr plane} {
        for {set rf 0} {$rf < $n_traffic_gen_regfiles} {incr rf} {
            add_wave -noupdate -group "traffic_gen_tile[$cl]" -group "axi_to_reg_tg_regfile[$plane][$rf]" ${tile_path}/gen_tg_regfile_axi_to_reg_i\[$plane\]/gen_tg_regfile_axi_to_reg_j\[$rf\]/i_axi_to_reg_tg_regfile/*
        }
    }

    # AXI-REALM wide
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group {axi_rt_unit_wide_top} ${tile_path}/i_axi_rt_unit_wide/*

    set tile_tg_path "${tile_path}/i_axi_rt_unit_wide/gen_rt_units\[0\]/i_axi_rt_unit"

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group "axi_rt_unit_wide" ${tile_tg_path}/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group "addr_decode_dync_aw" ${tile_tg_path}/i_addr_decode_dync_aw/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group "addr_decode_dync_ar" ${tile_tg_path}/i_addr_decode_dync_ar/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group "axi_rt_unit_counter_read" ${tile_tg_path}/gen_regions[0]/i_ax_rt_unit_counter_read/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group "axi_rt_unit_counter_write" ${tile_tg_path}/gen_regions[0]/i_ax_rt_unit_counter_write/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group {axi_rt_regbus_guard} ${tile_path}/i_axi_rt_unit_wide/i_axi_rt_regbus_guard/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group {axi_rt_regbus_guard} -group {reg_demux} ${tile_path}/i_axi_rt_unit_wide/i_axi_rt_regbus_guard/i_reg_demux/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_wide} -group {axi_rt_reg_top} ${tile_path}/i_axi_rt_unit_wide/i_axi_rt_reg_top/*

    # AXI-REALM narrow
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_narrow} -group {axi_rt_unit_narrow_top} ${tile_path}/i_axi_rt_unit_narrow/*

    set tile_tg_path "${tile_path}/i_axi_rt_unit_narrow/gen_rt_units\[0\]/i_axi_rt_unit"

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_narrow} -group "axi_rt_unit_narrow" ${tile_tg_path}/*

    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_narrow} -group {axi_rt_regbus_guard} ${tile_path}/i_axi_rt_unit_narrow/i_axi_rt_regbus_guard/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_narrow} -group {axi_rt_regbus_guard} -group {reg_demux} ${tile_path}/i_axi_rt_unit_narrow/i_axi_rt_regbus_guard/i_reg_demux/*
    add_wave -noupdate -group "traffic_gen_tile[$cl]" -group {axi_rt_narrow} -group {axi_rt_reg_top} ${tile_path}/i_axi_rt_unit_narrow/i_axi_rt_reg_top/*
}

# Memory tiles
for {set mem 0} {$mem < $n_mem} {incr mem} {
    set tile_path "/tb_picobello_dse/dut/gen_memtile\[$mem\]/i_mem_tile"

    add_wave -noupdate -group "mem_tile[$mem]" -group {top} ${tile_path}/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {router} -group {top} ${tile_path}/i_router/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {router} -group {req_floo_router} ${tile_path}/i_router/i_req_floo_router/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {router} -group {rsp_floo_router} ${tile_path}/i_router/i_rsp_floo_router/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {router} -group {wide_req_floo_router} ${tile_path}/i_router/i_wide_req_floo_router/*

    for {set in_port 0} {$in_port < 5} {incr in_port} {
        for {set v_chan 0} {$v_chan < 1} {incr v_chan} {
            add_wave -noupdate -group "mem_tile[$mem]" -group {router} -group {wide_req_floo_router} -group "route_select\[${in_port}\]\[${v_chan}\]" ${tile_path}/i_router/i_wide_req_floo_router/gen_input\[${in_port}\]/gen_virt_input\[${v_chan}\]/i_route_select/*
        }
    }

    add_wave -noupdate -group "mem_tile[$mem]" -group {ni} -group {top} ${tile_path}/i_chimney/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {ni} -group {wide_wormhole_arbiter} ${tile_path}/i_chimney/i_wide_wormhole_arbiter/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {ni} -group {wide_meta_buffer} ${tile_path}/i_chimney/gen_wide_mgr_port/i_wide_meta_buffer/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_delay} ${tile_path}/i_axi_delay/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_id_flattening} ${tile_path}/i_axi_id_flattening/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_to_obi} -group {top} ${tile_path}/i_axi_to_obi/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_to_obi} -group {read_write_demux} ${tile_path}/i_axi_to_obi/i_read_write_demux/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_to_obi} -group {axi_to_mem_read} ${tile_path}/i_axi_to_obi/i_axi_to_mem_read/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_to_obi} -group {axi_to_mem_write} ${tile_path}/i_axi_to_obi/i_axi_to_mem_write/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {axi_to_obi} -group {mux_banks} ${tile_path}/i_axi_to_obi/i_mux_banks/*

    add_wave -noupdate -group "mem_tile[$mem]" -group {obi_atop_resolver} ${tile_path}/i_obi_atop_resolver/*
    add_wave -noupdate -group "mem_tile[$mem]" -group {sram_shim_bank} ${tile_path}/i_sram_shim_bank/*
}

if {[llength $wave_missing] > 0} {
    echo "tb_picobello_dse.wave.do: [llength $wave_missing] wave paths not found:"
    foreach path $wave_missing {
        echo "  $path"
    }
}

TreeUpdate [SetDefaultTree]
quietly wave cursor active 1
configure wave -namecolwidth 271
configure wave -valuecolwidth 483
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ns
update
