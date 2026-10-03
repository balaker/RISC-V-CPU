-- The controller is the CPU's four-step sequencer (finite-state machine).
-- It chooses WHEN work happens; cpu.vhd performs that work.
library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;

entity controller is
  port (
    clk, reset : in std_logic;
    instruction_ready : in std_logic; -- Memory has an instruction available.
    state : out cpu_state_t           -- Current step, shared with the datapath.
  );
end entity;

architecture rtl of controller is
  signal current_state : cpu_state_t := FETCH;
begin
  state <= current_state; -- A continuous connection, not a software assignment.
  process(clk)
  begin
    if rising_edge(clk) then -- State changes only when the clock goes 0 -> 1.
      if reset = '1' then
        current_state <= FETCH;
      else
        case current_state is
          when FETCH =>
            -- Keep requesting the SAME instruction until memory responds.
            if instruction_ready = '1' then current_state <= DECODE; end if;
          -- Other states need exactly one clock cycle each.
          when DECODE => current_state <= EXECUTE;
          when EXECUTE => current_state <= WRITEBACK;
          when WRITEBACK => current_state <= FETCH;
        end case;
      end if;
    end if;
  end process;
end architecture;
