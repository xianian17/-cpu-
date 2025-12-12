`timescale 1ns / 1ps

`define ALUOp_add  5'b00011
`define ALUOp_sub  5'b00010
`define ALUOp_sll  5'b00100
`define ALUOp_slt  5'b00101
`define ALUOp_sltu 5'b00110
`define ALUOp_xor  5'b00111
`define ALUOp_srl  5'b01000
`define ALUOp_sra  5'b01001
`define ALUOp_or   5'b01010
`define ALUOp_and  5'b01011

module alu(
    input  signed [31:0] A,
    input  signed [31:0] B,
    input  [4:0]         ALUOp,
    output reg signed [31:0] C,
    output                Zero
);
    // 组合逻辑，根据 ALUOp 计算 C
    always @(*) begin
        case (ALUOp)
            `ALUOp_add:  C = A + B;                                    // 加法
            `ALUOp_sub:  C = A - B;                                    // 减法
            `ALUOp_sll:  C = A << B[4:0];                             // 逻辑左移（使用B的低5位）
            `ALUOp_slt:  C = ($signed(A) < $signed(B)) ? 32'd1 : 32'd0; // 有符号比较
            `ALUOp_sltu: C = (A < B) ? 32'd1 : 32'd0;                 // 无符号比较
            `ALUOp_xor:  C = A ^ B;                                    // 异或
            `ALUOp_srl:  C = A >> B[4:0];                             // 逻辑右移（使用B的低5位）
            `ALUOp_sra:  C = $signed(A) >> B[4:0];                   // 算术右移（使用B的低5位，符号扩展）
            `ALUOp_or:   C = A | B;                                    // 或
            `ALUOp_and:  C = A & B;                                    // 与
            default:     C = 32'sd0;
        endcase
    end

    // Zero 标志：结果是否为 0
    assign Zero = (C == 0);

endmodule
