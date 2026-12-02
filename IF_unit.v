module IF_unit(
    input clk,
    input reset,
    input stall,
    input[31:0] branchPC,
    input isBranchTaken,
    output reg[31:0] PC
);
    always@(posedge clk)
        begin
            if(reset)
                PC <= 32'b0;
            else if(!stall)
                begin
                    if(isBranchTaken)
                        PC <= branchPC;
                    else
                        PC <= PC + 32'd1;
                end
        end
endmodule
