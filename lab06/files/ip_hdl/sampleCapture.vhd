----------------------------------------------------------------------------------
-- Name:    Raphael Dickinson
-- Course:  EENG 484 - Advanced Digital Design
-- Lab:     Lab 6 - Software control of custom IP hardware
-- File:    sampleCapture.vhd
-- Date:    Fall 2026
--
-- Purp:    Keeps the last 2**DEPTH_BITS ch1/ch2 sample pairs (16,384 by
--          default), taken at the scope's sample rate, in block RAM so the
--          ARM can read them out over AXI.  The ARM uses the newest 64 for the
--          "last 64 samples" display and up to all 16,384 for the FFT.
--
--          While hold = '0' every new pair (sampleValid) is written into a
--          circular buffer, so the buffer always holds the newest pairs.  When
--          the ARM sets hold = '1' the buffer stops changing as soon as it
--          holds 2**DEPTH_BITS pairs taken since hold last went low:
--
--            * hold set while the buffer is already full  -> it stops at once,
--              holding the pairs taken just before hold was set
--            * hold set right after a release            -> it keeps writing
--              until the buffer is full of new pairs, then stops
--
--          done = '1' while hold = '1' and the buffer is full and stopped; it
--          sets the CAPTURE_DONE flag.  When hold goes back to '0' the count
--          starts over, so the next capture never reuses old pairs.
--
--          Read side: readIndex 0 is the oldest pair, 2**DEPTH_BITS - 1 the
--          newest.  readData = ch2 & ch1 (each 16-bit 2's complement).  The
--          read is registered (block RAM), so readData follows readIndex one
--          clock later; the ARM always writes CAPTURE_INDEX in one AXI
--          transaction and reads CAPTURE_DATA in a later one.
--
-- Documentation: <list any assistance you received here>
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity sampleCapture is
    generic ( DEPTH_BITS : NATURAL := 14 );                     -- 2**14 = 16384 pairs
    PORT ( clk : in STD_LOGIC;
           resetn : in STD_LOGIC;
           sampleValid : in STD_LOGIC;
           ch1Sample, ch2Sample : in STD_LOGIC_VECTOR(15 downto 0);
           hold : in STD_LOGIC;                                 -- from the ARM
           readIndex : in STD_LOGIC_VECTOR(DEPTH_BITS - 1 downto 0);   -- 0 = oldest
           readData : out STD_LOGIC_VECTOR(31 downto 0);        -- ch2 & ch1
           count : out STD_LOGIC_VECTOR(DEPTH_BITS downto 0);   -- pairs stored
           done : out STD_LOGIC);
end sampleCapture;

architecture behavior of sampleCapture is

    constant DEPTH : NATURAL := 2**DEPTH_BITS;

    type captureMemory_t is array (0 to DEPTH - 1) of STD_LOGIC_VECTOR(31 downto 0);
    signal captureMemory : captureMemory_t := (others => (others => '0'));
    attribute ram_style : string;
    attribute ram_style of captureMemory : signal is "block";

    signal writeIndex : unsigned(DEPTH_BITS - 1 downto 0) := (others => '0');   -- next entry = oldest entry
    signal storedCount : unsigned(DEPTH_BITS downto 0) := (others => '0');
    signal holdDelayed : STD_LOGIC := '0';
    signal writeEnable : STD_LOGIC;
    signal readAddress : unsigned(DEPTH_BITS - 1 downto 0);
    signal readDataReg : STD_LOGIC_VECTOR(31 downto 0) := (others => '0');

begin

    -- Write while not holding, or while holding but not yet full
    writeEnable <= sampleValid when (hold = '0' or storedCount < DEPTH) else '0';

    -- Oldest entry is the one that will be written next
    readAddress <= writeIndex + unsigned(readIndex);

    -- Simple dual-port block RAM: one write port, one registered read port
    process(clk)
    begin
        if rising_edge(clk) then
            if (writeEnable = '1') then
                captureMemory(to_integer(writeIndex)) <= ch2Sample & ch1Sample;
            end if;
            readDataReg <= captureMemory(to_integer(readAddress));
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            if (resetn = '0') then
                writeIndex <= (others => '0');
                storedCount <= (others => '0');
                holdDelayed <= '0';
            else
                holdDelayed <= hold;
                if (writeEnable = '1') then
                    writeIndex <= writeIndex + 1;                -- wraps to 0
                end if;
                if (hold = '0' and holdDelayed = '1') then       -- release: start over
                    storedCount <= (others => '0');
                elsif (writeEnable = '1' and storedCount < DEPTH) then
                    storedCount <= storedCount + 1;
                end if;
            end if;
        end if;
    end process;

    readData <= readDataReg;
    count <= STD_LOGIC_VECTOR(storedCount);
    done <= '1' when (hold = '1' and storedCount = DEPTH) else '0';

end behavior;
