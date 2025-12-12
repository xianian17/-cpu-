`timescale 1ns / 1ps

// 如果这几个宏在别的文件里已经定义过，就删掉下面这些 define
`define EXT_CTRL_ITYPE_SHAMT  6'b00_0001   // shift I-type (立即数就是 shamt)
`define EXT_CTRL_ITYPE        6'b00_0010   // 普通 I-type（12 位符号扩展）
`define EXT_CTRL_STYPE        6'b00_0100   // S-type（store）
`define EXT_CTRL_BTYPE        6'b00_1000   // B-type（branch）
`define EXT_CTRL_UTYPE        6'b01_0000   // U-type（lui/auipc）
`define EXT_CTRL_JTYPE        6'b10_0000   // J-type（jal）

module EXT(
    // 不同格式指令切出来的立即数字段
    input  [4:0]  iimm_shamt, // I-type shift 的 shamt (instr[24:20])
    input  [11:0] iimm,       // I-type 普通立即数  instr[31:20]
    input  [11:0] simm,       // S-type 立即数      {instr[31:25],instr[11:7]}
    input  [11:0] bimm,       // B-type 立即数的 12 位重排后结果
    input  [19:0] uimm,       // U-type 立即数      instr[31:12]
    input  [19:0] jimm,       // J-type 立即数的 20 位重排后结果

    input  [5:0]  EXTOp,      // 扩展控制信号
    output reg [31:0] immout  // 扩展后的 32 位立即数
);

    always @(*) begin
        case (EXTOp)

            // `EXT_CTRL_ITYPE_SHAMT:
            // immout <= {27'b0, iimm_shamt[4:0]};
            `EXT_CTRL_ITYPE_SHAMT: begin
                immout = {27'b0, iimm_shamt};
            end

            // `EXT_CTRL_ITYPE:
            // if (iimm[11]>0) immout <= {20'b111..., iimm[11:0]}
            // else           immout <= {20'b000..., iimm[11:0]}
            `EXT_CTRL_ITYPE: begin
                // 12 -> 32 位符号扩展
                immout = {{20{iimm[11]}}, iimm};
            end

            // `EXT_CTRL_STYPE:
            // 用 simm 做 12 -> 32 位符号扩展
            `EXT_CTRL_STYPE: begin
                immout = {{20{simm[11]}}, simm};
            end

            // `EXT_CTRL_BTYPE:
            // if (bimm[11]>0) immout <= {19'b111..., bimm[11:0],1'b0}
            // else           immout <= {19'b000..., bimm[11:0],1'b0}
            `EXT_CTRL_BTYPE: begin
                immout = {{19{bimm[11]}}, bimm, 1'b0};   // 12 位符号扩展后再左移 1 位
            end

            // `EXT_CTRL_UTYPE:
            // immout <= {uimm[19:0], 12'b0};
            `EXT_CTRL_UTYPE: begin
                immout = {uimm, 12'b0};                  // 20 位高位，低 12 位置 0
            end

            // `EXT_CTRL_JTYPE:
            // if (jimm[19]>0) immout <= {11'b111..., jimm[19:0],1'b0}
            // else           immout <= {11'b000..., jimm[19:0],1'b0}
            `EXT_CTRL_JTYPE: begin
                immout = {{11{jimm[19]}}, jimm, 1'b0};   // 20 位符号扩展后再左移 1 位
            end

            default: begin
                immout = 32'b0;
            end
        endcase
    end

endmodule
