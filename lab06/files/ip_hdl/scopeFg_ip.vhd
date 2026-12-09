----------------------------------------------------------------------------------
-- Name:    Raphael Dickinson
-- Course:  EENG 484 - Advanced Digital Design
-- Lab:     Lab 6 - Software control of custom IP hardware
-- File:    scopeFg_ip.vhd
-- Date:    Fall 2026
--
-- Purp:    Top level of the scopeFg_ip AXI IP (the file the "Create and
--          Package New IP" wizard makes).  It only passes the AXI bus and the
--          user ports through to scopeFg_ip_slave_lite_v1_0_S00_AXI, where all
--          of the logic is.
--
--          User ports (made external in the block design, pinned in the XDC)
--            an7606*      AD7606 on the AN706 module, header J10
--            tmds*, hdmiOen  HDMI output
--            pwm1, pwm2   function generator PWMs, J11 pins 3 and 4
--
-- Documentation: <list any assistance you received here>
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity scopeFg_ip is
	generic (
		-- Users to add parameters here

		-- User parameters ends

		-- Parameters of Axi Slave Bus Interface S00_AXI
		C_S00_AXI_DATA_WIDTH	: integer	:= 32;
		C_S00_AXI_ADDR_WIDTH	: integer	:= 7
	);
	port (
		-- Users to add ports here
		an7606data   : in  std_logic_vector(15 downto 0);
		an7606busy   : in  std_logic;
		an7606convst : out std_logic;
		an7606cs     : out std_logic;
		an7606rd     : out std_logic;
		an7606reset  : out std_logic;
		an7606od     : out std_logic_vector(2 downto 0);
		tmdsDataP    : out std_logic_vector(2 downto 0);
		tmdsDataN    : out std_logic_vector(2 downto 0);
		tmdsClkP     : out std_logic;
		tmdsClkN     : out std_logic;
		hdmiOen      : out std_logic;
		pwm1         : out std_logic;
		pwm2         : out std_logic;
		-- User ports ends

		-- Ports of Axi Slave Bus Interface S00_AXI
		s00_axi_aclk	: in std_logic;
		s00_axi_aresetn	: in std_logic;
		s00_axi_awaddr	: in std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_awprot	: in std_logic_vector(2 downto 0);
		s00_axi_awvalid	: in std_logic;
		s00_axi_awready	: out std_logic;
		s00_axi_wdata	: in std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_wstrb	: in std_logic_vector((C_S00_AXI_DATA_WIDTH/8)-1 downto 0);
		s00_axi_wvalid	: in std_logic;
		s00_axi_wready	: out std_logic;
		s00_axi_bresp	: out std_logic_vector(1 downto 0);
		s00_axi_bvalid	: out std_logic;
		s00_axi_bready	: in std_logic;
		s00_axi_araddr	: in std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_arprot	: in std_logic_vector(2 downto 0);
		s00_axi_arvalid	: in std_logic;
		s00_axi_arready	: out std_logic;
		s00_axi_rdata	: out std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_rresp	: out std_logic_vector(1 downto 0);
		s00_axi_rvalid	: out std_logic;
		s00_axi_rready	: in std_logic
	);
end scopeFg_ip;

architecture arch_imp of scopeFg_ip is

	-- component declaration
	component scopeFg_ip_slave_lite_v1_0_S00_AXI is
		generic (
		MEASURE_GATE_CLOCKS : natural := 50_000_000;
		CAPTURE_DEPTH_BITS  : natural := 14;
		C_S_AXI_DATA_WIDTH	: integer	:= 32;
		C_S_AXI_ADDR_WIDTH	: integer	:= 7
		);
		port (
		an7606data   : in  std_logic_vector(15 downto 0);
		an7606busy   : in  std_logic;
		an7606convst : out std_logic;
		an7606cs     : out std_logic;
		an7606rd     : out std_logic;
		an7606reset  : out std_logic;
		an7606od     : out std_logic_vector(2 downto 0);
		tmdsDataP    : out std_logic_vector(2 downto 0);
		tmdsDataN    : out std_logic_vector(2 downto 0);
		tmdsClkP     : out std_logic;
		tmdsClkN     : out std_logic;
		hdmiOen      : out std_logic;
		pwm1         : out std_logic;
		pwm2         : out std_logic;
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
	end component scopeFg_ip_slave_lite_v1_0_S00_AXI;

begin

-- Instantiation of Axi Bus Interface S00_AXI
scopeFg_ip_slave_lite_v1_0_S00_AXI_inst : scopeFg_ip_slave_lite_v1_0_S00_AXI
	generic map (
		C_S_AXI_DATA_WIDTH	=> C_S00_AXI_DATA_WIDTH,
		C_S_AXI_ADDR_WIDTH	=> C_S00_AXI_ADDR_WIDTH
	)
	port map (
		an7606data   => an7606data,
		an7606busy   => an7606busy,
		an7606convst => an7606convst,
		an7606cs     => an7606cs,
		an7606rd     => an7606rd,
		an7606reset  => an7606reset,
		an7606od     => an7606od,
		tmdsDataP    => tmdsDataP,
		tmdsDataN    => tmdsDataN,
		tmdsClkP     => tmdsClkP,
		tmdsClkN     => tmdsClkN,
		hdmiOen      => hdmiOen,
		pwm1         => pwm1,
		pwm2         => pwm2,
		S_AXI_ACLK	=> s00_axi_aclk,
		S_AXI_ARESETN	=> s00_axi_aresetn,
		S_AXI_AWADDR	=> s00_axi_awaddr,
		S_AXI_AWPROT	=> s00_axi_awprot,
		S_AXI_AWVALID	=> s00_axi_awvalid,
		S_AXI_AWREADY	=> s00_axi_awready,
		S_AXI_WDATA	=> s00_axi_wdata,
		S_AXI_WSTRB	=> s00_axi_wstrb,
		S_AXI_WVALID	=> s00_axi_wvalid,
		S_AXI_WREADY	=> s00_axi_wready,
		S_AXI_BRESP	=> s00_axi_bresp,
		S_AXI_BVALID	=> s00_axi_bvalid,
		S_AXI_BREADY	=> s00_axi_bready,
		S_AXI_ARADDR	=> s00_axi_araddr,
		S_AXI_ARPROT	=> s00_axi_arprot,
		S_AXI_ARVALID	=> s00_axi_arvalid,
		S_AXI_ARREADY	=> s00_axi_arready,
		S_AXI_RDATA	=> s00_axi_rdata,
		S_AXI_RRESP	=> s00_axi_rresp,
		S_AXI_RVALID	=> s00_axi_rvalid,
		S_AXI_RREADY	=> s00_axi_rready
	);

	-- Add user logic here

	-- User logic ends

end arch_imp;
