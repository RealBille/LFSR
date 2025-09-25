library IEEE;
  use IEEE.STD_LOGIC_1164.ALL;

entity lfsr_tb is
end lfsr_tb;

architecture Behavioral of lfsr_tb is

  signal clk        : std_logic;
  signal reset      : std_logic;
  signal data       : std_logic;
  signal crc_error  : std_logic;
  signal crc_reg    : std_logic_vector(7 downto 0);
  signal crc_final  : std_logic_vector(7 downto 0);
  signal enable     : std_logic;
  
  constant CLK_PERIOD : time := 1 ns;
  
  constant INPUT_DATA            : std_logic_vector(31 downto 0) := b"1111_1011_1000_0000_0000_0000_1101_1011";
  constant INPUT_DATA_8AUTOSAR   : std_logic_vector(39 downto 0) := x"12_34_56_78_E3";
  constant INPUT_DATA_8BLUETOOTH : std_logic_vector(39 downto 0) := x"12_34_56_78_A4";
  
begin
  -- Autosar
  --uut : entity work.lfsr
  --  generic map (
  --    WIDTH_GENERIC          => 8,
  --    POLYNOMIAL_GENERIC     => x"2F", -- b"100111"
  --    INITIAL_VALUE_GENERIC  => x"FF", -- b"100101"
  --    RESIDUE_GENERIC        => x"42", -- b"000000"
  --    XOR_OUT_VALUE_GENERIC  => x"FF", -- b"000000"
  --    REF_IN_GENERIC         => false,
  --    REF_OUT_GENERIC        => false
  --  )
  --  port map ( 
  --    clk_in        => clk,
  --    reset_in      => reset,
  --    enable_in     => enable,
  --    data_in       => data,
  --    -- Observability/Checking  
  --    crc_reg_out   => crc_reg,
  --    crc_final_out => crc_final,
  --    crc_error_out => crc_error
  --  );
  
  -- Bluetooth
  uut : entity work.lfsr
    generic map (
      WIDTH_GENERIC          => 8,
      POLYNOMIAL_GENERIC     => x"A7", -- b"100111"
      INITIAL_VALUE_GENERIC  => x"00", -- b"100101"
      RESIDUE_GENERIC        => x"00", -- b"000000"
      XOR_OUT_VALUE_GENERIC  => x"00", -- b"000000"
      REF_IN_GENERIC         => true,
      REF_OUT_GENERIC        => true
    )
    port map ( 
      clk_in        => clk,
      reset_in      => reset,
      enable_in     => enable,
      data_in       => data,
      -- Observability/Checking  
      crc_reg_out   => crc_reg,
      crc_final_out => crc_final,
      crc_error_out => crc_error
    );

    

  --uut : entity work.lfsr
  --  generic map (
  --    WIDTH_GENERIC          => 6,
  --    POLYNOMIAL_GENERIC     => b"100111",
  --    INITIAL_VALUE_GENERIC  => b"100101",
  --    RESIDUE_GENERIC        => b"000000",
  --    XOR_OUT_VALUE_GENERIC  => b"000000",
  --    REF_IN_GENERIC         => false,
  --    REF_OUT_GENERIC        => false
  --  )
  --  port map ( 
  --    clk_in        => clk,
  --    reset_in      => reset,
  --    enable_in     => enable,
  --    data_in       => data,
  --    crc_error_out => crc_error
  --  );

  system_clock : process is
  begin
    clk <= '1';
    wait for CLK_PERIOD / 2;
    clk <= '0';
    wait for CLK_PERIOD / 2;
  end process system_clock;
  
  tb : process is
  begin
    
    reset <= '1';
    enable <= '0';
    data  <= '0';
    
    wait for CLK_PERIOD * 10;
    
    reset <= '0';
    wait for CLK_PERIOD * 10;
    enable <= '1';
    
    --for I in 39 downto 0 loop
    --
    --  data <= INPUT_DATA_8AUTOSAR(I);
    --  wait for CLK_PERIOD;
    --
    --end loop;
    
    for I in 39 downto 0 loop
    
      data <= INPUT_DATA_8BLUETOOTH(I);
      wait for CLK_PERIOD;
    
    end loop;
    
    --for I in 31 downto 0 loop
    --
    --  data <= INPUT_DATA(I);
    --  wait for CLK_PERIOD;
    --
    --end loop;

    data <= '0';
    enable <= '0';
    
    wait for CLK_PERIOD * 20;
    wait;
    
  end process tb;


end Behavioral;