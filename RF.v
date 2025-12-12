`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/11/07 19:48:00
// Design Name: 
// Module Name: RF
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


module RF(
    input clk,
    input  rst, //reset signal
    input  RFWr,  //Rfwrite = mem2reg
    input  [15:0] sw_i,        //sw_i[15]---sw_i[0]
    input  [4:0] A1, A2, A3,  // Register Num
    input  [4:0] A1_x10,      // 额外的读地址（用于读取x2栈指针）
    input  [4:0] A2_x2,       // 额外的读地址（用于读取x10）
    input  [31:0] WD, //Write data
    output [31:0] RD1, RD2, //Data output port
    output [31:0] RD1_x10,   // x2栈指针的读出数据
    output [31:0] RD2_x2     // x10寄存器的读出数据
    );
    reg [31:0] rf[31:0];
    integer i;
    always @(posedge clk or negedge rst) begin
        if(!rst)begin
           for(i=0;i<32;i = i+1)
              if(i==1)begin
                rf[i] <= 84;
              end
              else if(i==2)begin
                rf[i] <= 32'h12345678;
              end else if(i==10)begin
                rf[i] <= 4;
              end else begin 
                rf[i] <=i;
              end
        end
        else if (RFWr) begin    
            if (A3 != 0) begin                      // x0 ������д
                rf[A3] <= WD;
            end
        end
    end
    
    assign RD1 = (A1 != 0) ? rf[A1] : 0;
    assign RD2 = (A2 != 0) ? rf[A2] : 0;
    assign RD1_x10 = (A1_x10 != 0) ? rf[A1_x10] : 0;
    assign RD2_x2 = (A2_x2 != 0) ? rf[A2_x2] : 0;
    
endmodule
