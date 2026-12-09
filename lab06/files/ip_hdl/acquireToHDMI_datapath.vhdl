--------------------------------------------------------------------
-- Name:	Raphael Dickinson
-- Date:	Fall 2026
-- File:	acquireToHDMI_datapath.vhdl
-- HW:		Lab 4 - Acquire to HDMI (Lab 6 version, inside the scopeFg_ip AXI IP)
-- Crs:		EENG 484
--
-- Purp: The complete datapath for the O'scope.
--
-- Lab 6 changes:
--   * sampleRateSelect (from the ARM) picks the sample interval instead of
--     the SAMPLING_RATE_SELECT field of the control word.
--   * ch1Enb / ch2Enb (from the ARM) turn the traces on and off.
--   * ch1Data16bitSLV / ch2Data16bitSLV are the newest ch1 / ch2 samples,
--     taken whether they go to the trigger registers or to the BRAMs, and
--     sampleValid is a one-clock pulse when both have just been updated.
--     These go to the ARM side of the IP.
--
--   50 MHz (clk) side, driven by the control word:
--     shortDelayCounter  8 bits  = x"10"          -> SHORT DELAY DONE   sw(0)
--     longDelayCounter  24 bits  = x"00FFFF"      -> LONG DELAY DONE    sw(1)
--     dataStorageCounter 10 bits = 1000           -> MEM FULL           sw(2)
--         (also the write address of both BRAMs)
--     timerCounter      32 bits  = selected rate  -> SAMPLE INTERVAL    sw(3)
--     ch1 / ch2 trigger registers: the newest sample (first) and the one
--         before it (second).  The channel triggers when
--         first > triggerVolt  and  second < triggerVolt  -> sw(4), sw(5)
--     storeIntoBramFlag SR flag                    -> STORE INTO BRAM   sw(6)
--     dataStorage_ch1 / dataStorage_ch2: 1024 x 16 simple dual port BRAMs.
--         Port A (clk) is written with the AD7606 data.
--
--   74.25 MHz (videoClk) side:
--     vsg (videoSignalGenerator) -> hs, vs, de, pixelHorz, pixelVert
--     BRAM port B is read at column (pixelHorz - L_EDGE), the stored sample
--         is converted to a row and the trace is drawn where that row
--         equals pixelVert.
--     sf (scopeFace) -> red, green, blue
--     hdmi_inst (hdmi_tx_0) -> TMDS outputs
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

use work.acquireToHDMI_Package.all;
use work.basicBuildingBlocks_package.all;
use work.hdmi_package.all;

entity acquireToHDMI_datapath is
    PORT ( clk : in  STD_LOGIC;
           resetn : in  STD_LOGIC;
		   cw : in STD_LOGIC_VECTOR(CW_WIDTH -1 downto 0);
		   sw : out STD_LOGIC_VECTOR(DATAPATH_SW_WIDTH - 1 downto 0);
		   an7606data: in STD_LOGIC_VECTOR(15 downto 0);

           triggerVolt16bitSigned: in SIGNED(15 downto 0);
		   triggerTimePixel: in STD_LOGIC_VECTOR(VIDEO_WIDTH_IN_BITS-1 downto 0);
		   sampleRateSelect: in STD_LOGIC_VECTOR(1 downto 0);       -- 00 fastest .. 11 slowest
		   ch1Enb, ch2Enb: in STD_LOGIC;                             -- trace on/off
		   ch1Data16bitSLV, ch2Data16bitSLV: out STD_LOGIC_VECTOR(15 downto 0);
		   sampleValid: out STD_LOGIC;                              -- new ch1 + ch2 sample

		   tmdsDataP : out  STD_LOGIC_VECTOR (2 downto 0);
           tmdsDataN : out  STD_LOGIC_VECTOR (2 downto 0);
           tmdsClkP : out STD_LOGIC;
           tmdsClkN : out STD_LOGIC;
           hdmiOen:    out STD_LOGIC
		   );
end acquireToHDMI_datapath;

