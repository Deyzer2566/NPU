
module npu
# (
    parameter PE_COUNT = 2,
    parameter RAM_SIZE = 1024
) (
    input clk_i,
    input rst_i,
    
    memory_bus.mem bus
);

    memory_bus sm_bus();
    memory #(.RAM_SIZE(RAM_SIZE)) shared_mem (
        .m(sm_bus.mem),
        .clk_i(clk_i)
    );

    ring_buffer rb_out[0:PE_COUNT-1]();

    memory_bus pe_sm_bus[0:PE_COUNT]();

    shared_memory_bus #(.SOURCES_COUNT(PE_COUNT+1)) sm_bus_mux (
        .bus_in(pe_sm_bus),
        .mem_out(sm_bus.user)
    );

    logic enable_pe;

    logic [31:0] pe_im_wdata;
    logic pe_im_we[0:PE_COUNT-1];
    logic [0:PE_COUNT-1] pe_finished;

    generate
        for (genvar i = 0; i < PE_COUNT; i++) begin : pe_inst
            ring_buffer rb_in[0:PE_COUNT-2]();
            for (genvar j = 0;j<PE_COUNT;j++) begin
                if(j < i) begin
                    assign rb_in[j].out = rb_out[j].out;
                end else if(j > i) begin
                    assign rb_in[j-1].out = rb_out[j].out;
                end
            end
            fifo fifo_im();
            assign fifo_im.val = pe_im_wdata;
            assign fifo_im.we = pe_im_we[i];
            pe #(
                .PE_COUNT(PE_COUNT)
            ) pe_core (
                .clk_i(clk_i),
                .rst_inst(rst_i),
                .enable_i(enable_pe),
                .sm(pe_sm_bus[i].user),
                .rb_out(rb_out[i].saver),
                .rb_in(rb_in),
                .fifo_im(fifo_im),
                .finished_o(pe_finished[i])
            );
        end
    endgenerate

    localparam ENABLE_ADDR = 32'he0000000;
    localparam IM_ADDR_BASE = 32'he0000004;
    localparam MEMORY_ADDR = 32'h0;
    localparam MEMORY_SIZE = RAM_SIZE;

    logic use_sm;
    /* verilator lint_off UNSIGNED */
    assign use_sm = !enable_pe && (bus.addr >= MEMORY_ADDR) && (bus.addr < MEMORY_ADDR+MEMORY_SIZE);
    /* verilator lint_on UNSIGNED */
    assign pe_sm_bus[PE_COUNT].addr = bus.addr & {32{use_sm}};
    assign pe_sm_bus[PE_COUNT].wdata = bus.wdata & {32{use_sm}};
    assign pe_sm_bus[PE_COUNT].we = use_sm & bus.we;

    always @(posedge clk_i) begin
        if (rst_i) begin
            enable_pe <= 0;
        end
        for(int i = 0;i<PE_COUNT;i++) begin
            pe_im_we[i] <= 0;
        end

        if (bus.we) begin
            if(bus.addr == ENABLE_ADDR) begin 
                enable_pe <= bus.wdata[0];
            end
            for(int i = 0;i<PE_COUNT;i++) begin
                if(bus.addr == IM_ADDR_BASE+i*4) begin
                    pe_im_we[i] <= 1;
                    pe_im_wdata <= bus.wdata;
                end
            end
            // if(bus.addr >= MEMORY_ADDR && bus.addr < MEMORY_ADDR+MEMORY_SIZE) begin
            //     pe_sm_bus[PE_COUNT].we <= 1;
            // end
        end else begin
            if(bus.addr == ENABLE_ADDR) begin
                bus.rdata <= 32'h67676900 | {{30'h0}, {&pe_finished, enable_pe}};
            end else if(use_sm) begin
                bus.rdata <= pe_sm_bus[PE_COUNT].rdata;
            end else begin
                bus.rdata <= 32'h69676967;
            end
        end
    end

endmodule