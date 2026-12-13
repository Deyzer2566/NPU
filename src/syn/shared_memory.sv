
interface memory_bus;
    
    logic [31:0]  addr;
    logic [31:0] wdata;
    logic [31:0] rdata;
    logic        we;     // Write Enable

    modport user (
        output addr, wdata, we,
        input  rdata
    );

    modport mem (
        input  addr, wdata, we,
        output rdata
    );

endinterface

module memory
# (
    parameter RAM_SIZE=1024
) (
    memory_bus.mem m,
    input clk_i
);
    
    logic [7:0] ram[0:RAM_SIZE-1];

    always @* begin
        if (m.addr < RAM_SIZE)
            m.rdata = {ram[m.addr+3], ram[m.addr+2], ram[m.addr+1], ram[m.addr]};
        else
            m.rdata = 32'h0;
    end
    
    always @(posedge clk_i) begin
        if (m.we) begin
            for(int i = 0;i<4;i++)
                if (m.addr+i < RAM_SIZE)
                    ram[m.addr+i] <= m.wdata[i*8 +:8];
        end
    end
        
endmodule

module shared_memory_bus // переходник для подключения нескольких устройств к памяти
# (
    parameter SOURCES_COUNT = 4
) (
    memory_bus.mem bus_in[0:SOURCES_COUNT-1], // входы/выходы с устройств
    memory_bus.user mem_out // выход в/из памяти
);

    logic [31:0] bus_addr [0:SOURCES_COUNT-1];
    logic [31:0] bus_wdata [0:SOURCES_COUNT-1];
    logic bus_we [0:SOURCES_COUNT-1];
    logic [31:0] bus_rdata[0:SOURCES_COUNT-1];

    generate
        for(genvar i = 0;i<SOURCES_COUNT; i++) begin
            assign bus_addr[i] = bus_in[i].addr;
            assign bus_wdata[i] = bus_in[i].wdata;
            assign bus_we[i] = bus_in[i].we;
            assign bus_in[i].rdata = bus_rdata[i];
        end
    endgenerate

    always @* begin
        mem_out.addr = 0;
        mem_out.wdata = 0;
        mem_out.we = 0;
        for(int i = 0;i<SOURCES_COUNT; i++) begin
            mem_out.addr |= bus_addr[i];
            mem_out.wdata |= bus_wdata[i];
            mem_out.we |= bus_we[i];

            bus_rdata[i] = mem_out.rdata;
        end
    end

endmodule