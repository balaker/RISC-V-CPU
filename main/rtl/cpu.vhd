-- Top-level wiring and datapath: follow one instruction through the case below.
-- All clocked modules see the OLD state on an edge and update together afterward.
-- That is why the register file writes on the same WRITEBACK edge as retirement.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;

-- Multicycle CPU. Instruction memory transfers on a rising edge when both
-- instruction_valid and instruction_ready are high. Address stays stable
-- while a request waits. There is no HALT opcode: the testbench stops at a PC.
entity cpu is
  port (
    clk, reset : in std_logic; -- Reset is sampled at a rising clock edge.
    -- Instruction-memory handshake: transfer on an edge with valid AND ready.
    instruction_valid : out std_logic;
    instruction_address : out word_t;
    instruction_ready : in std_logic;
    instruction_data : in word_t;
    -- Debug/test outputs: "retire" means an instruction has finished.
    -- Other retire_* outputs are meaningful only while retire_valid = '1'.
    retire_valid : out std_logic;
    retire_pc, retire_instruction : out word_t;
    retire_write_enable : out std_logic;
    retire_rd : out reg_index_t;
    retire_data : out word_t
  );
end entity;

architecture rtl of cpu is
  signal state : cpu_state_t;
  -- pc is a BYTE address. instruction_pc remembers the fetched address for tracing.
  signal pc, instruction_pc, instruction_register : word_t := (others => '0');
  signal decoded : decoded_instruction_t;
  signal register_a, register_b : word_t;
  -- Intermediate registers carry values between clock cycles.
  signal operand_a, operand_b, execution_result : word_t := (others => '0');
  signal alu_b : word_t := (others => '0');
  signal alu_result : word_t;
  signal register_write_enable : std_logic;
begin
  control : entity work.controller
    port map (clk => clk, reset => reset,
              instruction_ready => instruction_ready, state => state);
  decode_instruction : entity work.decoder
    port map (instruction => instruction_register, decoded => decoded);
  registers : entity work.register_file port map (
    clk => clk, reset => reset, write_enable => register_write_enable,
    read_addr_a => decoded.rs1, read_addr_b => decoded.rs2,
    write_addr => decoded.rd, write_data => execution_result,
    read_data_a => register_a, read_data_b => register_b);
  arithmetic : entity work.alu
    port map (a => operand_a, b => alu_b, op => decoded.alu_op, result => alu_result);

  -- These assignments run continuously; they describe wires and multiplexers.
  instruction_valid <= '1' when state = FETCH and reset = '0' else '0';
  instruction_address <= pc;
  register_write_enable <= '1' when state = WRITEBACK and reset = '0'
                           and decoded.kind /= INS_ILLEGAL else '0';
  -- ADDI selects a constant instead of the second source register.
  alu_b <= decoded.immediate when decoded.kind = INS_ADDI else operand_b;

  process(clk)
  begin
    if rising_edge(clk) then
      -- Retirement outputs are registered and refer to the completed instruction.
      retire_valid <= '0';
      retire_write_enable <= '0';
      if reset = '1' then
        -- Reset restarts the program at address zero and cancels any fetch.
        pc <= (others => '0');
        instruction_pc <= (others => '0');
        instruction_register <= (others => '0');
        operand_a <= (others => '0'); operand_b <= (others => '0');
        execution_result <= (others => '0');
        retire_pc <= (others => '0'); retire_instruction <= (others => '0');
        retire_rd <= 0; retire_data <= (others => '0');
      else
        case state is
          when FETCH =>
            -- Latch memory data only on an accepted request; otherwise hold still.
            if instruction_ready = '1' then
              assert pc(1 downto 0) = "00"
                report "Misaligned instruction address" severity failure;
              instruction_pc <= pc;
              instruction_register <= instruction_data;
            end if;
          when DECODE =>
            -- Unsupported instructions stop simulation, rather than fake a result.
            assert decoded.kind /= INS_ILLEGAL
              report "Unsupported instruction 0x" & to_hstring(instruction_register) &
                     " at PC 0x" & to_hstring(instruction_pc) severity failure;
            operand_a <= register_a;
            operand_b <= register_b;
          when EXECUTE =>
            -- LUI loads a constant directly; the other three instructions use ALU.
            if decoded.kind = INS_LUI then
              execution_result <= decoded.immediate;
            else
              execution_result <= alu_result;
            end if;
          when WRITEBACK =>
            -- Each instruction occupies four bytes. There are no jumps yet.
            -- The register file saves execution_result at this same clock edge.
            pc <= std_logic_vector(unsigned(instruction_pc) + 4);
            retire_valid <= '1';
            retire_pc <= instruction_pc;
            retire_instruction <= instruction_register;
            retire_rd <= decoded.rd;
            retire_data <= execution_result;
            if decoded.rd /= 0 then retire_write_enable <= '1'; end if;
        end case;
      end if;
    end if;
  end process;
end architecture;
