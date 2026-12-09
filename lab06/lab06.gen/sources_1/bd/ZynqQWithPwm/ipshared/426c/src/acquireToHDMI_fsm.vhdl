--------------------------------------------------------------------
-- Name:	Raphael Dickinson
-- Date:	Fall 2026
-- File:	acquireToHDMI_fsm.vhdl
-- HW:		Lab 4 - Acquire to HDMI (Lab 6 version)
-- Crs:		EENG 484
--
-- Purp: The control unit for the oscilloscope.
--
--       After power up it waits LONG_DELAY, pulses the AD7606 RESET pin and
--       then works in one of two modes, picked by FORCED MODE (sw(9)):
--
--       FORCED mode   Keep sampling into the trigger registers (Lab 6; in
--                     Lab 4 the FSM sat still here).  When the ARM asks for
--                     a single capture (SINGLE FORCED, sw(7), a request that
--                     stays set until it is served), set storeIntoBramFlag,
--                     fill the BRAMs with 1000 samples, one sample interval
--                     apart, and go back to sampling.
--
--       TRIGGER mode  Keep sampling, shifting each ch1/ch2 sample into the
--                     trigger registers.  When the trigger channel rises
--                     through the trigger voltage (CH1 TRIGGER input, sw(4);
--                     the top level puts ch1's or ch2's trigger there), set
--                     storeIntoBramFlag and fill the BRAMs.  When they are
--                     full, clear the flag and look for the next trigger.
--
--       Each sample (both modes):
--         BEGIN_CONVERSION   reset the sample timer and the short counter
--         ASSERT_CONV        CONVST low for 16 clocks
--         WHILE_BUSY0/1      wait for BUSY to go high, then low
--         READ_LOW_CH1       RD and CS low for 16 clocks; ch1 data on the bus
--         WRITE_xxx_CH1      store ch1 in the BRAM or the trigger registers
--                            (RD stays low so the data is still valid)
--         READ_HIGH_CH1      RD high for 16 clocks
--         RESET_SHORT        restart the short counter
--         READ_LOW_CH2 ... READ_HIGH_CH2   same for ch2; the BRAM write
--                            address goes up by one after ch2 is stored.
--                            Leaving READ_HIGH_CH2 the FSM decides what
--                            the next sample is for (Lab 6), going through
--                            SET/CLEAR_STORE_FLAG, WAIT_FORCED or BRAM_FULL
--                            if needed; the sample timer keeps counting
--                            in those states
--         WAIT_FOR_NEXT_SAMPLE_INTERVAL   wait for the sample timer
--
--       The output process is copied from controlWord.xlsx (rows 32-52).
--       Lab 6: SMC is "10" (count) in WAIT_FORCED, SET_STORE_FLAG,
--       CLEAR_STORE_FLAG and BRAM_FULL.
--
-- Documentation:	<list any assistance you received here>
--
-- Academic Integrity Statement: I certify that, while others may have
-- assisted me in brain storming, debugging and validating this program,
-- the program itself is my own work. I understand that submitting code
-- which is the work of other individuals is a violation of the honor
-- code.  I also understand that if I knowingly give my original work to
-- another individual is also a violation of the honor code.
-------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.acquireToHDMI_package.all;


entity acquireToHDMI_fsm is
    PORT (  clk : in  STD_LOGIC;
            resetn : in  STD_LOGIC;
            sw: in STD_LOGIC_VECTOR(SW_WIDTH - 1 downto 0);
            cw: out STD_LOGIC_VECTOR (CW_WIDTH - 1 downto 0));
end acquireToHDMI_fsm;

architecture Behavioral of acquireToHDMI_fsm is

	signal state: state_type;	-- define the state_type in your package file
	signal SHORT_DELAY_DONE_SW, LONG_DELAY_DONE_SW, MEMORY_FULL_SW, SAMPLE_INTERVAL_SW: STD_LOGIC;
    signal FORCED_MODE_SW, STORE_INTO_BRAM_SW, CH1_TRIGGER_SW: STD_LOGIC;
    signal SINGLE_FORCED_TRIGGER_SW, AD7606_BUSY_SW: STD_LOGIC;
