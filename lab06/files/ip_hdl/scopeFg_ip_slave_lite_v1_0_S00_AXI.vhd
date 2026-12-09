----------------------------------------------------------------------------------
-- Name:    Raphael Dickinson
-- Course:  EENG 484 - Advanced Digital Design
-- Lab:     Lab 6 - Software control of custom IP hardware
-- File:    scopeFg_ip_slave_lite_v1_0_S00_AXI.vhd
-- Date:    Fall 2026
--
-- Purp:    AXI4-Lite slave of the scopeFg_ip IP: thirty-two 32-bit register
--          slots (20 used) between the ARM and the oscilloscope
--          (acquireToHDMI) plus the two-channel function generator
--          (fgChannel x2).
--
--          The bus handshake below is the logic from the Xilinx "Create and
--          Package New IP" AXI4-Lite template.  Everything under USER LOGIC is
--          new for Lab 6.
--
--          Register map (offset from the IP base address)
--          -------------------------------------------------------------------
--          0x00 slv_reg0  SCOPE_CTRL     R/W  reset 0x80000003
--                 [0]  ch1 trace on            [1]  ch2 trace on
--                 [2]  1 forced mode, 0 trigger mode
--                 [3]  single capture: 0 -> 1 takes one screen (forced mode)
--                 [5:4] sample rate 00 166.7k, 01 83.3k, 10 41.7k, 11 20.8 kS/s
--                 [6]  1 trigger on ch2, 0 trigger on ch1
--                 [7]  1 trigger level forced to 0 V
--                 [31] scope run: 0 holds the scope (AD7606 FSM, clock
--                      wizard, HDMI) in reset; resetn_int = ARESETN and [31]
--          0x04 slv_reg1  TRIGGER_LEVEL  R/W  [15:0] signed AD7606 counts
--          0x08 slv_reg2  FG1_CTRL       R/W  [0] enable  [1] 0 sine, 1 sinc
--          0x0C slv_reg3  FG1_FREQ       R/W  [19:0] frequency in Hz
--          0x10 slv_reg4  FG2_CTRL       R/W  [0] enable  [1] 0 sine, 1 sinc
--          0x14 slv_reg5  FG2_FREQ       R/W  [19:0] frequency in Hz
--          0x18 slv_reg6  FLAG_CTRL      R/W  [7:0] flag clear (write 1 then 0)
--                                             [8]   capture hold
--          0x1C slv_reg7  CAPTURE_INDEX  R/W  [13:0] 0 = oldest .. 16383 = newest
--          0x20           FLAGS          R    [0] CAPTURE_DONE  buffer full and held
--                                             [1] NEW_SAMPLE    new ch1/ch2 pair
--                                             [2] SCOPE_FRAME   new screen stored
--                                             [3] MEASURE_READY new p-p / freq
--                                             [4] OVERRUN       NEW_SAMPLE was
--                                                 still set when the next pair came
--          0x24           CAPTURE_DATA   R    [31:16] ch2  [15:0] ch1 at CAPTURE_INDEX
--          0x28           LIVE_SAMPLE    R    [31:16] ch2  [15:0] ch1, newest pair
--          0x2C           CH1_PP         R    [16:0] ch1 peak-to-peak, counts
--          0x30           CH2_PP         R    [16:0] ch2 peak-to-peak, counts
--          0x34           CH1_FREQ       R    [23:0] ch1 frequency, Hz
--          0x38           CH2_FREQ       R    [23:0] ch2 frequency, Hz
--          0x3C           STATUS         R    [9:0] scope status word,
--                                             [30:16] pairs held in the capture buffer
--          0x40           CH1_MAXMIN     R    [31:16] ch1 max, [15:0] ch1 min (last gate)
--          0x44           CH2_MAXMIN     R    [31:16] ch2 max, [15:0] ch2 min (last gate)
--          0x48           CAPTURE_LENGTH R    capture buffer length, 16384
--          0x4C           VERSION        R    0x00060002 (Lab 6, hardware revision 2)
--          0x50 - 0x7C                   R    0
--
--          AD7606 counts: 6553.6 per volt, 1 count = 0.1526 mV (+/-5 V range).
--
-- Documentation: <list any assistance you received here>
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.acquireToHDMI_package.all;
use work.basicBuildingBlocks_package.all;
use work.scopeFg_package.all;

