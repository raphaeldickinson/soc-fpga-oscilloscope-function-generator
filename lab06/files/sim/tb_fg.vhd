library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_fg is end tb_fg;

architecture sim of tb_fg is
    constant T : time := 20 ns;
    signal clk : std_logic := '0';
    signal resetn, enable, waveSel : std_logic := '0';
    signal freq : std_logic_vector(19 downto 0) := (others => '0');
    signal idx : std_logic_vector(5 downto 0);
    signal duty : std_logic_vector(8 downto 0);
    signal pwm : std_logic;
    signal cycles : natural := 0;
    signal wraps : natural := 0;
    signal lastWrapCycle, firstWrapCycle : natural := 0;
    signal prevIdx : std_logic_vector(5 downto 0) := (others => '0');
    signal countWraps : boolean := false;
begin
    clk <= not clk after T/2;
    dut: entity work.fgChannel port map (clk, resetn, enable, waveSel, freq, idx, duty, pwm);

    process(clk) begin
        if rising_edge(clk) then
            cycles <= cycles + 1;
            prevIdx <= idx;
            if not countWraps then
                wraps <= 0;
            elsif prevIdx = "111111" and idx = "000000" then
                if wraps = 0 then firstWrapCycle <= cycles; end if;
                lastWrapCycle <= cycles;
                wraps <= wraps + 1;
            end if;
        end if;
    end process;

    process
        procedure measure(f : natural; nPeriods : natural) is
            variable avg : real;
        begin
            freq <= std_logic_vector(to_unsigned(f, 20));
            enable <= '0'; wait until rising_edge(clk); wait until rising_edge(clk);
            enable <= '1';
            countWraps <= true;
            wait until rising_edge(clk);
            wait until wraps = nPeriods + 1;
            avg := real(lastWrapCycle - firstWrapCycle) / real(nPeriods);
            report "f = " & integer'image(f) & " Hz: average period " & real'image(avg) &
                   " clocks, expected " & real'image(50.0e6 / real(f)) &
                   " -> measured f = " & real'image(50.0e6 / avg) & " Hz";
            countWraps <= false;
        end procedure;
        variable startCycle : natural;
        variable highs : natural;
    begin
        resetn <= '0'; wait for 5*T; resetn <= '1';
        -- 1 Hz: the first table step must come exactly 781,250 clocks after enable
        freq <= std_logic_vector(to_unsigned(1, 20));
        wait until rising_edge(clk); enable <= '1';
        wait until rising_edge(clk); startCycle := cycles;
        wait until idx = "000001";
        report "1 Hz: first table step after " & integer'image(cycles - startCycle) & " clocks (expect 781250, one period = 64 x that = 50,000,000)";
        measure(1000, 20);
        measure(12345, 100);
        measure(997, 5);
        measure(3, 1);
        -- sinc table and disable
        waveSel <= '1'; freq <= std_logic_vector(to_unsigned(1000, 20));
        wait until idx = "100000"; wait until rising_edge(clk); wait until rising_edge(clk);
        report "sinc at index 32: duty = " & integer'image(to_integer(unsigned(duty))) & " (expect 255)";
        enable <= '0';
        wait for 20 us;
        highs := 0;
        for i in 1 to 2000 loop wait until rising_edge(clk); if pwm = '1' then highs := highs + 1; end if; end loop;
        report "disabled: duty = " & integer'image(to_integer(unsigned(duty))) & ", pwm high for " & integer'image(highs) & " of 2000 clocks (expect 0)";
        finish;
    end process;
end sim;
