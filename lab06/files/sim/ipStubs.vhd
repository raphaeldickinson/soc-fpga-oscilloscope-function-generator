-- Simulation-only stand-ins for the Vivado IP cores used inside the scope.
-- clk_wiz_0: slow pixel clock (the video logic only has to run, not be exact)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
entity clk_wiz_0 is
    PORT( clk_out1: out STD_LOGIC; clk_out2: out STD_LOGIC; resetn: in STD_LOGIC;
          locked: out STD_LOGIC; clk_in1: in STD_LOGIC);
end clk_wiz_0;
architecture sim of clk_wiz_0 is
    signal c : STD_LOGIC := '0';
begin
    c <= not c after 50 ns when resetn = '1' else '0';      -- 10 MHz
    clk_out1 <= c;
    clk_out2 <= '0';
    locked <= '1' after 1 us when resetn = '1' else '0';
end sim;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
entity blk_mem_gen_0 is
  PORT ( clka : IN STD_LOGIC; ena : IN STD_LOGIC; wea : IN STD_LOGIC_VECTOR(0 DOWNTO 0);
         addra : IN STD_LOGIC_VECTOR(9 DOWNTO 0); dina : IN STD_LOGIC_VECTOR(15 DOWNTO 0);
         clkb : IN STD_LOGIC; enb : IN STD_LOGIC; addrb : IN STD_LOGIC_VECTOR(9 DOWNTO 0);
         doutb : OUT STD_LOGIC_VECTOR(15 DOWNTO 0));
end blk_mem_gen_0;
architecture sim of blk_mem_gen_0 is
    type mem_t is array (0 to 1023) of STD_LOGIC_VECTOR(15 downto 0);
    signal mem : mem_t := (others => (others => '0'));
    signal q1 : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
begin
    process(clka) begin
        if rising_edge(clka) then
            if ena = '1' and wea(0) = '1' then mem(to_integer(unsigned(addra))) <= dina; end if;
        end if;
    end process;
    process(clkb) begin
        if rising_edge(clkb) then
            if enb = '1' then q1 <= mem(to_integer(unsigned(addrb))); doutb <= q1; end if;
        end if;
    end process;
end sim;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
entity hdmi_tx_0 is
    PORT ( pix_clk, pix_clkx5, pix_clk_locked, rst : in STD_LOGIC;
           red, green, blue : in STD_LOGIC_VECTOR(7 downto 0);
           hsync, vsync, vde : in STD_LOGIC;
           aux0_din, aux1_din, aux2_din : in STD_LOGIC_VECTOR(3 downto 0);
           ade : in STD_LOGIC;
           TMDS_CLK_P, TMDS_CLK_N : out STD_LOGIC;
           TMDS_DATA_P, TMDS_DATA_N : out STD_LOGIC_VECTOR(2 downto 0));
end hdmi_tx_0;
architecture sim of hdmi_tx_0 is
begin
    TMDS_CLK_P <= pix_clk; TMDS_CLK_N <= not pix_clk;
    TMDS_DATA_P <= hsync & vsync & vde; TMDS_DATA_N <= not (hsync & vsync & vde);
end sim;
