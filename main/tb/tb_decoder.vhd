-- Check instruction fields against hand-written examples, including bad encodings.
-- This is simulation code; it is not part of the CPU hardware.
library ieee;
use ieee.std_logic_1164.all;
use std.env.all;
use work.cpu_pkg.all;

entity tb_decoder is end entity;
architecture test of tb_decoder is
  signal instruction : word_t := (others => '0');
  signal decoded : decoded_instruction_t;
begin
  dut : entity work.decoder port map (instruction, decoded);
  process
    -- Apply one machine word, wait for combinational decoding, then check ALL fields.
    procedure check(code : word_t; kind : instruction_kind_t;
                    rs1, rs2, rd : reg_index_t; immediate : word_t; operation : alu_op_t) is
    begin
      instruction <= code; wait for 1 ns;
      assert decoded.kind = kind and decoded.rs1 = rs1 and decoded.rs2 = rs2
        and decoded.rd = rd and decoded.immediate = immediate and decoded.alu_op = operation
        report "Decode failed for 0x" & to_hstring(code) severity failure;
    end procedure;
    procedure check_illegal(code : word_t) is
    begin
      instruction <= code; wait for 1 ns;
      assert decoded.kind = INS_ILLEGAL
        report "Decoder accepted unsupported encoding 0x" & to_hstring(code) severity failure;
    end procedure;
  begin
    -- rs2 in ADDI (and rs1/rs2 in LUI) is an unused slice of the constant bits.
    -- We check those raw slices too, but cpu.vhd never uses them as operands.
    check(x"002081B3", INS_ADD, 1, 2, 3, x"00000000", ALU_ADD);
    check(x"40208233", INS_SUB, 1, 2, 4, x"00000000", ALU_SUB);
    check(x"FFF00293", INS_ADDI, 0, 31, 5, x"FFFFFFFF", ALU_ADD);
    check(x"800F8F93", INS_ADDI, 31, 0, 31, x"FFFFF800", ALU_ADD);
    check(x"7FF08313", INS_ADDI, 1, 31, 6, x"000007FF", ALU_ADD);
    check(x"ABCDE3B7", INS_LUI, 27, 28, 7, x"ABCDE000", ALU_ADD);
    -- Reject both invalid words and real instructions outside our small subset.
    check_illegal(x"00000000");
    check_illegal(x"FFFFFFFF");
    check_illegal(x"022081B3"); -- MUL: same opcode/funct3 as ADD, different funct7.
    check_illegal(x"002091B3"); -- SLL: valid RV32I, not in this milestone.
    check_illegal(x"00002083"); -- LW: not implemented yet.
    check_illegal(x"00001093"); -- SLLI: must not masquerade as ADDI.
    report "PASS: decoder fields, immediate boundaries, unsupported encodings" severity note;
    finish;
  end process;
end architecture;

