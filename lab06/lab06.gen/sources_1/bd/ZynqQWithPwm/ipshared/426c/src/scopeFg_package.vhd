----------------------------------------------------------------------------------
-- Name:    Raphael Dickinson
-- Course:  EENG 484 - Advanced Digital Design
-- Lab:     Lab 6 - Software control of custom IP hardware
-- File:    scopeFg_package.vhd
-- Date:    Fall 2026
--
-- Purp:    Component declarations for the Lab 6 parts of scopeFg_ip:
--          function generator channel, measurements and the 64-sample
--          capture.  (fgChannel declares enhancedPwm itself; acquireToHDMI
--          is declared in acquireToHDMI_package.)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

package scopeFg_package is

component fgChannel is
    PORT ( clk : in STD_LOGIC;
           resetn : in STD_LOGIC;
           enable : in STD_LOGIC;
           waveSelect : in STD_LOGIC;
           frequencyHz : in STD_LOGIC_VECTOR(19 downto 0);
           lutIndex : out STD_LOGIC_VECTOR(5 downto 0);
           dutyCycle : out STD_LOGIC_VECTOR(8 downto 0);
           pwmSignal : out STD_LOGIC);
end component;

component signalMeasure is
    generic ( MIN_HYSTERESIS : NATURAL := 128 );
    PORT ( clk : in STD_LOGIC;
           resetn : in STD_LOGIC;
           sampleValid : in STD_LOGIC;
           sample : in STD_LOGIC_VECTOR(15 downto 0);
           gate : in STD_LOGIC;
           peakToPeak : out STD_LOGIC_VECTOR(16 downto 0);
           maxValue, minValue : out STD_LOGIC_VECTOR(15 downto 0);
           frequencyHz : out STD_LOGIC_VECTOR(23 downto 0));
end component;

component sampleCapture is
    generic ( DEPTH_BITS : NATURAL := 14 );
    PORT ( clk : in STD_LOGIC;
           resetn : in STD_LOGIC;
           sampleValid : in STD_LOGIC;
           ch1Sample, ch2Sample : in STD_LOGIC_VECTOR(15 downto 0);
           hold : in STD_LOGIC;
           readIndex : in STD_LOGIC_VECTOR(DEPTH_BITS - 1 downto 0);
           readData : out STD_LOGIC_VECTOR(31 downto 0);
           count : out STD_LOGIC_VECTOR(DEPTH_BITS downto 0);
           done : out STD_LOGIC);
end component;

end package;
