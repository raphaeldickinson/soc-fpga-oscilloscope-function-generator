----------------------------------------------------------------------------------
-- Name:    Raphael Dickinson
-- Course:  EENG 484 - Advanced Digital Design
-- Lab:     Lab 6 - Software control of custom IP hardware
-- File:    signalMeasure.vhd
-- Date:    Fall 2026
--
-- Purp:    Peak-to-peak and frequency of one oscilloscope channel, measured
--          on every sample over a 1-second gate.  One instance per channel.
--
--          Peak-to-peak: the largest and smallest sample seen during the
--          gate.  At the gate pulse peakToPeak = max - min (AD7606 counts,
--          6553.6 counts per volt) and max / min start over.
--
--          Frequency: the input is assumed to be a sine wave.  Each time the
--          signal rises through its middle level (the middle of the previous
--          gate's max and min) one period is counted.  Hysteresis of 1/8 of
--          the previous peak-to-peak (at least MIN_HYSTERESIS counts) stops
--          noise near the middle from being counted twice.  The gate is 1 s
--          long, so the count is the frequency in Hz, to within 1 Hz.
--
--          maxValue / minValue are the largest and smallest samples of the
--          same gate (the live view shows them as Vmax / Vmin).
--
--          All results are updated together at every gate pulse.  The first
--          reading after the signal changes uses the old middle level and can
--          be off; the next one is right.
--
-- Documentation: <list any assistance you received here>
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity signalMeasure is
    generic ( MIN_HYSTERESIS : NATURAL := 128 );               -- counts, about 20 mV
    PORT ( clk : in STD_LOGIC;
           resetn : in STD_LOGIC;
           sampleValid : in STD_LOGIC;                         -- new sample this clock
           sample : in STD_LOGIC_VECTOR(15 downto 0);          -- 2's complement
           gate : in STD_LOGIC;                                -- one clock, once per second
           peakToPeak : out STD_LOGIC_VECTOR(16 downto 0);     -- counts, 0 .. 65535
           maxValue, minValue : out STD_LOGIC_VECTOR(15 downto 0);   -- counts, 2's complement
           frequencyHz : out STD_LOGIC_VECTOR(23 downto 0));   -- rising crossings per gate
end signalMeasure;

architecture behavior of signalMeasure is

    signal runMax, runMin : signed(15 downto 0) := (others => '0');
    signal haveSample : STD_LOGIC := '0';
    signal crossCount : unsigned(23 downto 0) := (others => '0');
    signal isAbove : STD_LOGIC := '0';
    signal middle : signed(15 downto 0) := (others => '0');
    signal hysteresis : unsigned(14 downto 0) := to_unsigned(MIN_HYSTERESIS, 15);
    signal peakToPeakReg : unsigned(16 downto 0) := (others => '0');
    signal maxReg, minReg : signed(15 downto 0) := (others => '0');
    signal frequencyReg : unsigned(23 downto 0) := (others => '0');

begin

    process(clk)
        variable s : signed(15 downto 0);
        variable mx, mn : signed(15 downto 0);
        variable have : STD_LOGIC;
        variable count : unsigned(23 downto 0);
        variable above : STD_LOGIC;
        variable upper, lower : signed(17 downto 0);
        variable pp : unsigned(16 downto 0);
        variable h : unsigned(14 downto 0);
    begin
        if rising_edge(clk) then
            if (resetn = '0') then
                runMax <= (others => '0');
                runMin <= (others => '0');
                haveSample <= '0';
                crossCount <= (others => '0');
                isAbove <= '0';
                middle <= (others => '0');
                hysteresis <= to_unsigned(MIN_HYSTERESIS, 15);
                peakToPeakReg <= (others => '0');
                maxReg <= (others => '0');
                minReg <= (others => '0');
                frequencyReg <= (others => '0');
            else
                mx := runMax;
                mn := runMin;
                have := haveSample;
                count := crossCount;
                above := isAbove;

                -- New sample: update max / min and look for a rising crossing
                if (sampleValid = '1') then
                    s := signed(sample);
                    if (have = '0') then
                        mx := s;
                        mn := s;
                        have := '1';
                    else
                        if (s > mx) then mx := s; end if;
                        if (s < mn) then mn := s; end if;
                    end if;

                    upper := resize(middle, 18) + signed(resize(hysteresis, 18));
                    lower := resize(middle, 18) - signed(resize(hysteresis, 18));
                    if (above = '0' and resize(s, 18) > upper) then
                        above := '1';
                        count := count + 1;                 -- one more period
                    elsif (above = '1' and resize(s, 18) < lower) then
                        above := '0';
                    end if;
                end if;

                -- End of the gate: publish the results and start over
                if (gate = '1') then
                    if (have = '1') then
                        pp := unsigned(resize(mx, 17) - resize(mn, 17));
                        peakToPeakReg <= pp;
                        maxReg <= mx;
                        minReg <= mn;
                        middle <= resize(shift_right(resize(mx, 17) + resize(mn, 17), 1), 16);
                        h := resize(shift_right(pp, 3), 15);
                        if (h < MIN_HYSTERESIS) then
                            h := to_unsigned(MIN_HYSTERESIS, 15);
                        end if;
                        hysteresis <= h;
                    else
                        peakToPeakReg <= (others => '0');
                        maxReg <= (others => '0');
                        minReg <= (others => '0');
                    end if;
                    frequencyReg <= count;
                    count := (others => '0');
                    have := '0';
                end if;

                runMax <= mx;
                runMin <= mn;
                haveSample <= have;
                crossCount <= count;
                isAbove <= above;
            end if;
        end if;
    end process;

    peakToPeak <= STD_LOGIC_VECTOR(peakToPeakReg);
    maxValue <= STD_LOGIC_VECTOR(maxReg);
    minValue <= STD_LOGIC_VECTOR(minReg);
    frequencyHz <= STD_LOGIC_VECTOR(frequencyReg);

end behavior;