entity scopeFg_ip_slave_lite_v1_0_S00_AXI is
	generic (
		-- Users to add parameters here
		MEASURE_GATE_CLOCKS : natural := 50_000_000;    -- 1 s at 50 MHz
		CAPTURE_DEPTH_BITS  : natural := 14;            -- 16384 sample pairs
		-- User parameters ends

		C_S_AXI_DATA_WIDTH	: integer	:= 32;
		C_S_AXI_ADDR_WIDTH	: integer	:= 7
	);
	port (
		-- Users to add ports here
		-- AD7606 (AN706 on header J10)
		an7606data   : in  STD_LOGIC_VECTOR(15 downto 0);
		an7606busy   : in  STD_LOGIC;
		an7606convst : out STD_LOGIC;
		an7606cs     : out STD_LOGIC;
		an7606rd     : out STD_LOGIC;
		an7606reset  : out STD_LOGIC;
		an7606od     : out STD_LOGIC_VECTOR(2 downto 0);
		-- HDMI
		tmdsDataP    : out STD_LOGIC_VECTOR(2 downto 0);
		tmdsDataN    : out STD_LOGIC_VECTOR(2 downto 0);
		tmdsClkP     : out STD_LOGIC;
		tmdsClkN     : out STD_LOGIC;
		hdmiOen      : out STD_LOGIC;
		-- Function generator PWM outputs (to the RC filters)
		pwm1         : out STD_LOGIC;
		pwm2         : out STD_LOGIC;
		-- User ports ends

		S_AXI_ACLK	: in std_logic;
		S_AXI_ARESETN	: in std_logic;
		S_AXI_AWADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		S_AXI_AWPROT	: in std_logic_vector(2 downto 0);
		S_AXI_AWVALID	: in std_logic;
		S_AXI_AWREADY	: out std_logic;
		S_AXI_WDATA	: in std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		S_AXI_WSTRB	: in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
		S_AXI_WVALID	: in std_logic;
		S_AXI_WREADY	: out std_logic;
		S_AXI_BRESP	: out std_logic_vector(1 downto 0);
		S_AXI_BVALID	: out std_logic;
		S_AXI_BREADY	: in std_logic;
		S_AXI_ARADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		S_AXI_ARPROT	: in std_logic_vector(2 downto 0);
		S_AXI_ARVALID	: in std_logic;
		S_AXI_ARREADY	: out std_logic;
		S_AXI_RDATA	: out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		S_AXI_RRESP	: out std_logic_vector(1 downto 0);
		S_AXI_RVALID	: out std_logic;
		S_AXI_RREADY	: in std_logic
	);
end scopeFg_ip_slave_lite_v1_0_S00_AXI;

