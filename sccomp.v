`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/11/07 18:38:04
// Design Name: 系统顶层模块
// Module Name: sccomp
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 系统顶层模块，实现ROM读取、寄存器堆(RF)操作、ALU运算、
//              数码管动态扫描显示（包含动画/静态图案、寄存器值、指令、ALU结果等）
// Dependencies: dist_mem_gen_0 (ROM IP核)、seg7x16 (16位数码管显示模块)、RF (寄存器堆)
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

// ==================== 宏定义 ====================
`define WDSel_FromALU 2'b00
`define WDSel_FromMEM 2'b01
`define WDSel_FromPC  2'b10
`define WDSel_Default 2'b11

module sccomp(
    input clk,              // 系统时钟信号 100MHz
    input rstn,             // 复位信号，低电平有效
    input [15:0] sw_i,      // 滑动开关输入（16位）
    output [7:0] disp_seg_o,// 段选信号（a~g + dp，共8位）
    output [7:0] disp_an_o  // 位选信号（8位数码管使能）
);

// ==================== 一、时钟和复位相关 ====================
    reg [31:0] clkdiv;              // 时钟分频计数器
    wire Clk_CPU;                   // CPU时钟（根据SW15选择分频档位）
    wire clk_frame;                  // 帧刷新时钟
    wire clk_scan;                   // 数码管扫描时钟（约1kHz）

    // 时钟分频逻辑
    always @ (posedge clk or negedge rstn)
        if (!rstn) clkdiv <= 0;
        else clkdiv <= clkdiv + 1'b1;
     
    // 时钟选择
    assign Clk_CPU = (sw_i[15]) ? clkdiv[22] : clkdiv[25];  // CPU时钟
    assign clk_frame = (sw_i[15]) ? clkdiv[22] : clkdiv[25];  // 帧刷新时钟
    assign clk_scan = clkdiv[14];                            // 扫描时钟

// ==================== 二、PC和指令获取相关 ====================
    reg [31:0] PC;                   // 程序计数器（32位）
    wire [31:0] PC_plus4;            // PC + 4（顺序执行）
    wire [31:0] PC_branch;            // PC + 分支偏移（分支跳转）
    wire [31:0] PC_jal;               // PC + J型立即数（JAL跳转）
    wire [31:0] PC_jalr;              // rs1 + I型立即数（JALR跳转）
    wire [31:0] PC_next;              // 下一个PC值
    wire [7:0] rom_addr_cpu;         // CPU模式下的ROM地址（PC的低位）
    
    reg [7:0] rom_addr_display;      // 显示模式下的ROM地址
    wire [7:0] rom_addr;              // ROM地址信号（最终选择）
    wire [31:0] instr;                // ROM输出的指令信号

// ==================== 三、控制信号相关 ====================
    wire [5:0] EXTOp;                 // 立即数扩展控制
    wire ALUSrc;                      // ALU的B操作数是否来自立即数
    wire [1:0] WDSel;                 // 写回数据来源选择信号
    wire Branch;                      // 分支指令标志
    wire [2:0] BranchOp;              // 分支操作类型
    wire BranchTaken;                 // 分支是否发生（是否跳转）
    wire Jump;                        // 跳转指令标志（JAL/JALR）
    wire JumpReg;                     // JALR标志
    wire ctrl_RegWrite;               // 从ctrl模块来的寄存器写使能信号
    wire ctrl_MemWrite;               // 从ctrl模块来的数据存储器写使能
    wire [2:0] ctrl_DMType;           // 从ctrl模块来的访问类型
    wire [4:0] ctrl_ALUOp;            // 从ctrl模块来的ALU操作码

// ==================== 四、立即数扩展相关 ====================
    wire [31:0] immout;               // EXT模块输出的扩展后立即数

// ==================== 五、寄存器堆(RF)相关 ====================
    reg [4:0] A1;                     // 寄存器堆读地址1
    reg [4:0] A2;                     // 寄存器堆读地址2
    reg [4:0] A3;                     // 寄存器堆写地址
    reg [31:0] wd;                    // 寄存器堆写数据
    wire RFwr;                        // 寄存器堆写使能
    wire [31:0] RD1, RD2;             // 寄存器堆读出数据1、读出数据2
    wire [4:0] A1_x10;                 // 额外的读地址（用于读取x2栈指针，保持名称兼容）
    wire [4:0] A2_x2;                  // 额外的读地址（用于读取x10，保持名称兼容）
    wire [31:0] RD1_x10;               // x2栈指针的读出数据（保持名称兼容）
    wire [31:0] RD2_x2;                // x10寄存器的读出数据
    
    // RF调试模式相关
    reg [4:0] reg_addr;               // 寄存器堆读取地址（0~31）
    reg [31:0] reg_data;               // 寄存器堆读取的数据（用于显示）

// ==================== 六、ALU相关 ====================
    reg [31:0] A;                     // ALU操作数A
    reg [31:0] B;                     // ALU操作数B
    reg [4:0] aluop_manual;           // ALU运算操作码（手动模式）
    wire [4:0] aluop;                 // ALU运算操作码（最终选择）
    wire [31:0] calout;               // ALU运算结果
    wire Zero;                        // ALU零标志（运算结果为0时置1）
    
    // ALU调试模式相关
    reg [2:0] alu_addr;               // ALU显示选择地址
    reg [31:0] alu_disp_data;         // ALU模块待显示的数据

// ==================== 七、数据存储器(DM)相关 ====================
    reg [9:0] dm_addr_reg;            // 地址（调试模式用）
    wire [9:0] dm_addr;               // 地址（最终选择）
    reg [31:0] dm_din_manual;        // 写入数据（手动模式）
    wire [31:0] dm_din;               // 写入数据（最终选择）
    wire [31:0] dm_dout;              // 读出数据
    reg [31:0] dmem_data;             // 显示用的数据
    reg DMWr_manual;                  // 写使能（手动模式）
    reg [2:0] DMType_manual;          // 访问类型（手动模式）
    wire DMWr;                        // 写使能（最终选择）
    wire [2:0] DMType;                // 访问类型（最终选择）
    parameter DM_DATA_NUM = 16;       // DM显示数据个数

// ==================== 八、显示相关 ====================
    reg [3:0] frame_idx;              // 动画帧索引（0~13）
    reg [63:0] graph_data;             // 当前显示的动画图案数据
    reg [63:0] LED_DATA [0:13];       // 14帧动画图案数据
    wire [31:0] char_data;            // 静态字符显示数据
    wire [63:0] display_data;         // 最终显示数据

    // 动画图案初始化
    initial begin
        LED_DATA[0]  = 64'hC6F6F6F0C6F6F6F0;
        LED_DATA[1]  = 64'hF9F6F6CFF9F6F6CF;
        LED_DATA[2]  = 64'hFFC6F0FFFFC6F0FF;
        LED_DATA[3]  = 64'hFFC0FFFFFFC0FFFF;
        LED_DATA[4]  = 64'hFFA3FFFFFFA3FFFF;
        LED_DATA[5]  = 64'hFFFFA3FFFFFFA3FF;
        LED_DATA[6]  = 64'hFFFF9CFFFFFF9CFF;
        LED_DATA[7]  = 64'hFF9EBCFFFF9EBCFF;
        LED_DATA[8]  = 64'hFF9CFFFFFF9CFFFF;
        LED_DATA[9]  = 64'hFFC0FFFFFFC0FFFF;
        LED_DATA[10] = 64'hFFA3FFFFFFA3FFFF;
        LED_DATA[11] = 64'hFFA7B3FFFFA7B3FF;
        LED_DATA[12] = 64'hFFC6F0FFFFC6F0FF;
        LED_DATA[13] = 64'hF9F6F6CFF9F6F6CF;
    end

    assign char_data = 32'h76543210;  // 静态字符显示数据

// ==================== 九、PC更新逻辑 ====================
    // PC + 4计算（顺序执行）
    assign PC_plus4 = PC + 4;

    // 分支目标地址计算（immout已经是扩展并左移1位后的值）
    assign PC_branch = PC + immout;

    // JAL目标地址计算（PC + J型立即数，immout已经是扩展并左移1位后的值）
    assign PC_jal = PC + immout;

    // JALR目标地址计算（rs1 + I型立即数，最低位清零）
    assign PC_jalr = (RD1 + immout) & 32'hFFFFFFFE;  // 最低位清零（地址对齐）

    // PC更新逻辑（在CPU正常执行模式下）
    // 优先级：JALR > JAL > 分支 > 顺序执行
    assign PC_next = (JumpReg && sw_i[14]) ? PC_jalr :
                     (Jump && sw_i[14]) ? PC_jal :
                     (BranchTaken && sw_i[14]) ? PC_branch :
                     PC_plus4;  // 默认顺序执行

    // PC寄存器更新（时序逻辑，使用CPU时钟）
    always @(posedge Clk_CPU or negedge rstn) begin
        if (!rstn) begin
            PC <= 32'd0;  // 复位时PC清零
        end else if (sw_i[14]) begin  // CPU正常执行模式：SW14=1
            PC <= PC_next;
        end
        // 其他模式下PC保持不变
    end

    // ROM地址选择：CPU模式使用PC，显示模式使用rom_addr_display
    assign rom_addr_cpu = PC[9:2];  // PC右移2位得到字地址
    assign rom_addr = sw_i[14] ? rom_addr_cpu : rom_addr_display;

// ==================== 十、显示模式ROM地址和动画逻辑 ====================
    // ROM地址递增和帧切换逻辑（显示模式）
    always @(posedge clk_frame or negedge rstn) begin
        if (!rstn) begin
            rom_addr_display <= 0;
            frame_idx <= 0;
            graph_data <= LED_DATA[0];
        end
        else if (sw_i[0] == 1'b1) begin  // 开关0=1：动画模式
            rom_addr_display <= (rom_addr_display == 11) ? 0 : rom_addr_display + 1;
            frame_idx <= (frame_idx == 13) ? 0 : frame_idx + 1'b1;
            graph_data <= LED_DATA[frame_idx];
        end
        else begin  // 开关0=0：静态模式，固定显示第0帧
            rom_addr_display <= (rom_addr_display == 11) ? 0 : rom_addr_display + 1;
            frame_idx <= 0;
            graph_data <= LED_DATA[0];
        end
    end

    // 显示数据选择逻辑：根据开关13/14/0/12选择显示模式
    // 注意：SW14=1时启动CPU执行模式
    //   - SW14=1且SW3=1：高16位显示x2栈指针的低16位，低16位显示x10的低16位
    //   - SW14=1且SW3=0：高16位显示PC的低16位，低16位显示x10的低16位
    assign display_data =
        sw_i[13] ? reg_data :                // 开关13=1：显示寄存器堆数据
        sw_i[0]  ? graph_data :              // 开关0=1：显示动画图案
        sw_i[12] ? {32'b0, alu_disp_data} :  // 开关12=1：显示ALU相关数据
        sw_i[11] ? {32'b0, dmem_data} :      // 开关11=1：显示数据存储器读出数据
        sw_i[14] ? (sw_i[3] ? {RD1_x10[15:0], RD2_x2[15:0]} : {PC[15:0], RD2_x2[15:0]}) :  // 开关14=1：根据SW3选择显示内容
                   {32'b0, char_data};       // 默认：显示静态字符数据

// ==================== 十一、模块实例化 ====================
    // 指令存储器（ROM IP核）
    dist_mem_gen_0 U_IM(
        .a(rom_addr),   // 地址输入（CPU模式用PC，显示模式用rom_addr_display）
        .spo(instr)     // 同步读出数据（指令）
    );
    
    // 控制单元（CTRL）
    ctrl U_ctrl(
        .Op(instr[6:0]),          // opcode
        .Funct7(instr[31:25]),    // funct7
        .Funct3(instr[14:12]),    // funct3
        .Zero(Zero),              // ALU零标志
        .RegWrite(ctrl_RegWrite), // 寄存器写使能
        .MemWrite(ctrl_MemWrite), // 数据存储器写使能
        .EXTOP(EXTOp),            // 立即数扩展控制
        .ALUOp(ctrl_ALUOp),       // ALU运算类型
        .ALUSrc(ALUSrc),          // ALU的B操作数是否来自立即数
        .DMType(ctrl_DMType),     // DataMem读写类型
        .WDSel(WDSel),            // 写回数据来源
        .Branch(Branch),          // 分支指令标志
        .BranchOp(BranchOp),      // 分支操作类型
        .Jump(Jump),              // 跳转指令标志
        .JumpReg(JumpReg)         // JALR标志
    );

    // 立即数扩展单元（EXT）
    EXT U_EXT(
        .iimm_shamt(instr[24:20]), // I-type shift 的 shamt
        .iimm(instr[31:20]),       // I-type 普通立即数
        .simm({instr[31:25],instr[11:7]}), // S-type 立即数
        .bimm({instr[31],instr[7],instr[30:25],instr[11:8]}), // B-type 立即数重排
        .uimm(instr[31:12]),       // U-type 立即数
        .jimm({instr[31],instr[19:12],instr[20],instr[30:21]}), // J-type 立即数重排
        .EXTOp(EXTOp),             // 扩展控制信号
        .immout(immout)            // 扩展后的32位立即数
    );

    // 寄存器堆（RF）
    RF U_RF(
        .clk(clk_frame),   // 写时钟（帧时钟）
        .rst(rstn),        // 复位信号（低有效）
        .RFWr(RFwr),       // 写使能
        .sw_i(sw_i),       // 开关输入（用于调试/控制）
        .A1(A1),           // 读地址1
        .A2(A2),           // 读地址2
        .A3(A3),           // 写地址
        .A1_x10(A1_x10),   // 额外的读地址（用于读取x2栈指针）
        .A2_x2(A2_x2),     // 额外的读地址（用于读取x10）
        .WD(wd),           // 写数据
        .RD1(RD1),         // 读出数据1
        .RD2(RD2),         // 读出数据2
        .RD1_x10(RD1_x10), // x2栈指针的读出数据
        .RD2_x2(RD2_x2)    // x10寄存器的读出数据
    );

    // ALU模块
    alu U_alu (
        .A(A),             // 操作数A
        .B(B),             // 操作数B
        .ALUOp(aluop),     // ALU操作码
        .C(calout),        // ALU运算结果
        .Zero(Zero)        // 零标志
    );

    // 数据存储器（DM）
    dm U_DM(
        .clk(Clk_CPU),     // CPU时钟
        .DMWr(DMWr),       // 写使能
        .addr(dm_addr),    // 地址
        .din(dm_din),      // 写入数据
        .DMType(DMType),   // 访问类型
        .dout(dm_dout)     // 读出数据
    );

    // 16位数码管显示模块
    seg7x16 u_seg7x16(
        .clk_scan(clk_scan),   // 扫描时钟（1kHz）
        .rstn(rstn),           // 复位信号（低有效）
        .i_data(display_data), // 显示数据（64位=8个数码管）
        .disp_mode(sw_i[0]),   // 显示模式：0=静态，1=动画
        .o_seg(disp_seg_o),    // 段选信号输出
        .o_sel(disp_an_o)      // 位选信号输出
    );

// ==================== 十二、寄存器堆(RF)控制逻辑 ====================
    // reg_addr 更新逻辑（时序逻辑，RF调试模式）
    always @(posedge clk_frame or negedge rstn) begin
        if (!rstn) begin
            reg_addr <= 5'd0;
        end else if (sw_i[13] && sw_i[1]) begin  // RF调试模式
            reg_addr <= (reg_addr == 31) ? 5'd0 : reg_addr + 1'b1;
        end
    end

    // reg_data 读取逻辑（组合逻辑）
    always @(*) begin
        if (sw_i[13] && sw_i[1]) begin  // RF调试模式
            reg_data = RD1;  // 通过RF模块的输出端口读取
        end else begin
            reg_data = 32'd0;
        end
    end

    // A1_x10 和 A2_x2 选择逻辑：CPU模式下始终读取x2栈指针和x10寄存器
    assign A1_x10 = sw_i[14] ? 5'd2 : 5'd0;   // 读取x2栈指针
    assign A2_x2 = sw_i[14] ? 5'd10 : 5'd0;  // 读取x10

    // RF地址和写回数据选择逻辑
    always @(*) begin
        // 默认值
        A3 = 5'd0;
        A1 = 5'd0;
        A2 = 5'd0;
        wd = 32'd0;
        
        // ============ RF 模式：SW13 = 1 ============
        if (sw_i[13] && !sw_i[1]) begin      // RF模式并且正常模式
            A3 = sw_i[12:8];                  // 写地址（开关12~8）
            wd = {28'b0, sw_i[7:4]};          // 写数据（明确零扩展到32位）
        end 
        else if (sw_i[13] && sw_i[1]) begin   // RF调试模式
            A1 = reg_addr;                    // 通过A1读取寄存器值
        end
        // ============ ALU 模式：SW12 = 1 ============
        else if (sw_i[12] && !sw_i[1]) begin  // ALU正常模式
            // 无论sw_i[2]是什么值，都需要设置A1和A2来读取寄存器
            A1 = sw_i[10:8]; 
            A2 = sw_i[7:5]; 
            // 当sw_i[2]=1时，才设置写地址和写数据
            if(sw_i[2]) begin                 // ALU计算并写寄存器
                A3 = sw_i[10:8];
                wd = calout;
            end
        end
        // ============ CPU 正常执行模式：SW14=1 ============
        else if (sw_i[14]) begin
            // 从指令中提取寄存器地址
            A1 = instr[19:15];  // rs1
            A2 = instr[24:20];  // rs2
            A3 = instr[11:7];   // rd
            // 写回数据选择
            case (WDSel)
                `WDSel_FromALU: wd = (instr[6:0] == 7'b0110111) ? immout : calout;  // LUI直接使用immout，其他从ALU
                `WDSel_FromMEM: wd = dm_dout;    // 从数据存储器读回
                `WDSel_FromPC:  wd = PC_plus4;   // JAL/JALR：从PC+4写回
                default:         wd = 32'b0;
            endcase
        end
    end

    // RFwr 统一控制逻辑
    assign RFwr = (sw_i[13] && !sw_i[1]) ? sw_i[3] :           // RF正常模式：手动控制
                  (sw_i[12] && !sw_i[1] && sw_i[2]) ? 1'b1 :   // ALU正常模式：写使能
                  (sw_i[14]) ? ctrl_RegWrite :                 // CPU正常执行模式：SW14=1，使用ctrl信号
                  1'b0;  // 其他模式不写寄存器

// ==================== 十三、ALU控制逻辑 ====================
    // alu_addr 更新逻辑（时序逻辑，ALU调试模式）
    always @(posedge clk_frame or negedge rstn) begin
        if (!rstn) begin
            alu_addr <= 3'd1;
        end else if (sw_i[12] && sw_i[1]) begin  // ALU调试模式
            alu_addr <= (alu_addr == 3'd5) ? 3'd1 : alu_addr + 3'd1;
        end
    end

    // ALU数据选择逻辑（组合逻辑）
    always @(*) begin
        // 默认值
        A = 32'd0;
        B = 32'd0;
        aluop_manual = 5'd0;
        alu_disp_data = 32'hFFFF_FFFF;
        
        // ============ ALU 模式：SW12 = 1 ============
        if (sw_i[12] && sw_i[1]) begin  // ALU调试模式
            case (alu_addr)
                3'b001: alu_disp_data = RD1;              // 显示操作数A
                3'b010: alu_disp_data = RD2;              // 显示操作数B
                3'b011: alu_disp_data = calout;           // 显示ALU运算结果
                3'b100: alu_disp_data = {31'b0, Zero};    // 显示Zero标志
                default: alu_disp_data = 32'hFFFF_FFFF;
            endcase
        end 
        else if(sw_i[12] && !sw_i[1])begin  // ALU正常模式
            if(sw_i[2])begin                 // ALU计算并写寄存器
                A = RD1; 
                B = RD2; 
                aluop_manual = sw_i[4:3]; 
                alu_disp_data=calout;
            end
        end
        // ============ CPU 正常执行模式：SW14=1 ============
        else if (sw_i[14]) begin
            // AUIPC使用PC作为A操作数，其他指令使用RD1
            A = (instr[6:0] == 7'b0010111) ? PC : RD1;
            // B型指令使用RD2进行比较，其他指令根据ALUSrc选择
            B = (Branch) ? RD2 : ((ALUSrc) ? immout : RD2);
            // aluop 由 ctrl 模块驱动，这里不需要赋值
        end
    end

    // aluop 选择逻辑：根据模式选择使用ctrl的输出还是手动设置
    assign aluop = sw_i[14] ? ctrl_ALUOp : aluop_manual;

// ==================== 十四、分支判断逻辑 ====================
    // 根据BranchOp和ALU结果判断是否跳转
    // B型指令使用SUB进行rs1-rs2比较，calout = rs1 - rs2
    // Zero标志：calout == 0 即 rs1 == rs2
    // calout[31]：符号位，用于有符号比较
    wire branch_condition;
    assign branch_condition = (Branch && sw_i[14]) ? 
        ((BranchOp == 3'b000) ? Zero :                    // BEQ: rs1 == rs2
         (BranchOp == 3'b001) ? ~Zero :                   // BNE: rs1 != rs2
         (BranchOp == 3'b100) ? (~Zero & calout[31]) :    // BLT: rs1 < rs2 (有符号)
         (BranchOp == 3'b101) ? (Zero | ~calout[31]) :    // BGE: rs1 >= rs2 (有符号)
         (BranchOp == 3'b110) ? (RD1 < RD2) :             // BLTU: rs1 < rs2 (无符号)
         (BranchOp == 3'b111) ? (RD1 >= RD2) :            // BGEU: rs1 >= rs2 (无符号)
         1'b0) : 1'b0;
    assign BranchTaken = branch_condition;

// ==================== 十五、数据存储器(DM)控制逻辑 ====================
    // dm_addr_reg 更新逻辑（时序逻辑，用于调试模式）
    always @(posedge clk_frame or negedge rstn) begin
        if (!rstn) begin
            dm_addr_reg <= 10'd0;
        end else if (sw_i[11] && sw_i[1]) begin  // DM调试模式：循环显示
            dm_addr_reg <= (dm_addr_reg == DM_DATA_NUM - 1) ? 10'd0 : dm_addr_reg + 1'b1;
        end else if (sw_i[11] && !sw_i[1]) begin  // DM正常模式：手动指定地址
            dm_addr_reg <= {7'b0, sw_i[10:8]};
        end else begin
            dm_addr_reg <= 10'd0;
        end
    end

    // dm_addr 选择逻辑：单周期模式使用ALU结果，其他模式使用手动地址
    assign dm_addr = sw_i[14] ? calout[9:0] : dm_addr_reg;

    // dmem_data 读取逻辑（组合逻辑）
    always @(*) begin
        if (sw_i[11]) begin
            dmem_data = dm_dout;
        end else begin
            dmem_data = 32'hFFFFFFFF;
        end
    end

    // DM控制信号逻辑（组合逻辑）
    always @(*) begin
        // 默认值（避免综合器报警）
        dm_din_manual = 32'd0;
        DMWr_manual = 1'b0;
        DMType_manual = 3'b000;
        // ============ DM 模式：SW11 = 1 ============
        if (sw_i[11] && !sw_i[1]) begin  // 手动指定地址显示
            DMWr_manual = sw_i[2];               // 写使能（开关2）
            dm_din_manual = {29'b0, sw_i[7:5]};  // 写入数据（开关7~5，扩展为32位）
            DMType_manual = {1'b0, sw_i[4:3]};   // 访问类型（开关4~3，扩展为3位）
        end
    end

    // dm_din 选择逻辑：单周期模式使用RD2，其他模式使用手动数据
    assign dm_din = sw_i[14] ? RD2 : dm_din_manual;

    // DMWr 和 DMType 选择逻辑：根据模式选择使用ctrl的输出还是手动设置
    assign DMWr = sw_i[14] ? ctrl_MemWrite : DMWr_manual;
    assign DMType = sw_i[14] ? ctrl_DMType : DMType_manual;

endmodule