begin

    SHORT_DELAY_DONE_SW <= sw(SHORT_DELAY_DONE_SW_BIT_INDEX);
    LONG_DELAY_DONE_SW <= sw(LONG_DELAY_DONE_SW_BIT_INDEX);
    MEMORY_FULL_SW <= sw(MEMORY_FULL_SW_BIT_INDEX);
    SAMPLE_INTERVAL_SW <= sw(SAMPLE_INTERVAL_SW_BIT_INDEX);
    CH1_TRIGGER_SW <= sw(CH1_TRIGGER_SW_BIT_INDEX);
    STORE_INTO_BRAM_SW <= sw(STORE_INTO_BRAM_SW_BIT_INDEX);
    SINGLE_FORCED_TRIGGER_SW <= sw(SINGLE_FORCED_TRIGGER_SW_BIT_INDEX);
    AD7606_BUSY_SW <= sw(AD7606_BUSY_SW_BIT_INDEX);
    FORCED_MODE_SW <= sw(FORCED_MODE_SW_BIT_INDEX);

	-------------------------------------------------------------------------------
	-- Next state
	-------------------------------------------------------------------------------
	state_proces: process(clk)
	begin
		if (rising_edge(clk)) then
			if (resetn = '0') then
				state <= RESET_STATE;
			else
				case state is
					when RESET_STATE =>
						  state <= LONG_DELAY_STATE;

					-- Give the AD7606 time to power up
					when LONG_DELAY_STATE =>
						if (LONG_DELAY_DONE_SW = '1') then
							state <= RESET_AD7606_STATE;
						end if;

					-- RESET pin high for 16 clocks
					when RESET_AD7606_STATE =>
						if (SHORT_DELAY_DONE_SW = '1') then
							if (FORCED_MODE_SW = '1') then
								state <= WAIT_FORCED_STATE;
							else
								state <= CLEAR_STORE_FLAG_STATE;
							end if;
						end if;

					-- Forced mode.  Lab 6: this state no longer waits.  If the
					-- ARM asked for a single capture (SINGLE FORCED is a
					-- request that stays set until SET_STORE_FLAG_STATE), fill
					-- the BRAMs.  Otherwise clear the store flag and take
					-- another sample for the trigger registers, so the sample
					-- stream to the ARM (live sample, measurements, 64-sample
					-- buffer) keeps running in forced mode.  The BRAMs are not
					-- written, so the last capture stays on the screen.
					when WAIT_FORCED_STATE =>
						if (FORCED_MODE_SW = '1' and SINGLE_FORCED_TRIGGER_SW = '1') then
							state <= SET_STORE_FLAG_STATE;
						else
							state <= CLEAR_STORE_FLAG_STATE;
						end if;

					-- Both flag states also reset the BRAM write address
					when SET_STORE_FLAG_STATE =>
						state <= WAIT_FOR_NEXT_SAMPLE_INTERVAL_STATE;

					when CLEAR_STORE_FLAG_STATE =>
						state <= WAIT_FOR_NEXT_SAMPLE_INTERVAL_STATE;

					-- Start of a sample interval
					when BEGIN_CONVERSION_STATE =>
						state <= ASSERT_CONV_STATE;

					-- CONVST low for 16 clocks
					when ASSERT_CONV_STATE =>
						if (SHORT_DELAY_DONE_SW = '1') then
							state <= WHILE_BUSY0_STATE;
						end if;

					-- Wait for BUSY to go high ...
					when WHILE_BUSY0_STATE =>
						if (AD7606_BUSY_SW = '1') then
							state <= WHILE_BUSY1_STATE;
						end if;

					-- ... and then low again (conversion done)
					when WHILE_BUSY1_STATE =>
						if (AD7606_BUSY_SW = '0') then
							state <= READ_LOW_CH1_STATE;
						end if;

					---------------- Channel 1 ----------------
					when READ_LOW_CH1_STATE =>
						if (SHORT_DELAY_DONE_SW = '1') then
							if (STORE_INTO_BRAM_SW = '1') then
								state <= WRITE_BRAM_CH1_STATE;
							else
								state <= WRITE_TRIGGER_CH1_STATE;
							end if;
						end if;

					when WRITE_TRIGGER_CH1_STATE =>
						state <= READ_HIGH_CH1_STATE;

					when WRITE_BRAM_CH1_STATE =>
						state <= READ_HIGH_CH1_STATE;

					when READ_HIGH_CH1_STATE =>
						if (SHORT_DELAY_DONE_SW = '1') then
							state <= RESET_SHORT_STATE;
						end if;

					when RESET_SHORT_STATE =>
						state <= READ_LOW_CH2_STATE;

					---------------- Channel 2 ----------------
					when READ_LOW_CH2_STATE =>
						if (SHORT_DELAY_DONE_SW = '1') then
							if (STORE_INTO_BRAM_SW = '1') then
								state <= WRITE_BRAM_CH2_STATE;
							else
								state <= WRITE_TRIGGER_CH2_STATE;
							end if;
						end if;

					when WRITE_TRIGGER_CH2_STATE =>
						state <= READ_HIGH_CH2_STATE;

					when WRITE_BRAM_CH2_STATE =>
						state <= READ_HIGH_CH2_STATE;

					-- RD goes back high; the conversion and readout are done.
					-- Lab 6: decide what to do with the next sample now, not
					-- when the sample timer runs out.  The flag states below
					-- then all lead to WAIT_FOR_NEXT_SAMPLE_INTERVAL, and the
					-- next sample always starts one clock after the timer
					-- runs out, so samples are evenly spaced in every mode.
					-- (In Lab 4 the trigger and memory-full paths added 1-3
					-- clocks to one sample interval.)
					when READ_HIGH_CH2_STATE =>
						if (MEMORY_FULL_SW = '1') then
							state <= BRAM_FULL_STATE;           -- 1000 samples stored
						elsif (STORE_INTO_BRAM_SW = '1') then
							state <= WAIT_FOR_NEXT_SAMPLE_INTERVAL_STATE;    -- keep filling
						elsif (FORCED_MODE_SW = '1') then
							state <= WAIT_FORCED_STATE;         -- forced mode
						elsif (CH1_TRIGGER_SW = '1') then
							state <= SET_STORE_FLAG_STATE;      -- trigger found, start filling
						else
							state <= WAIT_FOR_NEXT_SAMPLE_INTERVAL_STATE;    -- keep looking for a trigger
						end if;

					-- Wait for the sample timer, then start the next sample
					when WAIT_FOR_NEXT_SAMPLE_INTERVAL_STATE =>
						if (SAMPLE_INTERVAL_SW = '1') then
							state <= BEGIN_CONVERSION_STATE;
						end if;

					when BRAM_FULL_STATE =>
						if (FORCED_MODE_SW = '1') then
							state <= WAIT_FORCED_STATE;
						else
							state <= CLEAR_STORE_FLAG_STATE;
						end if;

				end case;
			end if;
		end if;
	end process;

	-------------------------------------------------------------------------------
    -- Dedicated Control Word spreadsheet
    --                  CLR SET TRG2 TRG1 CPR STR BR2 BR1 CONVST RD CS RST  DSC  SMC  RATE LONG SHORT
    -------------------------------------------------------------------------------
	output_process: process (state)
	begin
		case state is
            when RESET_STATE  =>  cw <= '0'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"11"&"11"&"00"&"11"&"11";
            when LONG_DELAY_STATE  =>  cw <= '0'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"00"&"00"&"00"&"10"&"00";
            when RESET_AD7606_STATE  =>  cw <= '0'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'1'&"00"&"00"&"00"&"00"&"10";
            when WAIT_FORCED_STATE  =>  cw <= '0'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"00"&"10"&"00"&"00"&"00";
            when SET_STORE_FLAG_STATE  =>  cw <= '0'&'1'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"11"&"10"&"00"&"00"&"00";
            when CLEAR_STORE_FLAG_STATE  =>  cw <= '1'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"11"&"10"&"00"&"00"&"00";
            when BEGIN_CONVERSION_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'1'&'0'&'0'&'1'&'1'&'1'&'0'&"00"&"11"&"00"&"00"&"11";
            when ASSERT_CONV_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'0'&'1'&'1'&'0'&"00"&"10"&"00"&"00"&"10";
            when WHILE_BUSY0_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"00"&"10"&"00"&"00"&"11";
            when WHILE_BUSY1_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"00"&"10"&"00"&"00"&"11";
            when READ_LOW_CH1_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&"00"&"10"&"00"&"00"&"10";
            when WRITE_TRIGGER_CH1_STATE  =>  cw <= '0'&'0'&'0'&'1'&'1'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&"00"&"10"&"00"&"00"&"11";
            when WRITE_BRAM_CH1_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'1'&'1'&'0'&'0'&'0'&"00"&"10"&"00"&"00"&"11";
            when READ_HIGH_CH1_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'1'&'0'&'0'&"00"&"10"&"00"&"00"&"10";
            when RESET_SHORT_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'1'&'0'&'0'&"00"&"10"&"00"&"00"&"11";
            when READ_LOW_CH2_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&"00"&"10"&"00"&"00"&"10";
            when WRITE_TRIGGER_CH2_STATE  =>  cw <= '0'&'0'&'1'&'0'&'1'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&"00"&"10"&"00"&"00"&"11";
            when WRITE_BRAM_CH2_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'1'&'0'&'1'&'0'&'0'&'0'&"10"&"10"&"00"&"00"&"11";
            when READ_HIGH_CH2_STATE  =>  cw <= '0'&'0'&'0'&'0'&'1'&'0'&'0'&'0'&'1'&'1'&'0'&'0'&"00"&"10"&"00"&"00"&"00";
            when WAIT_FOR_NEXT_SAMPLE_INTERVAL_STATE  =>  cw <= '0'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'0'&'0'&"00"&"10"&"00"&"00"&"00";
            when BRAM_FULL_STATE  =>  cw <= '0'&'0'&'0'&'0'&'0'&'0'&'0'&'0'&'1'&'1'&'1'&'0'&"00"&"10"&"00"&"00"&"00";
		end case;
	end process;

end Behavioral;