architecture arch_imp of scopeFg_ip_slave_lite_v1_0_S00_AXI is

	-- AXI4LITE signals
	signal axi_awaddr	: std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
	signal axi_awready	: std_logic;
	signal axi_wready	: std_logic;
	signal axi_bresp	: std_logic_vector(1 downto 0);
	signal axi_bvalid	: std_logic;
	signal axi_araddr	: std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
	signal axi_arready	: std_logic;
	signal axi_rdata	: std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal axi_rresp	: std_logic_vector(1 downto 0);
	signal axi_rvalid	: std_logic;

	-- ADDR_LSB = 2 for 32-bit registers; OPT_MEM_ADDR_BITS = 4 for 32 registers
	constant ADDR_LSB  : integer := (C_S_AXI_DATA_WIDTH/32)+ 1;
	constant OPT_MEM_ADDR_BITS : integer := 4;

	---- Slave registers written by the ARM
	signal slv_reg0	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg1	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg2	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg3	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg4	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg5	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg6	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg7	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg_rden	: std_logic;
	signal slv_reg_wren	: std_logic;
	signal reg_data_out	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal byte_index	: integer;
	signal aw_en	: std_logic;

	constant SCOPE_CTRL_RESET : std_logic_vector(31 downto 0) := x"80000003";
	constant IP_VERSION : std_logic_vector(31 downto 0) := x"00060002";

	---- User logic signals
	-- Scope
	signal resetn_int : STD_LOGIC;
	signal singleCaptureDelayed, singleCapturePulse : STD_LOGIC;
	signal triggerLevel : SIGNED(15 downto 0);
	signal ch1Sample, ch2Sample : STD_LOGIC_VECTOR(15 downto 0);
	signal sampleValid, frameCaptured : STD_LOGIC;
	signal scopeStatus : STD_LOGIC_VECTOR(SW_WIDTH - 1 downto 0);
	-- Measurements
	signal gateCount : unsigned(25 downto 0);
	signal gatePulse : STD_LOGIC;
	signal ch1PeakToPeak, ch2PeakToPeak : STD_LOGIC_VECTOR(16 downto 0);
	signal ch1FrequencyHz, ch2FrequencyHz : STD_LOGIC_VECTOR(23 downto 0);
	signal ch1Max, ch1Min, ch2Max, ch2Min : STD_LOGIC_VECTOR(15 downto 0);
	-- 16384-sample capture
	signal captureData : STD_LOGIC_VECTOR(31 downto 0);
	signal captureCount : STD_LOGIC_VECTOR(CAPTURE_DEPTH_BITS downto 0);
	signal captureDone : STD_LOGIC;
	-- Flags
	signal flagSet, flagQ : STD_LOGIC_VECTOR(7 downto 0);

