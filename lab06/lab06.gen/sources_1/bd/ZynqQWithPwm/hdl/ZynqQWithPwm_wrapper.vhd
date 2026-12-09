--Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
--Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
----------------------------------------------------------------------------------
--Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
--Date        : Tue Dec  8 21:00:30 2026
--Host        : R-Zenbook running 64-bit major release  (build 9200)
--Command     : generate_target ZynqQWithPwm_wrapper.bd
--Design      : ZynqQWithPwm_wrapper
--Purpose     : IP block netlist
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;
entity ZynqQWithPwm_wrapper is
  port (
    DDR_addr : inout STD_LOGIC_VECTOR ( 14 downto 0 );
    DDR_ba : inout STD_LOGIC_VECTOR ( 2 downto 0 );
    DDR_cas_n : inout STD_LOGIC;
    DDR_ck_n : inout STD_LOGIC;
    DDR_ck_p : inout STD_LOGIC;
    DDR_cke : inout STD_LOGIC;
    DDR_cs_n : inout STD_LOGIC;
    DDR_dm : inout STD_LOGIC_VECTOR ( 3 downto 0 );
    DDR_dq : inout STD_LOGIC_VECTOR ( 31 downto 0 );
    DDR_dqs_n : inout STD_LOGIC_VECTOR ( 3 downto 0 );
    DDR_dqs_p : inout STD_LOGIC_VECTOR ( 3 downto 0 );
    DDR_odt : inout STD_LOGIC;
    DDR_ras_n : inout STD_LOGIC;
    DDR_reset_n : inout STD_LOGIC;
    DDR_we_n : inout STD_LOGIC;
    FIXED_IO_ddr_vrn : inout STD_LOGIC;
    FIXED_IO_ddr_vrp : inout STD_LOGIC;
    FIXED_IO_mio : inout STD_LOGIC_VECTOR ( 53 downto 0 );
    FIXED_IO_ps_clk : inout STD_LOGIC;
    FIXED_IO_ps_porb : inout STD_LOGIC;
    FIXED_IO_ps_srstb : inout STD_LOGIC;
    an7606busy_0 : in STD_LOGIC;
    an7606convst_0 : out STD_LOGIC;
    an7606cs_0 : out STD_LOGIC;
    an7606data_0 : in STD_LOGIC_VECTOR ( 15 downto 0 );
    an7606od_0 : out STD_LOGIC_VECTOR ( 2 downto 0 );
    an7606rd_0 : out STD_LOGIC;
    an7606reset_0 : out STD_LOGIC;
    hdmiOen_0 : out STD_LOGIC;
    pwm1_0 : out STD_LOGIC;
    pwm2_0 : out STD_LOGIC;
    tmdsClkN_0 : out STD_LOGIC;
    tmdsClkP_0 : out STD_LOGIC;
    tmdsDataN_0 : out STD_LOGIC_VECTOR ( 2 downto 0 );
    tmdsDataP_0 : out STD_LOGIC_VECTOR ( 2 downto 0 )
  );
end ZynqQWithPwm_wrapper;

