`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/11/07 18:35:47
// Design Name: 
// Module Name: seg7x16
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


module seg7x16(
    input clk_scan,
    input rstn,
    input disp_mode,      
    input [63:0] i_data,  
    output [7:0] o_seg,
    output [7:0] o_sel
);

    reg [2:0] addr;
    always @(posedge clk_scan or negedge rstn)
        if (!rstn) addr <= 0;
        else addr <= addr + 1'b1;

    reg [7:0] sel_r;
    always @(*) begin
        case (addr)
            3'd0: sel_r = 8'b11111110;
            3'd1: sel_r = 8'b11111101;
            3'd2: sel_r = 8'b11111011;
            3'd3: sel_r = 8'b11110111;
            3'd4: sel_r = 8'b11101111;
            3'd5: sel_r = 8'b11011111;
            3'd6: sel_r = 8'b10111111;
            3'd7: sel_r = 8'b01111111;
        endcase
    end

    reg [7:0] seg_data;
    always @(*) begin
        if (disp_mode == 1'b0) begin  
            case (addr)
                3'd0: seg_data = i_data[3:0];
                3'd1: seg_data = i_data[7:4];
                3'd2: seg_data = i_data[11:8];
                3'd3: seg_data = i_data[15:12];
                3'd4: seg_data = i_data[19:16];
                3'd5: seg_data = i_data[23:20];
                3'd6: seg_data = i_data[27:24];
                3'd7: seg_data = i_data[31:28];
            endcase
        end
        else begin 
            case (addr)
                3'd0: seg_data = i_data[7:0];
                3'd1: seg_data = i_data[15:8];
                3'd2: seg_data = i_data[23:16];
                3'd3: seg_data = i_data[31:24];
                3'd4: seg_data = i_data[39:32];
                3'd5: seg_data = i_data[47:40];
                3'd6: seg_data = i_data[55:48];
                3'd7: seg_data = i_data[63:56];
            endcase
        end
    end

    reg [7:0] seg_r;
    always @(*) begin
        if (disp_mode == 1'b0) begin
            case (seg_data)
                4'h0 : seg_r = 8'hC0;
                4'h1 : seg_r = 8'hF9;
                4'h2 : seg_r = 8'hA4;
                4'h3 : seg_r = 8'hB0;
                4'h4 : seg_r = 8'h99;
                4'h5 : seg_r = 8'h92;
                4'h6 : seg_r = 8'h82;
                4'h7 : seg_r = 8'hF8;
                4'h8 : seg_r = 8'h80;
                4'h9 : seg_r = 8'h90;
                4'hA : seg_r = 8'h88;
                4'hB : seg_r = 8'h83;
                4'hC : seg_r = 8'hC6;
                4'hD : seg_r = 8'hA1;
                4'hE : seg_r = 8'h86;
                4'hF : seg_r = 8'h8E;
                default: seg_r = 8'hFF;
            endcase
        end else begin
            seg_r = seg_data;  
        end
    end

    assign o_sel = sel_r;
    assign o_seg = seg_r;

endmodule