begin
	-- I/O Connections assignments

	S_AXI_AWREADY	<= axi_awready;
	S_AXI_WREADY	<= axi_wready;
	S_AXI_BRESP	<= axi_bresp;
	S_AXI_BVALID	<= axi_bvalid;
	S_AXI_ARREADY	<= axi_arready;
	S_AXI_RDATA	<= axi_rdata;
	S_AXI_RRESP	<= axi_rresp;
	S_AXI_RVALID	<= axi_rvalid;

	-- axi_awready is asserted for one clock when both S_AXI_AWVALID and
	-- S_AXI_WVALID are asserted.  It is de-asserted on reset.
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_awready <= '0';
	      aw_en <= '1';
	    else
	      if (axi_awready = '0' and S_AXI_AWVALID = '1' and S_AXI_WVALID = '1' and aw_en = '1') then
	        axi_awready <= '1';
	        aw_en <= '0';
	      elsif (S_AXI_BREADY = '1' and axi_bvalid = '1') then
	        aw_en <= '1';
	        axi_awready <= '0';
	      else
	        axi_awready <= '0';
	      end if;
	    end if;
	  end if;
	end process;

	-- Latch the write address when both address and data are valid
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_awaddr <= (others => '0');
	    else
	      if (axi_awready = '0' and S_AXI_AWVALID = '1' and S_AXI_WVALID = '1' and aw_en = '1') then
	        axi_awaddr <= S_AXI_AWADDR;
	      end if;
	    end if;
	  end if;
	end process;

	-- axi_wready is asserted for one clock when both S_AXI_AWVALID and
	-- S_AXI_WVALID are asserted.
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_wready <= '0';
	    else
	      if (axi_wready = '0' and S_AXI_WVALID = '1' and S_AXI_AWVALID = '1' and aw_en = '1') then
	        axi_wready <= '1';
	      else
	        axi_wready <= '0';
	      end if;
	    end if;
	  end if;
	end process;

	-- Register write.  Only offsets 0x00 - 0x1C can be written; the rest are
	-- read-only views of the hardware, so writes to them are ignored.
	slv_reg_wren <= axi_wready and S_AXI_WVALID and axi_awready and S_AXI_AWVALID ;

	process (S_AXI_ACLK)
	variable loc_addr :std_logic_vector(OPT_MEM_ADDR_BITS downto 0);
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      slv_reg0 <= SCOPE_CTRL_RESET;
	      slv_reg1 <= (others => '0');
	      slv_reg2 <= (others => '0');
	      slv_reg3 <= (others => '0');
	      slv_reg4 <= (others => '0');
	      slv_reg5 <= (others => '0');
	      slv_reg6 <= (others => '0');
	      slv_reg7 <= (others => '0');
	    else
	      loc_addr := axi_awaddr(ADDR_LSB + OPT_MEM_ADDR_BITS downto ADDR_LSB);
	      if (slv_reg_wren = '1') then
	        case loc_addr is
	          when b"00000" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg0(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00001" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg1(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00010" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg2(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00011" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg3(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00100" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg4(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00101" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg5(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00110" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg6(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"00111" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg7(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when others =>
	            null;                                   -- read-only registers
	        end case;
	      end if;
	    end if;
	  end if;
	end process;

	-- Write response.  axi_bvalid is asserted after the write and held
	-- until the master takes it with S_AXI_BREADY.
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_bvalid  <= '0';
	      axi_bresp   <= "00";
	    else
	      if (axi_awready = '1' and S_AXI_AWVALID = '1' and axi_wready = '1' and S_AXI_WVALID = '1' and axi_bvalid = '0'  ) then
	        axi_bvalid <= '1';
	        axi_bresp  <= "00";                         -- OKAY
	      elsif (S_AXI_BREADY = '1' and axi_bvalid = '1') then
	        axi_bvalid <= '0';
	      end if;
	    end if;
	  end if;
	end process;

	-- axi_arready is asserted for one clock when S_AXI_ARVALID is asserted;
	-- the read address is latched at the same time.
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_arready <= '0';
	      axi_araddr  <= (others => '1');
	    else
	      if (axi_arready = '0' and S_AXI_ARVALID = '1') then
	        axi_arready <= '1';
	        axi_araddr  <= S_AXI_ARADDR;
	      else
	        axi_arready <= '0';
	      end if;
	    end if;
	  end if;
	end process;

	-- axi_rvalid is asserted for one clock when both S_AXI_ARVALID and
	-- axi_arready are asserted, and held until S_AXI_RREADY.
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_rvalid <= '0';
	      axi_rresp  <= "00";
	    else
	      if (axi_arready = '1' and S_AXI_ARVALID = '1' and axi_rvalid = '0') then
	        axi_rvalid <= '1';
	        axi_rresp  <= "00";                         -- OKAY
	      elsif (axi_rvalid = '1' and S_AXI_RREADY = '1') then
	        axi_rvalid <= '0';
	      end if;
	    end if;
	  end if;
	end process;

	-- Read mux.  Offsets 0x00 - 0x1C read back what the ARM wrote; 0x20 - 0x4C
	-- come from the hardware; 0x50 - 0x7C read 0.
	slv_reg_rden <= axi_arready and S_AXI_ARVALID and (not axi_rvalid) ;

	process (slv_reg0, slv_reg1, slv_reg2, slv_reg3, slv_reg4, slv_reg5, slv_reg6, slv_reg7,
	         flagQ, captureData, ch1Sample, ch2Sample, ch1PeakToPeak, ch2PeakToPeak,
	         ch1FrequencyHz, ch2FrequencyHz, scopeStatus, captureCount,
	         ch1Max, ch1Min, ch2Max, ch2Min, axi_araddr)
	variable loc_addr :std_logic_vector(OPT_MEM_ADDR_BITS downto 0);
	begin
	    loc_addr := axi_araddr(ADDR_LSB + OPT_MEM_ADDR_BITS downto ADDR_LSB);
	    reg_data_out <= (others => '0');
	    case loc_addr is
	      when b"00000" => reg_data_out <= slv_reg0;
	      when b"00001" => reg_data_out <= slv_reg1;
	      when b"00010" => reg_data_out <= slv_reg2;
	      when b"00011" => reg_data_out <= slv_reg3;
	      when b"00100" => reg_data_out <= slv_reg4;
	      when b"00101" => reg_data_out <= slv_reg5;
	      when b"00110" => reg_data_out <= slv_reg6;
	      when b"00111" => reg_data_out <= slv_reg7;
	      when b"01000" => reg_data_out(7 downto 0) <= flagQ;                      -- FLAGS
	      when b"01001" => reg_data_out <= captureData;                            -- CAPTURE_DATA
	      when b"01010" => reg_data_out <= ch2Sample & ch1Sample;                  -- LIVE_SAMPLE
	      when b"01011" => reg_data_out(16 downto 0) <= ch1PeakToPeak;             -- CH1_PP
	      when b"01100" => reg_data_out(16 downto 0) <= ch2PeakToPeak;             -- CH2_PP
	      when b"01101" => reg_data_out(23 downto 0) <= ch1FrequencyHz;            -- CH1_FREQ
	      when b"01110" => reg_data_out(23 downto 0) <= ch2FrequencyHz;            -- CH2_FREQ
	      when b"01111" =>                                                         -- STATUS
	        reg_data_out(SW_WIDTH - 1 downto 0) <= scopeStatus;
	        reg_data_out(16 + CAPTURE_DEPTH_BITS downto 16) <= captureCount;
	      when b"10000" => reg_data_out <= ch1Max & ch1Min;                        -- CH1_MAXMIN
	      when b"10001" => reg_data_out <= ch2Max & ch2Min;                        -- CH2_MAXMIN
	      when b"10010" =>                                                         -- CAPTURE_LENGTH
	        reg_data_out <= std_logic_vector(to_unsigned(2**CAPTURE_DEPTH_BITS, 32));
	      when b"10011" => reg_data_out <= IP_VERSION;                             -- VERSION
	      when others  => reg_data_out <= (others => '0');
	    end case;
	end process;

	-- Output register for read data
	process( S_AXI_ACLK ) is
	begin
	  if (rising_edge (S_AXI_ACLK)) then
	    if ( S_AXI_ARESETN = '0' ) then
	      axi_rdata  <= (others => '0');
	    else
	      if (slv_reg_rden = '1') then
	          axi_rdata <= reg_data_out;
	      end if;
	    end if;
	  end if;
	end process;


	-- Add user logic here
	---------------------------------------------------------------------------
	-- Oscilloscope.  SCOPE_CTRL(31) is the software reset suggested in the lab:
	-- with it at '0' the scope (FSM, datapath, clock wizard, HDMI) is held in
	-- reset while the AXI registers and the function generator keep running.
	---------------------------------------------------------------------------
	resetn_int <= S_AXI_ARESETN and slv_reg0(31);

	-- SCOPE_CTRL(3) 0 -> 1 makes a one-clock single-capture pulse
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if (S_AXI_ARESETN = '0') then
	      singleCaptureDelayed <= '0';
	    else
	      singleCaptureDelayed <= slv_reg0(3);
	    end if;
	  end if;
	end process;
	singleCapturePulse <= slv_reg0(3) and not singleCaptureDelayed;

	triggerLevel <= (others => '0') when (slv_reg0(7) = '1') else signed(slv_reg1(15 downto 0));

	scope_inst: acquireToHDMI
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => resetn_int,
	        forcedMode => slv_reg0(2),
	        singleForcedTrigger => singleCapturePulse,
	        triggerOnCh2 => slv_reg0(6),
	        triggerVolt16bitSigned => triggerLevel,
	        sampleRateSelect => slv_reg0(5 downto 4),
	        ch1Enb => slv_reg0(0),
	        ch2Enb => slv_reg0(1),
	        ch1Sample => ch1Sample,
	        ch2Sample => ch2Sample,
	        sampleValid => sampleValid,
	        frameCaptured => frameCaptured,
	        status => scopeStatus,
	        an7606data => an7606data,
	        an7606convst => an7606convst,
	        an7606cs => an7606cs,
	        an7606rd => an7606rd,
	        an7606reset => an7606reset,
	        an7606od => an7606od,
	        an7606busy => an7606busy,
	        tmdsDataP => tmdsDataP,
	        tmdsDataN => tmdsDataN,
	        tmdsClkP => tmdsClkP,
	        tmdsClkN => tmdsClkN,
	        hdmiOen => hdmiOen);

	---------------------------------------------------------------------------
	-- Function generator: two independent DDS channels driving the PWMs.
	---------------------------------------------------------------------------
	fg1_inst: fgChannel
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => S_AXI_ARESETN,
	        enable => slv_reg2(0),
	        waveSelect => slv_reg2(1),
	        frequencyHz => slv_reg3(19 downto 0),
	        lutIndex => open,
	        dutyCycle => open,
	        pwmSignal => pwm1);

	fg2_inst: fgChannel
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => S_AXI_ARESETN,
	        enable => slv_reg4(0),
	        waveSelect => slv_reg4(1),
	        frequencyHz => slv_reg5(19 downto 0),
	        lutIndex => open,
	        dutyCycle => open,
	        pwmSignal => pwm2);

	---------------------------------------------------------------------------
	-- Measurement gate: one clock every MEASURE_GATE_CLOCKS (1 s)
	---------------------------------------------------------------------------
	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if (resetn_int = '0') then
	      gateCount <= (others => '0');
	      gatePulse <= '0';
	    elsif (gateCount = MEASURE_GATE_CLOCKS - 1) then
	      gateCount <= (others => '0');
	      gatePulse <= '1';
	    else
	      gateCount <= gateCount + 1;
	      gatePulse <= '0';
	    end if;
	  end if;
	end process;

	ch1Measure: signalMeasure
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => resetn_int,
	        sampleValid => sampleValid,
	        sample => ch1Sample,
	        gate => gatePulse,
	        peakToPeak => ch1PeakToPeak,
	        maxValue => ch1Max,
	        minValue => ch1Min,
	        frequencyHz => ch1FrequencyHz);

	ch2Measure: signalMeasure
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => resetn_int,
	        sampleValid => sampleValid,
	        sample => ch2Sample,
	        gate => gatePulse,
	        peakToPeak => ch2PeakToPeak,
	        maxValue => ch2Max,
	        minValue => ch2Min,
	        frequencyHz => ch2FrequencyHz);

	---------------------------------------------------------------------------
	-- Last 16384 sample pairs in block RAM, held by FLAG_CTRL(8), read with
	-- CAPTURE_INDEX.  The ARM uses the newest 64 for the sample listing and
	-- up to all of them for the FFT.
	---------------------------------------------------------------------------
	capture_inst: sampleCapture
	    GENERIC MAP ( DEPTH_BITS => CAPTURE_DEPTH_BITS )
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => resetn_int,
	        sampleValid => sampleValid,
	        ch1Sample => ch1Sample,
	        ch2Sample => ch2Sample,
	        hold => slv_reg6(8),
	        readIndex => slv_reg7(CAPTURE_DEPTH_BITS - 1 downto 0),
	        readData => captureData,
	        count => captureCount,
	        done => captureDone);

	---------------------------------------------------------------------------
	-- Flag register (course flagRegister).  Hardware sets, the ARM clears by
	-- writing a 1 to the bit in FLAG_CTRL and then a 0.
	---------------------------------------------------------------------------
	flagSet(0) <= captureDone;
	flagSet(1) <= sampleValid;
	flagSet(2) <= frameCaptured;
	flagSet(3) <= gatePulse;
	flagSet(4) <= sampleValid and flagQ(1);
	flagSet(7 downto 5) <= (others => '0');

	flags_inst: flagRegister
	    GENERIC MAP (8)
	    PORT MAP (
	        clk => S_AXI_ACLK,
	        resetn => S_AXI_ARESETN,
	        set => flagSet,
	        clear => slv_reg6(7 downto 0),
	        Q => flagQ);
	-- User logic ends

end arch_imp;