architecture behavior of acquireToHDMI_datapath is

    -- Center row of the scope face: (60 + 660) / 2 = 360  (400 at the handout position)
    constant V_CENTER : NATURAL := (to_integer(unsigned(T_EDGE)) + to_integer(unsigned(B_EDGE))) / 2;

    -- Convert a 16-bit 2's complement sample into a row of the scope face.
    --     row = V_CENTER - (sample * SCOPE_HEIGHT) / 65536
    -- Full scale (+32767 / -32768) lands on the top / bottom edge (60 / 660)
    -- and 0 V lands on the center line.  The divide by 65536 is an
    -- arithmetic shift right by 16.
    function twosToPixel(sample: SIGNED(15 downto 0)) return STD_LOGIC_VECTOR is
        variable product : SIGNED(27 downto 0);
        variable row : SIGNED(27 downto 0);
    begin
        product := sample * to_signed(-SCOPE_HEIGHT, 12);
        row := shift_right(product, 16) + to_signed(V_CENTER, 28);
        return STD_LOGIC_VECTOR(row(VIDEO_WIDTH_IN_BITS - 1 downto 0));
    end function;

    -- The counters are never loaded (c = "01" is not used), so their D inputs are tied to 0
    constant SHORT_DELAY_LOAD_VALUE : STD_LOGIC_VECTOR(SHORT_DELAY_50Mhz_CONST_WIDTH - 1 downto 0) := (others => '0');
    constant LONG_DELAY_LOAD_VALUE : STD_LOGIC_VECTOR(LONG_DELAY_50Mhz_CONST_WIDTH - 1 downto 0) := (others => '0');
    constant DATA_STORAGE_LOAD_VALUE : STD_LOGIC_VECTOR(BRAM_ADDR_WIDTH - 1 downto 0) := (others => '0');
    constant TIMER_LOAD_VALUE : STD_LOGIC_VECTOR(SAMPLE_TIMER_WIDTH - 1 downto 0) := (others => '0');

    signal storeIntoBramFlag: STD_LOGIC;

    -- Counters
    signal shortDelayCounter : STD_LOGIC_VECTOR(SHORT_DELAY_50Mhz_CONST_WIDTH - 1 downto 0);
    signal longDelayCounter : STD_LOGIC_VECTOR(LONG_DELAY_50Mhz_CONST_WIDTH - 1 downto 0);
    signal dataStorageCounter : STD_LOGIC_VECTOR(BRAM_ADDR_WIDTH - 1 downto 0);
    signal timerCounter : STD_LOGIC_VECTOR(SAMPLE_TIMER_WIDTH - 1 downto 0);
    signal sampleRate : STD_LOGIC_VECTOR(SAMPLE_TIMER_WIDTH - 1 downto 0);

    -- Trigger registers and compares
    signal firstCh1DataStdLogicVector, secondCh1DataStdLogicVector : STD_LOGIC_VECTOR(15 downto 0);
    signal firstCh2DataStdLogicVector, secondCh2DataStdLogicVector : STD_LOGIC_VECTOR(15 downto 0);
    signal firstCh1GreaterThanTrigger, secondCh1LessThanTrigger : STD_LOGIC;
    signal firstCh2GreaterThanTrigger, secondCh2LessThanTrigger : STD_LOGIC;

    -- Video
    signal videoClk, videoClk5x, clkLocked : STD_LOGIC;
    signal reset : STD_LOGIC;                                       -- hdmi_tx_0 reset is active high
    signal hs, vs, de : STD_LOGIC;
    signal pixelHorz, pixelVert : STD_LOGIC_VECTOR(VIDEO_WIDTH_IN_BITS - 1 downto 0);
    signal red, green, blue : STD_LOGIC_VECTOR(7 downto 0);
    signal bramReadAddress : STD_LOGIC_VECTOR(BRAM_ADDR_WIDTH - 1 downto 0);
    signal ch1BramData, ch2BramData : STD_LOGIC_VECTOR(15 downto 0);
    signal ch1Pixel, ch2Pixel, triggerVoltPixel : STD_LOGIC_VECTOR(VIDEO_WIDTH_IN_BITS - 1 downto 0);
    signal ch1, ch2 : STD_LOGIC;
    signal timerAtRate, timerPastRate : STD_LOGIC;

    -- Newest samples for the ARM side
    signal ch1Latest, ch2Latest : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal sampleValidReg : STD_LOGIC := '0';