architecture STRUCTURE of ZynqQWithPwm_wrapper is
  component ZynqQWithPwm is
  port (
    DDR_cas_n : inout STD_LOGIC;
    DDR_cke : inout STD_LOGIC;
    DDR_ck_n : inout STD_LOGIC;
    DDR_ck_p : inout STD_LOGIC;
    DDR_cs_n : inout STD_LOGIC;
    DDR_reset_n : inout STD_LOGIC;
    DDR_odt : inout STD_LOGIC;
    DDR_ras_n : inout STD_LOGIC;
    DDR_we_n : inout STD_LOGIC;
    DDR_ba : inout STD_LOGIC_VECTOR ( 2 downto 0 );
    DDR_addr : inout STD_LOGIC_VECTOR ( 14 downto 0 );
    DDR_dm : inout STD_LOGIC_VECTOR ( 3 downto 0 );
    DDR_dq : inout STD_LOGIC_VECTOR ( 31 downto 0 );
    DDR_dqs_n : inout STD_LOGIC_VECTOR ( 3 downto 0 );
    DDR_dqs_p : inout STD_LOGIC_VECTOR ( 3 downto 0 );
    FIXED_IO_mio : inout STD_LOGIC_VECTOR ( 53 downto 0 );
    FIXED_IO_ddr_vrn : inout STD_LOGIC;
    FIXED_IO_ddr_vrp : inout STD_LOGIC;
    FIXED_IO_ps_srstb : inout STD_LOGIC;
    FIXED_IO_ps_clk : inout STD_LOGIC;
    FIXED_IO_ps_porb : inout STD_LOGIC;
    an7606data_0 : in STD_LOGIC_VECTOR ( 15 downto 0 );
    an7606busy_0 : in STD_LOGIC;
    an7606convst_0 : out STD_LOGIC;
    an7606cs_0 : out STD_LOGIC;
    an7606rd_0 : out STD_LOGIC;
    an7606reset_0 : out STD_LOGIC;
    an7606od_0 : out STD_LOGIC_VECTOR ( 2 downto 0 );
    tmdsDataP_0 : out STD_LOGIC_VECTOR ( 2 downto 0 );
    tmdsDataN_0 : out STD_LOGIC_VECTOR ( 2 downto 0 );
    tmdsClkP_0 : out STD_LOGIC;
    tmdsClkN_0 : out STD_LOGIC;
    hdmiOen_0 : out STD_LOGIC;
    pwm1_0 : out STD_LOGIC;
    pwm2_0 : out STD_LOGIC
  );
  end component ZynqQWithPwm;
begin
ZynqQWithPwm_i: component ZynqQWithPwm
     port map (
      DDR_addr(14 downto 0) => DDR_addr(14 downto 0),
      DDR_ba(2 downto 0) => DDR_ba(2 downto 0),
      DDR_cas_n => DDR_cas_n,
      DDR_ck_n => DDR_ck_n,
      DDR_ck_p => DDR_ck_p,
      DDR_cke => DDR_cke,
      DDR_cs_n => DDR_cs_n,
      DDR_dm(3 downto 0) => DDR_dm(3 downto 0),
      DDR_dq(31 downto 0) => DDR_dq(31 downto 0),
      DDR_dqs_n(3 downto 0) => DDR_dqs_n(3 downto 0),
      DDR_dqs_p(3 downto 0) => DDR_dqs_p(3 downto 0),
      DDR_odt => DDR_odt,
      DDR_ras_n => DDR_ras_n,
      DDR_reset_n => DDR_reset_n,
      DDR_we_n => DDR_we_n,
      FIXED_IO_ddr_vrn => FIXED_IO_ddr_vrn,
      FIXED_IO_ddr_vrp => FIXED_IO_ddr_vrp,
      FIXED_IO_mio(53 downto 0) => FIXED_IO_mio(53 downto 0),
      FIXED_IO_ps_clk => FIXED_IO_ps_clk,
      FIXED_IO_ps_porb => FIXED_IO_ps_porb,
      FIXED_IO_ps_srstb => FIXED_IO_ps_srstb,
      an7606busy_0 => an7606busy_0,
      an7606convst_0 => an7606convst_0,
      an7606cs_0 => an7606cs_0,
      an7606data_0(15 downto 0) => an7606data_0(15 downto 0),
      an7606od_0(2 downto 0) => an7606od_0(2 downto 0),
      an7606rd_0 => an7606rd_0,
      an7606reset_0 => an7606reset_0,
      hdmiOen_0 => hdmiOen_0,
      pwm1_0 => pwm1_0,
      pwm2_0 => pwm2_0,
      tmdsClkN_0 => tmdsClkN_0,
      tmdsClkP_0 => tmdsClkP_0,
      tmdsDataN_0(2 downto 0) => tmdsDataN_0(2 downto 0),
      tmdsDataP_0(2 downto 0) => tmdsDataP_0(2 downto 0)
    );
end STRUCTURE;
