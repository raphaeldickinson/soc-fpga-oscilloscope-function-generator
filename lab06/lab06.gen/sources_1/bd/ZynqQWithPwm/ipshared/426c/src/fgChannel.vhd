----------------------------------------------------------------------------------
-- Name:    Raphael Dickinson
-- Course:  EENG 484 - Advanced Digital Design
-- Lab:     Lab 6 - Software control of custom IP hardware
-- File:    fgChannel.vhd
-- Date:    Fall 2026
--
-- Purp:    One channel of the function generator.  A phase accumulator steps
--          through a 64-entry look-up table (sine or sinc) and the table value
--          is the duty cycle of the enhancedPwm from Lab 5.  A low-pass filter
--          after the PWM pin turns the duty cycle into a voltage.
--
--          Exactly 1 Hz frequency resolution
--          ---------------------------------
--          The clock is 50 MHz.  50,000,000 = 64 x 781,250, so every clock
--              phaseFraction <= phaseFraction + frequencyHz
--          and when phaseFraction reaches 781,250 it wraps (781,250 is
--          subtracted) and the 6-bit table index moves to the next entry.
--          On average the index moves frequencyHz x 64 times per second, so
--          the 64-entry table is played exactly frequencyHz times per second.
--          frequencyHz is the frequency in Hz, so any whole number of Hz is
--          exact (as exact as the 50 MHz clock).  The largest frequency that
--          can be written is 781,249 Hz; the PWM and the filter limit the
--          useful range to a few kHz.
--
--          enable = '0' holds the index at 0 and drives the duty cycle to 0,
--          so the PWM pin stays low and the filter output is 0 V DC.
--
--          waveSelect: '0' sine, '1' sinc.  Both tables have 64 entries.
--              sine(i) = round(127.5 + 127.5 sin(2 pi i / 64))   (the Lab 5 table)
--              sinc(i) = sin(pi x) / (pi x), x = (i - 32) / 8, from -4 to 3.875,
--                        scaled so the lowest value is 0 and the peak is 255
--                        (0 V of the sinc lands on a duty cycle of 45)
--
-- Documentation: <list any assistance you received here>
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity fgChannel is
    PORT ( clk : in STD_LOGIC;
           resetn : in STD_LOGIC;
           enable : in STD_LOGIC;                               -- '0' = output 0 V DC
           waveSelect : in STD_LOGIC;                           -- '0' sine, '1' sinc
           frequencyHz : in STD_LOGIC_VECTOR(19 downto 0);      -- 0 .. 781,249 Hz
           lutIndex : out STD_LOGIC_VECTOR(5 downto 0);         -- for simulation / debug
           dutyCycle : out STD_LOGIC_VECTOR(8 downto 0);        -- to enhancedPwm
           pwmSignal : out STD_LOGIC);                          -- to the low-pass filter
end fgChannel;

architecture behavior of fgChannel is

    -- 50,000,000 Hz / 64 table entries
    constant PHASE_MODULUS : NATURAL := 781250;
    constant MAX_FREQUENCY : NATURAL := PHASE_MODULUS - 1;

    type lutType is array (0 to 63) of NATURAL range 0 to 255;

    constant SINE_LUT : lutType := (
        128, 140, 152, 165, 176, 188, 198, 208, 218, 226, 234, 240, 245, 250, 253, 254,
        255, 254, 253, 250, 245, 240, 234, 226, 218, 208, 198, 188, 176, 165, 152, 140,
        128, 115, 103,  90,  79,  67,  57,  47,  37,  29,  21,  15,  10,   5,   2,   1,
          0,   1,   2,   5,  10,  15,  21,  29,  37,  47,  57,  67,  79,  90, 103, 115);

    constant SINC_LUT : lutType := (
         45,  38,  32,  28,  26,  27,  30,  37,  45,  54,  62,  68,  72,  71,  66,  57,
         45,  31,  18,   7,   0,   0,   7,  22,  45,  74, 108, 144, 179, 210, 234, 250,
        255, 250, 234, 210, 179, 144, 108,  74,  45,  22,   7,   0,   0,   7,  18,  31,
         45,  57,  66,  71,  72,  68,  62,  54,  45,  37,  30,  27,  26,  28,  32,  38);

    component enhancedPwm is
        PORT ( clk : in  STD_LOGIC;
               resetn : in  STD_LOGIC;
               enb: in STD_LOGIC;
               dutyCycle: in STD_LOGIC_VECTOR(8 downto 0);
               pwmCount: out STD_LOGIC_VECTOR(7 downto 0);
               rollOver: out STD_LOGIC;
               pwmSignal: out STD_LOGIC);
    end component;

    signal phaseFraction : unsigned(19 downto 0) := (others => '0');   -- 0 .. 781,249
    signal index : unsigned(5 downto 0) := (others => '0');
    signal stepSize : unsigned(19 downto 0);
    signal duty : STD_LOGIC_VECTOR(8 downto 0) := (others => '0');

begin

    -- Anything above 781,249 Hz would need more than one table step per clock
    stepSize <= to_unsigned(MAX_FREQUENCY, 20) when (unsigned(frequencyHz) > MAX_FREQUENCY) else unsigned(frequencyHz);

    ---------------------------------------------------------------------------
    -- Phase accumulator: modulo 781,250, one table step per wrap
    ---------------------------------------------------------------------------
    process(clk)
        variable sum : unsigned(20 downto 0);
    begin
        if rising_edge(clk) then
            if (resetn = '0' or enable = '0') then
                phaseFraction <= (others => '0');
                index <= (others => '0');
            else
                sum := resize(phaseFraction, 21) + resize(stepSize, 21);
                if (sum >= PHASE_MODULUS) then
                    phaseFraction <= resize(sum - PHASE_MODULUS, 20);
                    index <= index + 1;                     -- wraps 63 -> 0 by itself
                else
                    phaseFraction <= resize(sum, 20);
                end if;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Table look-up, registered.  0 when the channel is disabled.
    ---------------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if (resetn = '0' or enable = '0') then
                duty <= (others => '0');
            elsif (waveSelect = '1') then
                duty <= STD_LOGIC_VECTOR(to_unsigned(SINC_LUT(to_integer(index)), 9));
            else
                duty <= STD_LOGIC_VECTOR(to_unsigned(SINE_LUT(to_integer(index)), 9));
            end if;
        end if;
    end process;

    lutIndex <= STD_LOGIC_VECTOR(index);
    dutyCycle <= duty;

    ---------------------------------------------------------------------------
    -- The Lab 5 PWM.  Its counter always runs (enb = '1'); a duty cycle of 0
    -- keeps pwmSignal low.
    ---------------------------------------------------------------------------
    pwm_inst: enhancedPwm
        PORT MAP (  clk => clk,
                    resetn => resetn,
                    enb => '1',
                    dutyCycle => duty,
                    pwmCount => open,
                    rollOver => open,
                    pwmSignal => pwmSignal);

end behavior;
