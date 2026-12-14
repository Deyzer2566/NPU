`timescale 1ns / 1ps

module test_npu ;

logic clk=0, rst=0;

// Для работы с NPU, будто в нём только одно ядро, использовать .PE_COUNT(2),
// указав в компиляторе количество ядер равным 1
memory_bus adapter();
npu #(.PE_COUNT(3), .RAM_SIZE(5000)) m(.clk_i(clk), .rst_i(rst), .bus(adapter));

task tick;
    begin
    clk=0;
    #1;
    clk=1;
    #1;
    clk=0;
    end
endtask
logic [31:0] inst_count;
logic [31:0] out_addr;
logic [31:0] out_len;
initial begin
    $dumpfile("dump.vcd");
    $dumpvars();
    clk = 0;
    rst = 0;
    m.pe_inst[1].pe_core.instruction_mem[0] = 39'h1 << (m.pe_inst[1].pe_core.ie.INSTRUCTION_WIDTH-4); // На случай, если должно быть только 1 ядро
    `include "gen.sv" // Импортируем скомпилированную программу
    m.enable_pe = 1;
    for(int i = 0;i<inst_count+1;i++) begin // inst_count заполняется в gen.sv
        tick();
    end
    for(int i = out_addr*4; i < (out_addr + out_len)*4; i+=4)// out_addr и out_len заполняются в gen.sv
        $write("%x ", {m.shared_mem.ram[i+3], m.shared_mem.ram[i+2], m.shared_mem.ram[i+1], m.shared_mem.ram[i]});
    $finish;
end

endmodule
