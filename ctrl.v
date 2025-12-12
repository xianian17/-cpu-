`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/12/05 19:46:52
// Design Name: 
// Module Name: ctrl
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module ctrl(
    // 输入端口（指令字段+ALU零标志）
    input [6:0] Op,         // opcode
    input [6:0] Funct7,     // funct7
    input [2:0] Funct3,     // funct3
    input       Zero,       // 目前没用到，预留给分支

    // 输出端口（控制信号）
    output      RegWrite,   // 寄存器写使能
    output      MemWrite,   // 数据存储器写使能
    output [5:0] EXTOP,     // 立即数扩展控制
    output [4:0] ALUOp,     // ALU 运算类型
    output      ALUSrc,     // ALU 的 B 操作数是否来自立即数
    output [2:0] DMType,    // DataMem 读写类型
    output [1:0] WDSel,     // 写回数据来源：0-ALU，1-MEM
    output      Branch,     // 分支指令标志
    output [2:0] BranchOp,  // 分支操作类型：000-BEQ, 001-BNE, 100-BLT, 101-BGE, 110-BLTU, 111-BGEU
    output      Jump,       // 跳转指令标志（JAL/JALR）
    output      JumpReg     // JALR标志（使用寄存器+立即数）
);

    //==================== 指令类型判别 ====================//
    // R-type : 0110011
    wire rtype = ~Op[6] & Op[5] & Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0];

    // I-type (load) : 0000011
    wire itype_l = ~Op[6] & ~Op[5] & ~Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0];

    // I-type (addi 等立即数算术) : 0010011
    wire itype_r = ~Op[6] & ~Op[5] &  Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0];

    // S-type (store) : 0100011
    wire stype   = ~Op[6] &  Op[5] & ~Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0];

    // B-type (branch) : 1100011
    wire btype = Op[6] &  Op[5] & ~Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0];
    
    //jal type: 1101111
    wire jaltype= Op[6] &  Op[5] & ~Op[4] & Op[3] & Op[2] & Op[1] & Op[0];

    //jalr type: 1100111
    wire jalrtype= Op[6] &  Op[5] & ~Op[4] & ~Op[3] & Op[2] & Op[1] & Op[0];

    //auipc type: 0010111
    wire auipctype= ~Op[6] &  ~Op[5] & Op[4] & ~Op[3] & Op[2] & Op[1] & Op[0];

    //lui type: 0110111
    wire luitype= ~Op[6] &  Op[5] & Op[4] & ~Op[3] & Op[2] & Op[1] & Op[0];

    //==================== 具体指令判别 ====================//
    // R-type: add / sub
    wire i_add = rtype &
                 ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                 ~Funct3[2] & ~Funct3[1] & ~Funct3[0];   // add 0000000 000

    wire i_sub = rtype &
                 ~Funct7[6] &  Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                 ~Funct3[2] & ~Funct3[1] & ~Funct3[0];   // sub 0100000 000

    // SLL: funct7=0000000, funct3=001
    wire i_sll = rtype &
                 ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                 ~Funct3[2] & ~Funct3[1] &  Funct3[0];   // sll 0000000 001

    // SLT: funct7=0000000, funct3=010
    wire i_slt = rtype &
                 ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                 ~Funct3[2] &  Funct3[1] & ~Funct3[0];   // slt 0000000 010

    // SLTU: funct7=0000000, funct3=011
    wire i_sltu = rtype &
                  ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                  ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                  ~Funct3[2] &  Funct3[1] &  Funct3[0];   // sltu 0000000 011

    // XOR: funct7=0000000, funct3=100
    wire i_xor = rtype &
                 ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                  Funct3[2] & ~Funct3[1] & ~Funct3[0];   // xor 0000000 100

    // SRL: funct7=0000000, funct3=101
    wire i_srl = rtype &
                 ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                  Funct3[2] & ~Funct3[1] &  Funct3[0];   // srl 0000000 101

    // SRA: funct7=0100000, funct3=101
    wire i_sra = rtype &
                 ~Funct7[6] &  Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                  Funct3[2] & ~Funct3[1] &  Funct3[0];   // sra 0100000 101

    // OR: funct7=0000000, funct3=110
    wire i_or = rtype &
                ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                 Funct3[2] &  Funct3[1] & ~Funct3[0];   // or 0000000 110

    // AND: funct7=0000000, funct3=111
    wire i_and = rtype &
                 ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                 ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                  Funct3[2] &  Funct3[1] &  Funct3[0];   // and 0000000 111

    // I_l-type: lb / lh / lw / lbu / lhu
    wire i_lb  = itype_l & ~Funct3[2] & ~Funct3[1] & ~Funct3[0]; // 000
    wire i_lh  = itype_l & ~Funct3[2] & ~Funct3[1] &  Funct3[0]; // 001
    wire i_lw  = itype_l & ~Funct3[2] &  Funct3[1] & ~Funct3[0]; // 010
    wire i_lbu = itype_l &  Funct3[2] & ~Funct3[1] & ~Funct3[0]; // 100
    wire i_lhu = itype_l &  Funct3[2] & ~Funct3[1] &  Funct3[0]; // 101

    // I_i-type: 立即数算术和逻辑指令
    wire i_addi = itype_r & ~Funct3[2] & ~Funct3[1] & ~Funct3[0]; // addi 000
    
    // SLTI: funct3=010
    wire i_slti = itype_r & ~Funct3[2] &  Funct3[1] & ~Funct3[0]; // slti 010
    
    // SLTIU: funct3=011
    wire i_sltiu = itype_r & ~Funct3[2] &  Funct3[1] &  Funct3[0]; // sltiu 011
    
    // XORI: funct3=100
    wire i_xori = itype_r &  Funct3[2] & ~Funct3[1] & ~Funct3[0]; // xori 100
    
    // ORI: funct3=110
    wire i_ori = itype_r &  Funct3[2] &  Funct3[1] & ~Funct3[0]; // ori 110
    
    // ANDI: funct3=111
    wire i_andi = itype_r &  Funct3[2] &  Funct3[1] &  Funct3[0]; // andi 111
    
    // SLLI: funct7=0000000, funct3=001 (shamt在imm[4:0])
    wire i_slli = itype_r &
                  ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                  ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                  ~Funct3[2] & ~Funct3[1] &  Funct3[0]; // slli 0000000 001
    
    // SRLI: funct7=0000000, funct3=101 (shamt在imm[4:0])
    wire i_srli = itype_r &
                  ~Funct7[6] & ~Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                  ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                   Funct3[2] & ~Funct3[1] &  Funct3[0]; // srli 0000000 101
    
    // SRAI: funct7=0100000, funct3=101 (shamt在imm[4:0])
    wire i_srai = itype_r &
                  ~Funct7[6] &  Funct7[5] & ~Funct7[4] & ~Funct7[3] &
                  ~Funct7[2] & ~Funct7[1] & ~Funct7[0] &
                   Funct3[2] & ~Funct3[1] &  Funct3[0]; // srai 0100000 101

    // S-type: sb / sh / sw
    wire i_sb = stype & ~Funct3[2] & ~Funct3[1] & ~Funct3[0]; // sb 000
    wire i_sh = stype & ~Funct3[2] & ~Funct3[1] &  Funct3[0]; // sh 001
    wire i_sw = stype & ~Funct3[2] &  Funct3[1] & ~Funct3[0]; // sw 010

    // B-type: 分支指令
    wire i_beq  = btype & ~Funct3[2] & ~Funct3[1] & ~Funct3[0]; // beq  000
    wire i_bne  = btype & ~Funct3[2] & ~Funct3[1] &  Funct3[0]; // bne  001
    wire i_blt  = btype & ~Funct3[2] &  Funct3[1] & ~Funct3[0]; // blt  100
    wire i_bge  = btype & ~Funct3[2] &  Funct3[1] &  Funct3[0]; // bge  101
    wire i_bltu = btype &  Funct3[2] & ~Funct3[1] & ~Funct3[0]; // bltu 110
    wire i_bgeu = btype &  Funct3[2] & ~Funct3[1] &  Funct3[0]; // bgeu 111



    //==================== 基本控制信号 ====================//
    // 写寄存器：R-type、I_i-type、I_l-type、JAL、JALR、AUIPC、LUI
    assign RegWrite = rtype | itype_r | itype_l | jaltype | jalrtype | auipctype | luitype;

    // 写数据存储器：S-type
    assign MemWrite = stype;

    // ALU 第二个操作数是否来自立即数：I_i、I_l、S、AUIPC、LUI
    // JALR使用rs1+imm，所以也需要立即数
    assign ALUSrc = itype_r | itype_l | stype | jalrtype | auipctype | luitype;

    // 写回数据来源：
    // 00: from ALU
    // 01: from MEM (load指令)
    // 10: from PC+4 (JAL/JALR)
    // 11: 保留
    assign WDSel = (itype_l) ? 2'b01 :           // load指令：从MEM
                   (jaltype | jalrtype) ? 2'b10 : // JAL/JALR：从PC+4
                   2'b00;                         // 其他：从ALU

    // 分支指令标志
    assign Branch = btype;

    // 分支操作类型（直接使用funct3）
    assign BranchOp = btype ? Funct3 : 3'b000;

    // 跳转指令标志（JAL/JALR）
    assign Jump = jaltype | jalrtype;

    // JALR标志（使用寄存器+立即数计算跳转地址）
    assign JumpReg = jalrtype;

    //==================== 立即数扩展控制 EXTOP ====================//
    // EXTOP编码（6位）：
    // 000001 (EXT_CTRL_ITYPE_SHAMT): SLLI/SRLI/SRAI 使用 shamt (imm[4:0])
    // 000010 (EXT_CTRL_ITYPE): 普通I-type (ADDI/SLTI/SLTIU/XORI/ORI/ANDI) 和 I_l-type、JALR 使用 I-格式立即数
    // 000100 (EXT_CTRL_STYPE): S-type 使用 S-格式立即数
    // 001000 (EXT_CTRL_BTYPE): B-type 使用 B-格式立即数（符号扩展后左移1位）
    // 010000 (EXT_CTRL_UTYPE): AUIPC、LUI 使用 U-格式立即数（高20位，低12位为0）
    // 100000 (EXT_CTRL_JTYPE): JAL 使用 J-格式立即数（符号扩展后左移1位）
    // 移位指令需要特殊处理：使用shamt而不是符号扩展的立即数
    assign EXTOP = (i_slli | i_srli | i_srai) ? 6'b00_0001 :  // 移位指令：使用shamt
                   (stype) ? 6'b00_0100 :                      // S-type：使用S格式
                   (btype) ? 6'b00_1000 :                      // B-type：使用B格式
                   (jaltype) ? 6'b10_0000 :                    // JAL：使用J格式
                   (auipctype | luitype) ? 6'b01_0000 :        // AUIPC/LUI：使用U格式
                   (itype_l | itype_r | jalrtype) ? 6'b00_0010 : // 其他I-type和JALR：使用I格式
                   6'b000000;                                  // 默认值

    //==================== ALUOp 生成 ====================//
    // ALUOp编码分配：
    // 00011: ADD, ADDI, LOAD, STORE (加法)
    // 00010: SUB (减法)
    // 00100: SLL, SLLI (逻辑左移)
    // 00101: SLT, SLTI (有符号比较)
    // 00110: SLTU, SLTIU (无符号比较)
    // 00111: XOR, XORI (异或)
    // 01000: SRL, SRLI (逻辑右移)
    // 01001: SRA, SRAI (算术右移)
    // 01010: OR, ORI (或)
    // 01011: AND, ANDI (与)
    
    // 使用优先级编码生成ALUOp
    // B型指令使用SUB进行rs1-rs2比较，结果用于分支判断
    // JALR使用ADD计算rs1+imm
    // AUIPC使用ADD计算PC+imm
    // LUI不需要ALU运算，直接使用immout作为结果
    assign ALUOp = (i_add | i_addi | stype | itype_l | jalrtype | auipctype) ? 5'b00011 :  // 加法（包括JALR、AUIPC）
                   (i_sub | btype) ? 5'b00010 :                      // 减法（包括所有B型指令用于比较）
                   (i_sll | i_slli) ? 5'b00100 :                     // 逻辑左移
                   (i_slt | i_slti) ? 5'b00101 :                     // 有符号比较
                   (i_sltu | i_sltiu) ? 5'b00110 :                   // 无符号比较
                   (i_xor | i_xori) ? 5'b00111 :                     // 异或
                   (i_srl | i_srli) ? 5'b01000 :                     // 逻辑右移
                   (i_sra | i_srai) ? 5'b01001 :                     // 算术右移
                   (i_or | i_ori) ? 5'b01010 :                       // 或
                   (i_and | i_andi) ? 5'b01011 :                     // 与
                   5'b00000;                                         // 默认值（LUI不需要ALU，直接使用immout）

    //==================== DataMem 访问类型 DMType ====================//
    // 编码约定：
    // dm_word              3'b000
    // dm_halfword          3'b001
    // dm_halfword_unsigned 3'b010
    // dm_byte              3'b011
    // dm_byte_unsigned     3'b100
    //
    // 对应课件上的布尔表达式：
    assign DMType[2] = i_lbu;
    assign DMType[1] = i_lb | i_sb | i_lhu;
    assign DMType[0] = i_lh | i_sh | i_lb | i_sb;

endmodule

