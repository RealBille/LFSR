-- MIT License
-- 
-- Copyright (c) 2022 Alexander Bille
-- 
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
-- 
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
-- 
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
---------------------------------------------------------------------------------------------------
--	Project:			      Linear Feedback Shift Rregister - Configurable
--  Module:             LFSR
--  Author:             Alexander Bille
--  Date:               15/06-2022
--  Version:            1.0
--	Company/ Institute:	DTU
--
-- Description: CRC/LFSR (bit-serial) with RefIn/RefOut support
-- - Synthesizable, single-state-write per clock.
-- - Works for MSB-first (RefIn=false) and LSB-first (RefIn=true).
-- - Finalization: optional RefOut and XorOut.
-- - Residue comparison performed AFTER finalization (matches most specs).
--
-- Example configs:
--   * CRC-8/BLUETOOTH:
--       WIDTH_GENERIC         = 8
--       POLYNOMIAL_GENERIC    = x"A7"     -- generator: x^8 + x^7 + x^5 + x^2 + x + 1
--       INITIAL_VALUE_GENERIC = x"00"
--       XOR_OUT_VALUE_GENERIC = x"00"
--       RESIDUE_GENERIC       = x"00"
--       REF_IN_GENERIC        = true
--       REF_OUT_GENERIC       = true
--
--   * CRC-8/AUTOSAR:
--       WIDTH_GENERIC         = 8
--       POLYNOMIAL_GENERIC    = x"2F"     -- generator: x^8 + x^5 + x^3 + x^2 + 1
--       INITIAL_VALUE_GENERIC = x"FF"
--       XOR_OUT_VALUE_GENERIC = x"FF"
--       RESIDUE_GENERIC       = x"42"
--       REF_IN_GENERIC        = false
--       REF_OUT_GENERIC       = false
--
---------------------------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity lfsr is
  generic (
    WIDTH_GENERIC          : positive         := 8;     -- Bit width of the generator polynomial
    POLYNOMIAL_GENERIC     : std_logic_vector := x"A7"; -- Generator polynomial (e.g. 0xA7 (Bluetooth) or 0x2F (AUTOSAR))
    INITIAL_VALUE_GENERIC  : std_logic_vector := x"00"; -- Initial value of shift registers
    XOR_OUT_VALUE_GENERIC  : std_logic_vector := x"00"; -- Xor out value for calculating result
    RESIDUE_GENERIC        : std_logic_vector := x"00"; -- residue AFTER finalization
    REF_IN_GENERIC         : boolean          := true;  -- true = LSB-first (reflected input)
    REF_OUT_GENERIC        : boolean          := true   -- true = bit-reverse before XorOut
  );
  port (
    clk_in         : in  std_logic;            -- System clock
    reset_in       : in  std_logic;            -- async active-high reset to INITIAL_VALUE_GENERIC
    enable_in      : in  std_logic;            -- advance one bit when '1'
    data_in        : in  std_logic;            -- next input bit (order per REF_IN_GENERIC)
    -- Observability/Checking
    crc_reg_out    : out std_logic_vector(WIDTH_GENERIC-1 downto 0); -- raw internal register
    crc_final_out  : out std_logic_vector(WIDTH_GENERIC-1 downto 0); -- after RefOut + XorOut
    crc_error_out  : out std_logic                                   -- '0' when final = RESIDUE
  );
end lfsr;

architecture rtl of lfsr is

  -- Internal state register
  signal crc_reg : std_logic_vector(WIDTH_GENERIC-1 downto 0);

  -- -------- Helpers --------
  function bit_reverse(slv : std_logic_vector) return std_logic_vector is
    variable r : std_logic_vector(slv'range);
  begin
    for i in slv'range loop
      r(i) := slv(slv'low + slv'high - i);
    end loop;
    return r;
  end;

  -- Precompute reversed polynomial for LSB-first path.
  -- (We XOR this mask when feedback=1 in LSB-first mode.)
  constant POLY_LSBF : std_logic_vector(WIDTH_GENERIC-1 downto 0) :=
    bit_reverse(POLYNOMIAL_GENERIC);

  -- Finalization (combinational):
  -- Apply RefOut (if any), then XorOut.
  function finalize_crc(
    reg_val    : std_logic_vector;
    do_refout  : boolean;
    xor_mask   : std_logic_vector
  ) return std_logic_vector is
    variable v : std_logic_vector(reg_val'range);
  begin
    if do_refout then
      v := bit_reverse(reg_val);
    else
      v := reg_val;
    end if;
    return v xor xor_mask;
  end;

begin

  -- Expose internal/raw and finalized CRC continuously
  crc_reg_out   <= crc_reg;
  crc_final_out <= finalize_crc(crc_reg, REF_OUT_GENERIC, XOR_OUT_VALUE_GENERIC);

  -- Residue check AFTER finalization (matches AUTOSAR/Bluetooth residue definitions)
  crc_error_out <= '0' when (crc_final_out = RESIDUE_GENERIC) else '1';

  -- Core bit-serial update
  process(clk_in, reset_in)
    variable next_crc : std_logic_vector(WIDTH_GENERIC-1 downto 0);
    variable feedback : std_logic;
  begin
    if reset_in = '1' then
      crc_reg <= INITIAL_VALUE_GENERIC;

    elsif rising_edge(clk_in) then
      if enable_in = '1' then

        if REF_IN_GENERIC = false then
          -- =============== MSB-first (non-reflected) ===============
          -- feedback from MSB ⊕ incoming MSB-first bit
          feedback := crc_reg(WIDTH_GENERIC-1) xor data_in;

          -- shift left, insert 0 at LSB
          next_crc := crc_reg(WIDTH_GENERIC-2 downto 0) & '0';

          -- on feedback=1, XOR the standard (MSB-first) polynomial mask
          if feedback = '1' then
            next_crc := next_crc xor POLYNOMIAL_GENERIC;
          end if;

        else
          -- =============== LSB-first (reflected) ===============
          -- feedback from LSB ⊕ incoming LSB-first bit
          feedback := crc_reg(0) xor data_in;

          -- shift right, insert 0 at MSB
          next_crc := '0' & crc_reg(WIDTH_GENERIC-1 downto 1);

          -- on feedback=1, XOR the bit-reversed polynomial
          if feedback = '1' then
            next_crc := next_crc xor POLY_LSBF;
          end if;

        end if;

        -- Single state update at end of clock
        crc_reg <= next_crc;
      end if;
    end if;
  end process;

end rtl;
