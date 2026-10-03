-- Translate a 32-bit machine instruction into register numbers and controls.
-- Assembly names such as "addi" are for people; hardware sees these bit fields.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;

-- First milestone: exactly ADD, SUB, ADDI, and LUI.
-- All other instruction encodings are rejected rather than silently executed.
entity decoder is
  port (instruction : in word_t; decoded : out decoded_instruction_t);
end entity;

architecture rtl of decoder is
begin
  process(all)
    variable d : decoded_instruction_t;
  begin
    -- Start with safe defaults. A recognized encoding overrides them below.
    -- Assigning every field on every evaluation prevents accidental storage.
    d.kind := INS_ILLEGAL;
    -- R-type: [funct7:31..25][rs2:24..20][rs1:19..15]
    --         [funct3:14..12][rd:11..7][opcode:6..0].
    -- For ADDI/LUI some source fields overlap constants and are simply unused.
    d.rs1 := to_integer(unsigned(instruction(19 downto 15)));
    d.rs2 := to_integer(unsigned(instruction(24 downto 20)));
    d.rd := to_integer(unsigned(instruction(11 downto 7)));
    d.immediate := (others => '0');
    d.alu_op := ALU_ADD;
    case instruction(6 downto 0) is
      when "0110011" =>
        -- Register + register: funct3/funct7 distinguish ADD from SUB.
        -- Checking both also prevents MUL or shifts from being mistaken for ADD.
        if instruction(14 downto 12) = "000" then
          if instruction(31 downto 25) = "0000000" then
            d.kind := INS_ADD;
          elsif instruction(31 downto 25) = "0100000" then
            d.kind := INS_SUB;
            d.alu_op := ALU_SUB;
          end if;
        end if;
      when "0010011" =>
        -- ADDI uses a signed 12-bit constant, ranging from -2048 to 2047.
        if instruction(14 downto 12) = "000" then
          d.kind := INS_ADDI;
          -- Sign extension copies bit 31 into the extra high bits: -1 stays -1.
          d.immediate := std_logic_vector(resize(signed(instruction(31 downto 20)), 32));
        end if;
      when "0110111" =>
        -- LUI places its 20-bit constant in bits 31..12; low 12 bits become zero.
        d.kind := INS_LUI;
        d.immediate := instruction(31 downto 12) & x"000";
      when others => null;
    end case;
    decoded <= d;
  end process;
end architecture;
