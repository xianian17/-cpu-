`define dm_word              3'b000
`define dm_halfword          3'b001
`define dm_halfword_unsigned 3'b010
`define dm_byte              3'b011
`define dm_byte_unsigned     3'b100

module dm(
    input        clk,        // 100MHz CLK
    input        DMWr,       // write signal
    input  [9:0] addr,       // byte 地址
    input [31:0] din,        // 写入数据
    input  [2:0] DMType,     // 访问类型
    output reg [31:0] dout   // 读出数据
);
    reg [7:0] dmem [1023:0];
    integer i;
    initial begin
        // 初始化为 0, 1, 2, ..., 1023
        for (i = 0; i < 1023; i = i + 1) begin
            dmem[i] = i;
        end
    end

    // 写逻辑（小端：低地址存低字节）
    always @(posedge clk) begin
        if (DMWr) begin
            case (DMType)
                `dm_byte,
                `dm_byte_unsigned: begin
                    dmem[addr] <= din[7:0];
                end

                `dm_halfword,
                `dm_halfword_unsigned: begin
                    dmem[addr]   <= din[7:0];
                    dmem[addr+1] <= din[15:8];
                end

                `dm_word: begin
                    dmem[addr]   <= din[7:0];
                    dmem[addr+1] <= din[15:8];
                    dmem[addr+2] <= din[23:16];
                    dmem[addr+3] <= din[31:24];
                end
            endcase
        end
    end

    // 读逻辑
    always @(*) begin
        case (DMType)
            // 符号扩展的 byte
            `dm_byte: begin
                dout = {{24{dmem[addr][7]}}, dmem[addr]};
            end

            // 无符号 byte
            `dm_byte_unsigned: begin
                dout = {24'b0, dmem[addr]};
            end

            // 符号扩展 halfword
            `dm_halfword: begin
                dout = {{16{dmem[addr+1][7]}}, dmem[addr+1], dmem[addr]};
            end

            // 无符号 halfword
            `dm_halfword_unsigned: begin
                dout = {16'b0, dmem[addr+1], dmem[addr]};
            end

            // word
            `dm_word: begin
                dout = {dmem[addr+3], dmem[addr+2], dmem[addr+1], dmem[addr]};
            end

            default: dout = 32'b0;
        endcase
    end
endmodule