begin

    ---------------------------------------------------------------------------
    -- Simple SR Latch to assist FSM
    ---------------------------------------------------------------------------
    process(clk)
    begin
        if(rising_edge(clk)) then
            if(resetn ='0') then
                storeIntoBramFlag <= '0';
            elsif (cw(SET_STORE_FLAG_CW_BIT_INDEX) = '1') then
                storeIntoBramFlag <= '1';
            elsif (cw(CLEAR_STORE_FLAG_CW_BIT_INDEX) = '1') then
                storeIntoBramFlag <= '0';
            end if;
        end if;
    end process;

    sw(STORE_INTO_BRAM_SW_BIT_INDEX) <= storeIntoBramFlag;

    ---------------------------------------------------------------------------
    -- Short delay: 16 clocks.  CONVST pulse, AD7606 RESET pulse, RD low
    -- and RD high times.
    ---------------------------------------------------------------------------
	shortDelayCounter_inst: genericCounter
        GENERIC MAP(SHORT_DELAY_50Mhz_CONST_WIDTH)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    c => cw(SHORT_DELAY_COUNTER_CW_BIT_INDEX + CONTROL_CW_WIDTH - 1 downto SHORT_DELAY_COUNTER_CW_BIT_INDEX),
                    d => SHORT_DELAY_LOAD_VALUE,
                    q => shortDelayCounter);

	shortDelayCompare_inst: genericCompare
        GENERIC MAP(SHORT_DELAY_50Mhz_CONST_WIDTH)
        PORT MAP(   x => shortDelayCounter,
                    y => SHORT_DELAY_50Mhz_COUNTS,
                    g => open,
                    l => open,
                    e => sw(SHORT_DELAY_DONE_SW_BIT_INDEX));

    ---------------------------------------------------------------------------
    -- Long delay: 65535 clocks (1.31 ms) after power up, before the AD7606
    -- is reset.
    ---------------------------------------------------------------------------
	longDelayCounter_inst: genericCounter
        GENERIC MAP(LONG_DELAY_50Mhz_CONST_WIDTH)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    c => cw(LONG_DELAY_COUNTER_CW_BIT_INDEX + CONTROL_CW_WIDTH - 1 downto LONG_DELAY_COUNTER_CW_BIT_INDEX),
                    d => LONG_DELAY_LOAD_VALUE,
                    q => longDelayCounter);

	longDelayCompare_inst: genericCompare
        GENERIC MAP(LONG_DELAY_50Mhz_CONST_WIDTH)
        PORT MAP(   x => longDelayCounter,
                    y => LONG_DELAY_50Mhz_COUNTS,
                    g => open,
                    l => open,
                    e => sw(LONG_DELAY_DONE_SW_BIT_INDEX));

    ---------------------------------------------------------------------------
    -- Sample timer.  Reset at the start of every sample (BEGIN_CONVERSION)
    -- and compared against the interval picked by sampleRateSelect:
    --     00 300 clocks (166.7 kS/s)   01 600 (83.3 kS/s)
    --     10 1200 (41.7 kS/s)          11 2400 (20.8 kS/s)
    -- The constants are 2 less than these (SAMPLE_TIMER_OVERHEAD): one clock
    -- for the compare to reach the FSM and one for BEGIN_CONVERSION.
    ---------------------------------------------------------------------------
	timerCounter_inst: genericCounter
        GENERIC MAP(SAMPLE_TIMER_WIDTH)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    c => cw(SAMPLING_COUNTER_CW_BIT_INDEX + CONTROL_CW_WIDTH - 1 downto SAMPLING_COUNTER_CW_BIT_INDEX),
                    d => TIMER_LOAD_VALUE,
                    q => timerCounter);

    sampleRateMux_inst: genericMux4x1
        GENERIC MAP(SAMPLE_TIMER_WIDTH)
        PORT MAP(   y3 => LOWEST_RATE,
                    y2 => LOW_RATE,
                    y1 => HIGH_RATE,
                    y0 => HIGHEST_RATE,
                    s => sampleRateSelect,             -- Lab 6: set by the ARM
                    f => sampleRate);

	timerCompare_inst: genericCompare
        GENERIC MAP(SAMPLE_TIMER_WIDTH)
        PORT MAP(   x => timerCounter,
                    y => sampleRate,
                    g => timerPastRate,
                    l => open,
                    e => timerAtRate);

    -- ">=" rather than "=": if a conversion ever ran past the interval the
    -- FSM still moves on instead of waiting for the 32-bit timer to wrap.
    sw(SAMPLE_INTERVAL_SW_BIT_INDEX) <= timerAtRate or timerPastRate;

    ---------------------------------------------------------------------------
    -- Data storage counter: the BRAM write address.  Reset when the store
    -- flag is set or cleared, incremented after ch2 is written.
    ---------------------------------------------------------------------------
	dataStorageCounter_inst: genericCounter
        GENERIC MAP(BRAM_ADDR_WIDTH)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    c => cw(DATA_STORAGE_COUNTER_CW_BIT_INDEX + CONTROL_CW_WIDTH - 1 downto DATA_STORAGE_COUNTER_CW_BIT_INDEX),
                    d => DATA_STORAGE_LOAD_VALUE,
                    q => dataStorageCounter);

	dataStorageCompare_inst: genericCompare
        GENERIC MAP(BRAM_ADDR_WIDTH)
        PORT MAP(   x => dataStorageCounter,
                    y => NUMBER_OF_SAMPLES,
                    g => open,
                    l => open,
                    e => sw(MEMORY_FULL_SW_BIT_INDEX));

    ---------------------------------------------------------------------------
    -- Trigger registers.  Each TRIG_CHx_WRITE shifts the new sample into
    -- "first" and moves the old "first" into "second".
    ---------------------------------------------------------------------------
    firstCh1Register_inst: genericRegister
        GENERIC MAP(16)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    load => cw(TRIG_CH1_WRITE_CW_BIT_INDEX),
                    d => an7606data,
                    q => firstCh1DataStdLogicVector);

    secondCh1Register_inst: genericRegister
        GENERIC MAP(16)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    load => cw(TRIG_CH1_WRITE_CW_BIT_INDEX),
                    d => firstCh1DataStdLogicVector,
                    q => secondCh1DataStdLogicVector);

    firstCh2Register_inst: genericRegister
        GENERIC MAP(16)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    load => cw(TRIG_CH2_WRITE_CW_BIT_INDEX),
                    d => an7606data,
                    q => firstCh2DataStdLogicVector);

    secondCh2Register_inst: genericRegister
        GENERIC MAP(16)
        PORT MAP(   clk => clk,
                    resetn => resetn,
                    load => cw(TRIG_CH2_WRITE_CW_BIT_INDEX),
                    d => firstCh2DataStdLogicVector,
                    q => secondCh2DataStdLogicVector);

    -- The samples are 2's complement, so these compares are signed
    firstCh1GreaterThanTrigger <= '1' when (signed(firstCh1DataStdLogicVector) > triggerVolt16bitSigned) else '0';
    secondCh1LessThanTrigger <= '1' when (signed(secondCh1DataStdLogicVector) < triggerVolt16bitSigned) else '0';
    sw(CH1_TRIGGER_SW_BIT_INDEX) <= firstCh1GreaterThanTrigger and secondCh1LessThanTrigger;

    firstCh2GreaterThanTrigger <= '1' when (signed(firstCh2DataStdLogicVector) > triggerVolt16bitSigned) else '0';
    secondCh2LessThanTrigger <= '1' when (signed(secondCh2DataStdLogicVector) < triggerVolt16bitSigned) else '0';
    sw(CH2_TRIGGER_SW_BIT_INDEX) <= firstCh2GreaterThanTrigger and secondCh2LessThanTrigger;

    ---------------------------------------------------------------------------
    -- Newest samples for the ARM.  The AD7606 data bus holds a channel's
    -- sample while the FSM is in WRITE_TRIGGER_CHx or WRITE_BRAM_CHx, so the
    -- sample is caught in either state: the stream does not stop while the
    -- BRAMs are being filled.  sampleValid is high for the one clock after
    -- ch2 is caught, when both registers hold the new pair.
    ---------------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if (resetn = '0') then
                ch1Latest <= (others => '0');
                ch2Latest <= (others => '0');
                sampleValidReg <= '0';
            else
                if (cw(TRIG_CH1_WRITE_CW_BIT_INDEX) = '1' or cw(DATA_STORAGE_CH1_WRITE_CW_BIT_INDEX) = '1') then
                    ch1Latest <= an7606data;
                end if;
                if (cw(TRIG_CH2_WRITE_CW_BIT_INDEX) = '1' or cw(DATA_STORAGE_CH2_WRITE_CW_BIT_INDEX) = '1') then
                    ch2Latest <= an7606data;
                end if;
                sampleValidReg <= cw(TRIG_CH2_WRITE_CW_BIT_INDEX) or cw(DATA_STORAGE_CH2_WRITE_CW_BIT_INDEX);
            end if;
        end if;
    end process;

    ch1Data16bitSLV <= ch1Latest;
    ch2Data16bitSLV <= ch2Latest;
    sampleValid <= sampleValidReg;

    ---------------------------------------------------------------------------
    -- Sample storage.  Port A writes on clk at dataStorageCounter.
    -- Port B reads on videoClk.  Port B has a 2 clock read latency, so it
    -- is addressed BRAM_READ_LATENCY columns ahead: the word that comes out
    -- belongs to the column pixelHorz is on by then.
    ---------------------------------------------------------------------------
    bramReadAddress <= STD_LOGIC_VECTOR(resize(unsigned(pixelHorz) - unsigned(L_EDGE) + BRAM_READ_LATENCY, BRAM_ADDR_WIDTH));

    dataStorage_ch1: blk_mem_gen_0
        PORT MAP (  clka => clk,
                    ena => '1',
                    wea => cw(DATA_STORAGE_CH1_WRITE_CW_BIT_INDEX downto DATA_STORAGE_CH1_WRITE_CW_BIT_INDEX),
                    addra => dataStorageCounter,
                    dina => an7606data,
                    clkb => videoClk,
                    enb => '1',
                    addrb => bramReadAddress,
                    doutb => ch1BramData);

    dataStorage_ch2: blk_mem_gen_0
        PORT MAP (  clka => clk,
                    ena => '1',
                    wea => cw(DATA_STORAGE_CH2_WRITE_CW_BIT_INDEX downto DATA_STORAGE_CH2_WRITE_CW_BIT_INDEX),
                    addra => dataStorageCounter,
                    dina => an7606data,
                    clkb => videoClk,
                    enb => '1',
                    addrb => bramReadAddress,
                    doutb => ch2BramData);

    ---------------------------------------------------------------------------
    -- Sample -> row on the screen.  A trace pixel is drawn where the row
    -- of the stored sample matches the row being drawn.
    ---------------------------------------------------------------------------
    ch1Pixel <= twosToPixel(signed(ch1BramData));
    ch2Pixel <= twosToPixel(signed(ch2BramData));
    triggerVoltPixel <= twosToPixel(triggerVolt16bitSigned);

    ch1 <= '1' when (ch1Pixel = pixelVert) else '0';
    ch2 <= '1' when (ch2Pixel = pixelVert) else '0';

    ---------------------------------------------------------------------------
    -- Video (same as Lab 2)
    ---------------------------------------------------------------------------
    reset <= not resetn;
    hdmiOen <= '1';             -- enable the HDMI output on the ALINX board

    vc: clk_wiz_0
        PORT MAP (
            clk_in1 => clk,
            clk_out1 => videoClk,
            resetn => resetn,
            locked => clkLocked,
            clk_out2 => videoClk5x);

    -- The video logic uses resetn directly, like the reference design.
    -- resetn also holds the clocking wizard in reset, so videoClk is not
    -- running when resetn changes; it starts about 10 us after resetn goes
    -- high.  videoSignalGenerator and scopeFace start from their initial
    -- values (counters at 0) and count from the first videoClk edge, which
    -- puts h_cnt at 64 and v_cnt at 31 at 700 us, as in the reference.
    vsg: videoSignalGenerator
        PORT MAP (
            clk => videoClk,
            resetn => resetn,
            hs => hs,
            vs => vs,
            de => de,
            pixelHorz => pixelHorz,
            pixelVert => pixelVert);

    sf: scopeFace
        PORT MAP (
            clk => videoClk,
            resetn => resetn,
            pixelHorz => pixelHorz,
            pixelVert => pixelVert,
            triggerVolt => triggerVoltPixel,
            triggerTime => triggerTimePixel,
            red => red,
            green => green,
            blue => blue,
            ch1 => ch1,
            ch1Enb => ch1Enb,                   -- Lab 6: from the ARM
            ch2 => ch2,
            ch2Enb => ch2Enb);

    hdmi_inst: hdmi_tx_0
        PORT MAP (
            pix_clk => videoClk,
            pix_clkx5 => videoClk5x,
            pix_clk_locked => clkLocked,
            rst => reset,
            red => red,
            green => green,
            blue => blue,
            hsync => hs,
            vsync => vs,
            vde => de,
            aux0_din => "0000",
            aux1_din => "0000",
            aux2_din => "0000",
            ade => '0',
            TMDS_CLK_P => tmdsClkP,
            TMDS_CLK_N => tmdsClkN,
            TMDS_DATA_P => tmdsDataP,
            TMDS_DATA_N => tmdsDataN);

end behavior;
