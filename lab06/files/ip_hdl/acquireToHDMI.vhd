--------------------------------------------------------------------
-- Name:	Raphael Dickinson
-- Date:	Fall 2026
-- File:	acquireToHDMI.vhd
-- HW:		Lab 6 - Software control of custom IP hardware
-- Crs:		EENG 484
--
-- Purp: The Lab 4 oscilloscope, now a component inside the scopeFg_ip AXI
--       IP.  The push buttons and LEDs of Lab 4 are gone: the ARM sets the
--       mode, asks for single captures, sets the trigger level and channel,
--       the sample rate and which traces are shown, all through AXI
--       registers in scopeFg_ip_slave_lite_v1_0_S00_AXI.
--
--       Inputs from the ARM side
--         forcedMode          '1' forced mode, '0' trigger mode
--         singleForcedTrigger one-clock pulse: capture 1000 samples (forced mode)
--         triggerOnCh2        '0' trigger on ch1, '1' trigger on ch2
--         triggerVolt16bitSigned  trigger level, AD7606 counts (6553.6 per volt)
--         sampleRateSelect    00 166.7 kS/s, 01 83.3, 10 41.7, 11 20.8 kS/s
--         ch1Enb, ch2Enb      trace on/off
--
--       Outputs to the ARM side
--         ch1Sample, ch2Sample  newest samples (2's complement)
--         sampleValid           one-clock pulse when both were just updated
--         frameCaptured         one-clock pulse when 1000 samples are on screen
--         status                the 10-bit status word
--
--       Status word bits made here:
--         sw(9) FORCED MODE    sw(8) AD7606 BUSY    sw(7) SINGLE FORCED (request)
--       The datapath makes sw(6 downto 0).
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
use IEEE.NUMERIC_STD.ALL;
use work.acquireToHDMI_package.all;
use work.hdmi_package.all;
use work.basicBuildingBlocks_package.all;


entity acquireToHDMI is
    PORT ( clk : in  STD_LOGIC;
           resetn : in  STD_LOGIC;

           forcedMode : in STD_LOGIC;
           singleForcedTrigger : in STD_LOGIC;
           triggerOnCh2 : in STD_LOGIC;
           triggerVolt16bitSigned : in SIGNED(15 downto 0);
           sampleRateSelect : in STD_LOGIC_VECTOR(1 downto 0);
           ch1Enb, ch2Enb : in STD_LOGIC;

           ch1Sample, ch2Sample : out STD_LOGIC_VECTOR(15 downto 0);
           sampleValid : out STD_LOGIC;
           frameCaptured : out STD_LOGIC;
           status : out STD_LOGIC_VECTOR(SW_WIDTH - 1 downto 0);

		   an7606data: in STD_LOGIC_VECTOR(15 downto 0);
		   an7606convst, an7606cs, an7606rd, an7606reset: out STD_LOGIC;
		   an7606od: out STD_LOGIC_VECTOR(2 downto 0);
		   an7606busy : in STD_LOGIC;

		   tmdsDataP : out  STD_LOGIC_VECTOR (2 downto 0);
           tmdsDataN : out  STD_LOGIC_VECTOR (2 downto 0);
           tmdsClkP : out STD_LOGIC;
           tmdsClkN : out STD_LOGIC;
           hdmiOen:    out STD_LOGIC
		   );
end acquireToHDMI;

architecture behavior of acquireToHDMI is

    signal cw: STD_LOGIC_VECTOR(CW_WIDTH -1 downto 0);
    signal sw, fsmSw: STD_LOGIC_VECTOR(SW_WIDTH -1 downto 0);
    signal forceRequest : STD_LOGIC;
    signal selectedTrigger : STD_LOGIC;
    signal memoryFullDelayed : STD_LOGIC;
    signal triggerTimePixel: STD_LOGIC_VECTOR(VIDEO_WIDTH_IN_BITS - 1 downto 0);

begin

    an7606convst <= cw(CONVST_CW_BIT_INDEX);
    an7606rd <= cw(RD_CW_BIT_INDEX);
    an7606cs <= cw(CS_CW_BIT_INDEX);
    an7606reset <= cw(RESET_AD7606_CW_BIT_INDEX);
    an7606od <= "000";

    triggerTimePixel <= TRIGGER_TIME_PIXEL;                     -- on the y-axis (column 640)

    ------------------------------------------------------------------------------
    -- Single capture request.  The ARM's request is a one-clock pulse, but
    -- the FSM only looks at it in WAIT_FORCED_STATE, once per sample.  So the
    -- request is held here until the FSM starts the capture
    -- (SET_STORE_FLAG_STATE) or the scope leaves forced mode.
    ------------------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if (resetn = '0') then
                forceRequest <= '0';
            elsif (singleForcedTrigger = '1' and forcedMode = '1') then
                forceRequest <= '1';
            elsif (cw(SET_STORE_FLAG_CW_BIT_INDEX) = '1' or forcedMode = '0') then
                forceRequest <= '0';
            end if;
        end if;
    end process;

    sw(FORCED_MODE_SW_BIT_INDEX) <= forcedMode;
    sw(AD7606_BUSY_SW_BIT_INDEX) <= an7606busy;
    sw(SINGLE_FORCED_TRIGGER_SW_BIT_INDEX) <= forceRequest;

    ------------------------------------------------------------------------------
    -- Trigger channel.  The FSM reads sw(4) as "the trigger"; give it ch1's or
    -- ch2's trigger.  The status word to the ARM keeps both.
    ------------------------------------------------------------------------------
    selectedTrigger <= sw(CH2_TRIGGER_SW_BIT_INDEX) when (triggerOnCh2 = '1') else sw(CH1_TRIGGER_SW_BIT_INDEX);
    fsmSw <= sw(SW_WIDTH - 1 downto CH1_TRIGGER_SW_BIT_INDEX + 1) & selectedTrigger & sw(CH1_TRIGGER_SW_BIT_INDEX - 1 downto 0);

    status <= sw;

    ------------------------------------------------------------------------------
    -- frameCaptured: one clock when the BRAM write address reaches 1000, i.e.
    -- a new screen of samples has just been stored.
    ------------------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if (resetn = '0') then
                memoryFullDelayed <= '0';
            else
                memoryFullDelayed <= sw(MEMORY_FULL_SW_BIT_INDEX);
            end if;
        end if;
    end process;

    frameCaptured <= sw(MEMORY_FULL_SW_BIT_INDEX) and not memoryFullDelayed;

 	datapath_inst: acquireToHDMI_datapath
        PORT MAP (
            clk => clk,
            resetn => resetn,
            cw => cw,
            sw => sw(DATAPATH_SW_WIDTH - 1 downto 0),
            an7606data => an7606data,
            triggerVolt16bitSigned => triggerVolt16bitSigned,
            triggerTimePixel => triggerTimePixel,
            sampleRateSelect => sampleRateSelect,
            ch1Enb => ch1Enb,
            ch2Enb => ch2Enb,
            ch1Data16bitSLV => ch1Sample,
            ch2Data16bitSLV => ch2Sample,
            sampleValid => sampleValid,
            tmdsDataP => tmdsDataP,
            tmdsDataN => tmdsDataN,
            tmdsClkP => tmdsClkP,
            tmdsClkN => tmdsClkN,
            hdmiOen => hdmiOen);

	control_inst: acquireToHDMI_fsm
	   PORT MAP (
            clk => clk,
            resetn => resetn,
            sw => fsmSw,
            cw => cw);

end behavior;
