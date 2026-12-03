`timescale 1ns / 1ps
module ctrl_unit(
    input        clk,
    input        reset,
    input  [7:0] A,
    input  [7:0] instruction,          // = memory rd_data
    output reg [1:0] mux_pc_rd,        // 00:0  01:PC+1  10:A  11:rd_data
    output reg       mux_wr_addr,      // 0: addr 0   1: rd_data
    output reg       mux_wr_data,      // 0: A        1: PC+1
    output reg       pc_en,
    output reg       acc_en,
    output reg       fetch,            // read from program memory (256..511)
    output reg       small_address,    // use only addr[3:0] (registers r0..r15)
    output reg       wr_rd,            // 1 = memory write
    output reg [3:0] alu_ctrl,
    output reg io_en                   // IO step: with acc_en=1 -> IN, with acc_en=0 -> OUT
);

// IO encoding:  1111_xxx0 = OUT (O <= A)
//               1111_xxx1 = IN  (A <= I)      (0xFF is EXIT, decoded first)

parameter FETCH = 4'd0,  ALU = 4'd1,  STORE = 4'd2,  BRLINK = 4'd3,
          LDIND1 = 4'd4, LDIND2 = 4'd5, STIND1 = 4'd6, STIND2 = 4'd7,
          ALUI = 4'd8,   BRANCH_TAKEN = 4'd9, BRANCH_NOT_TAKEN = 4'd10,
          ALU_SHIFT = 4'd11, IO = 4'd12, EXIT = 4'd13;

reg [3:0] state, next_state;
reg [7:0] ir;     // instruction register (rd_data is overwritten every step)


//  STATE + INSTRUCTION REGISTER (advance on every cpu clock edge)

always @(posedge clk) begin
    if (reset) begin
        state <= FETCH;
        ir    <= 8'h00;
    end else begin
        state <= next_state;
        if (state == FETCH) ir <= instruction;
    end
end

//next_state logic
always @(*) begin
    next_state = FETCH;
    case (state)
        FETCH: begin
            if (instruction[7] == 1'b0)
                next_state = ALU;
            else begin
                case (instruction[7:4])
                    4'b1000: next_state = STORE;
                    4'b1001: next_state = BRLINK;
                    4'b1010: next_state = LDIND1;
                    4'b1011: next_state = STIND1;
                    4'b1100: next_state = ALUI;
                    4'b1101: begin
                        case (instruction[1:0])
                            2'b00:   next_state = BRANCH_TAKEN;
                            2'b10:   next_state = (A == 8'b0) ? BRANCH_TAKEN : BRANCH_NOT_TAKEN;
                            2'b11:   next_state = (A == 8'b0) ? BRANCH_NOT_TAKEN : BRANCH_TAKEN;
                            // reserved encoding: still skip the address byte
                            default: next_state = BRANCH_NOT_TAKEN;
                        endcase
                    end
                    4'b1110: next_state = ALU_SHIFT;
                    4'b1111: next_state = (instruction == 8'hFF) ? EXIT : IO;
                    default: next_state = FETCH;
                endcase
            end
        end
        ALU, STORE, BRLINK, ALUI, BRANCH_TAKEN,
        BRANCH_NOT_TAKEN, ALU_SHIFT, IO, LDIND2, STIND2: next_state = FETCH;
        LDIND1:  next_state = LDIND2;
        STIND1:  next_state = STIND2;
        EXIT:    next_state = EXIT;
        default: next_state = FETCH;
    endcase
end

//output
always @(*) begin
    case (state)

        FETCH: begin
            if (instruction[7] == 1'b0) begin              // ALU reg: read register
                mux_pc_rd = 2'b11; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                small_address = 1'b1; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
            end else begin
                case (instruction[7:4])
                    4'b1000: begin                         // ST: write A to register
                        mux_pc_rd = 2'b00; mux_wr_addr = 1'b1; mux_wr_data = 1'b0;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b1; wr_rd = 1'b1; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1001: begin                         // BRL: write PC+1 to register
                        mux_pc_rd = 2'b00; mux_wr_addr = 1'b1; mux_wr_data = 1'b1;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b1; wr_rd = 1'b1; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1010: begin                         // LDIND: read pointer register
                        mux_pc_rd = 2'b11; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b1; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1011: begin                         // STIND: read pointer register
                        mux_pc_rd = 2'b11; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b1; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1100: begin                         // ALUI: fetch immediate byte
                        mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
                        small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1101: begin                         // BRANCH: fetch address byte
                        mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
                        small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1110: begin                         // SHIFT: nothing yet
                        mux_pc_rd = 2'b00; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    4'b1111: begin                         // IO / EXIT: nothing yet
                        mux_pc_rd = 2'b00; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                    default: begin
                        mux_pc_rd = 2'b00; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
                        pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
                        small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
                    end
                endcase
            end
        end

        ALU: begin                                         // A = A op register
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b1; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = {1'b0, ir[6:4]};io_en=1'b0;
        end

        STORE: begin                                       // PC+1, fetch next
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        BRLINK: begin                                      // PC = A
            mux_pc_rd = 2'b10; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        LDIND1: begin                                      // read mem[pointer]
            mux_pc_rd = 2'b11; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        LDIND2: begin                                      // A = loaded value
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b1; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b0111;io_en=1'b0;
        end

        STIND1: begin                                      // mem[pointer] = A
            mux_pc_rd = 2'b00; mux_wr_addr = 1'b1; mux_wr_data = 1'b0;
            pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
            small_address = 1'b0; wr_rd = 1'b1; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        STIND2: begin                                      // PC+1, fetch next
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        ALUI: begin                                        // A = A op immediate
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b1; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = {1'b0, ir[2:0]};io_en=1'b0;
        end

        BRANCH_TAKEN: begin                                // PC = address byte
            mux_pc_rd = 2'b11; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        BRANCH_NOT_TAKEN: begin                            // skip address byte
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b0; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        ALU_SHIFT: begin                                   // ir[1:0]: 00 SL, 01 SR, 10 ASL, 11 ASR  ->  alu_ctrl 1000..1011
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = 1'b1; fetch = 1'b1;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = {2'b10, ir[1:0]};io_en=1'b0;
        end

        IO: begin                                          // ir[0]=1: IN (A <= I)   ir[0]=0: OUT (O <= A)
            mux_pc_rd = 2'b01; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b1; acc_en = ir[0]; fetch = 1'b1;    // acc loads only for IN
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b1;
        end

        EXIT: begin                                        // halt: nothing changes
            mux_pc_rd = 2'b00; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end

        default: begin
            mux_pc_rd = 2'b00; mux_wr_addr = 1'b0; mux_wr_data = 1'b0;
            pc_en = 1'b0; acc_en = 1'b0; fetch = 1'b0;
            small_address = 1'b0; wr_rd = 1'b0; alu_ctrl = 4'b1111;io_en=1'b0;
        end
    endcase
end
endmodule