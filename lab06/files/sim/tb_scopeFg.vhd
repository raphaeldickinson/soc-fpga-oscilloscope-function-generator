----------------------------------------------------------------------------------
-- tb_scopeFg.vhd  -  Lab 6 testbench for scopeFg_ip_slave_lite_v1_0_S00_AXI
--
-- Drives the AXI4-Lite bus the way the ARM would, with an AD7606 model that
-- returns sine waves:
--     ch1: 1.0 V amplitude, 0 V offset, 5000 Hz
--     ch2: 0.5 V amplitude, 1.0 V offset, 2500 Hz
-- The measurement gate is shortened to 100,000 clocks (2 ms), so the
-- frequency registers read f * 0.002: 10 for ch1, 5 for ch2.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use IEEE.MATH_REAL.ALL;

entity tb_scopeFg is
end tb_scopeFg;

architecture sim of tb_scopeFg is

    constant CLK_PERIOD : time := 20 ns;
    constant GATE : natural := 100_000;

    constant CH1_AMP : real := 1.0;   constant CH1_OFF : real := 0.0;   constant CH1_F : real := 5000.0;
    constant CH2_AMP : real := 0.5;   constant CH2_OFF : real := 1.0;   constant CH2_F : real := 2500.0;

    signal clk : std_logic := '0';
    signal aresetn : std_logic := '0';
    signal done : boolean := false;

    signal awaddr, araddr : std_logic_vector(6 downto 0) := (others => '0');
    signal awvalid, wvalid, bready, arvalid, rready : std_logic := '0';
    signal awready, wready, bvalid, arready, rvalid : std_logic;
    signal wdata, rdata : std_logic_vector(31 downto 0) := (others => '0');
    signal bresp, rresp : std_logic_vector(1 downto 0);

    signal an7606data : std_logic_vector(15 downto 0) := (others => '0');
    signal an7606busy : std_logic := '0';
    signal an7606convst, an7606cs, an7606rd, an7606reset : std_logic;
    signal an7606od : std_logic_vector(2 downto 0);
    signal tmdsDataP, tmdsDataN : std_logic_vector(2 downto 0);
    signal tmdsClkP, tmdsClkN, hdmiOen, pwm1, pwm2 : std_logic;

    signal lastCh1, lastCh2 : integer := 0;          -- values last put on the data bus
    signal convstFalls : natural := 0;
    signal spacingCheck : boolean := false;          -- every conversion 6 us apart?
    signal oddSpacings, checkedSpacings : natural := 0;

    function counts(v : real) return integer is
    begin
        return integer(round(v * 6553.6));
    end function;

begin

    clk <= not clk after CLK_PERIOD / 2 when not done;

    dut: entity work.scopeFg_ip_slave_lite_v1_0_S00_AXI
        generic map ( MEASURE_GATE_CLOCKS => GATE, CAPTURE_DEPTH_BITS => 6 )  -- 64-pair buffer keeps the sim short
        port map (
            an7606data => an7606data, an7606busy => an7606busy,
            an7606convst => an7606convst, an7606cs => an7606cs, an7606rd => an7606rd,
            an7606reset => an7606reset, an7606od => an7606od,
            tmdsDataP => tmdsDataP, tmdsDataN => tmdsDataN, tmdsClkP => tmdsClkP,
            tmdsClkN => tmdsClkN, hdmiOen => hdmiOen, pwm1 => pwm1, pwm2 => pwm2,
            S_AXI_ACLK => clk, S_AXI_ARESETN => aresetn,
            S_AXI_AWADDR => awaddr, S_AXI_AWPROT => "000", S_AXI_AWVALID => awvalid,
            S_AXI_AWREADY => awready, S_AXI_WDATA => wdata, S_AXI_WSTRB => "1111",
            S_AXI_WVALID => wvalid, S_AXI_WREADY => wready, S_AXI_BRESP => bresp,
            S_AXI_BVALID => bvalid, S_AXI_BREADY => bready, S_AXI_ARADDR => araddr,
            S_AXI_ARPROT => "000", S_AXI_ARVALID => arvalid, S_AXI_ARREADY => arready,
            S_AXI_RDATA => rdata, S_AXI_RRESP => rresp, S_AXI_RVALID => rvalid,
            S_AXI_RREADY => rready);

    ---------------------------------------------------------------------------
    -- AD7606 model.  Conversion starts on CONVST rising; BUSY high 4 us.
    -- Each RD falling edge puts the next channel on the bus.
    ---------------------------------------------------------------------------
    busyModel: process
    begin
        an7606busy <= '0';
        loop
            wait until rising_edge(an7606convst);
            wait for 40 ns;
            an7606busy <= '1';
            wait for 4 us;
            an7606busy <= '0';
        end loop;
    end process;

    dataModel: process(an7606convst, an7606rd)
        variable channel : natural := 0;
        variable v1, v2 : integer := 0;
        variable t : real;
    begin
        if rising_edge(an7606convst) then
            t := real(now / 1 ns) * 1.0e-9;
            v1 := counts(CH1_OFF + CH1_AMP * sin(MATH_2_PI * CH1_F * t));
            v2 := counts(CH2_OFF + CH2_AMP * sin(MATH_2_PI * CH2_F * t));
            channel := 0;
        end if;
        if falling_edge(an7606rd) then
            case channel is
                when 0 => an7606data <= std_logic_vector(to_signed(v1, 16)); lastCh1 <= v1;
                when 1 => an7606data <= std_logic_vector(to_signed(v2, 16)); lastCh2 <= v2;
                when others => an7606data <= x"0000";
            end case;
            channel := channel + 1;
        end if;
    end process;

    convstCount: process(an7606convst)
        variable lastFall : time := 0 ns;
    begin
        if falling_edge(an7606convst) then
            convstFalls <= convstFalls + 1;
            if spacingCheck and lastFall > 0 ns then
                checkedSpacings <= checkedSpacings + 1;
                if now - lastFall /= 6 us then
                    oddSpacings <= oddSpacings + 1;
                    report "conversion spacing " & time'image(now - lastFall) & " at " & time'image(now);
                end if;
            end if;
            lastFall := now;
        end if;
    end process;

    ---------------------------------------------------------------------------
    stimulus: process

        variable errors : natural := 0;
        variable d : std_logic_vector(31 downto 0);

        procedure axiWrite(addr : natural; data : std_logic_vector(31 downto 0)) is
        begin
            wait until rising_edge(clk);
            awaddr <= std_logic_vector(to_unsigned(addr, 7));
            wdata <= data;
            awvalid <= '1'; wvalid <= '1'; bready <= '1';
            loop
                wait until rising_edge(clk);
                exit when awready = '1' and wready = '1';
            end loop;
            awvalid <= '0'; wvalid <= '0';
            loop
                exit when bvalid = '1';
                wait until rising_edge(clk);
            end loop;
            wait until rising_edge(clk);
            bready <= '0';
        end procedure;

        procedure axiRead(addr : natural; data : out std_logic_vector(31 downto 0)) is
        begin
            wait until rising_edge(clk);
            araddr <= std_logic_vector(to_unsigned(addr, 7));
            arvalid <= '1'; rready <= '1';
            loop
                wait until rising_edge(clk);
                exit when arready = '1';
            end loop;
            arvalid <= '0';
            loop
                exit when rvalid = '1';
                wait until rising_edge(clk);
            end loop;
            data := rdata;
            wait until rising_edge(clk);
            rready <= '0';
        end procedure;

        procedure check(ok : boolean; msg : string) is
        begin
            if ok then
                report "PASS: " & msg;
            else
                report "FAIL: " & msg severity error;
                errors := errors + 1;
            end if;
        end procedure;

        -- Wait for a flag bit, then clear it the way the firmware does
        procedure waitFlag(bitNum : natural; timeout : time; ok : out boolean) is
            variable t0 : time;
            variable f : std_logic_vector(31 downto 0);
        begin
            t0 := now;
            ok := false;
            loop
                axiRead(16#20#, f);
                if f(bitNum) = '1' then ok := true; exit; end if;
                exit when now - t0 > timeout;
                wait for 2 us;
            end loop;
        end procedure;

        procedure clearFlags(mask : natural; keep : natural) is
        begin
            axiWrite(16#18#, std_logic_vector(to_unsigned(mask + keep, 32)));
            axiWrite(16#18#, std_logic_vector(to_unsigned(keep, 32)));
        end procedure;

        variable ok : boolean;
        variable pp1, pp2, f1, f2, n0, n1 : integer;
        variable edges : natural;
        variable c1, c2 : integer_vector(0 to 63);
        variable resid, worst1, worst2 : real;
        variable k1, k2 : real;
        variable t0 : time;
        variable live1, live2 : integer;
        variable prev : std_logic := '0';

    begin
        wait for 200 ns;
        aresetn <= '1';
        wait for 100 ns;

        -- 1. reset values ------------------------------------------------------
        axiRead(16#00#, d);
        check(d = x"80000003", "SCOPE_CTRL resets to 0x80000003 (run, both traces, trigger mode, fastest rate)");
        axiRead(16#08#, d);
        check(d = x"00000000", "FG1_CTRL resets to 0 (disabled)");

        -- 2. function generator ------------------------------------------------
        edges := 0;
        t0 := now;
        while now - t0 < 30 us loop
            wait until rising_edge(clk);
            if pwm1 = '1' or pwm2 = '1' then edges := edges + 1; end if;
        end loop;
        check(edges = 0, "disabled FG channels hold their PWM low (0 V DC)");

        axiWrite(16#0C#, std_logic_vector(to_unsigned(1000, 32)));     -- FG1 1000 Hz
        axiWrite(16#08#, x"00000001");                                 -- FG1 on, sine
        axiWrite(16#14#, std_logic_vector(to_unsigned(2000, 32)));     -- FG2 2000 Hz
        axiWrite(16#10#, x"00000003");                                 -- FG2 on, sinc
        axiRead(16#0C#, d);
        check(to_integer(unsigned(d)) = 1000, "FG1_FREQ reads back 1000");
        axiRead(16#10#, d);
        check(d = x"00000003", "FG2_CTRL reads back 3 (on, sinc)");
        edges := 0;
        t0 := now;
        while now - t0 < 30 us loop
            wait until rising_edge(clk);
            if pwm1 = '1' and prev = '0' then edges := edges + 1; end if;
            prev := pwm1;
        end loop;
        check(edges >= 4, "enabled FG1 PWM toggles (" & integer'image(edges) & " periods in 30 us, 5.12 us PWM period)");

        wait for 1.5 ms;                              -- AD7606 start-up done
        spacingCheck <= true;

        -- 3. measurements ------------------------------------------------------
        -- gate 1 is partial (AD7606 start-up), gate 2 sets the middle level
        -- for ch2's offset, gate 3 is a full, correct reading
        for g in 1 to 3 loop
            waitFlag(3, 3 ms, ok);
            check(ok, "MEASURE_READY flag set (gate " & integer'image(g) & ")");
            clearFlags(16#08#, 0);
        end loop;
        axiRead(16#2C#, d); pp1 := to_integer(unsigned(d));
        axiRead(16#30#, d); pp2 := to_integer(unsigned(d));
        axiRead(16#34#, d); f1 := to_integer(unsigned(d));
        axiRead(16#38#, d); f2 := to_integer(unsigned(d));
        report "CH1_PP = " & integer'image(pp1) & " counts = " & integer'image(pp1 * 5000 / 32768) & " mV (expect 13107 = 2000 mV)";
        report "CH2_PP = " & integer'image(pp2) & " counts = " & integer'image(pp2 * 5000 / 32768) & " mV (expect 6554 = 1000 mV)";
        report "CH1_FREQ = " & integer'image(f1) & " per gate (expect 10: 5000 Hz x 2 ms)";
        report "CH2_FREQ = " & integer'image(f2) & " per gate (expect 5: 2500 Hz x 2 ms)";
        check(abs(pp1 - 13107) < 60, "ch1 peak-to-peak within 60 counts of 2.000 V");
        check(abs(pp2 - 6554) < 60, "ch2 peak-to-peak within 60 counts of 1.000 V");
        check(f1 = 10, "ch1 frequency count = 10");
        check(f2 = 5, "ch2 frequency count = 5 (offset sine, middle level tracked)");
        axiRead(16#40#, d);
        report "CH1 max/min = " & integer'image(to_integer(signed(d(31 downto 16)))) & " / " & integer'image(to_integer(signed(d(15 downto 0)))) & " counts";
        check(abs(to_integer(signed(d(31 downto 16))) - 6554) < 40 and abs(to_integer(signed(d(15 downto 0))) + 6554) < 40, "CH1_MAXMIN = +/-1.0 V");
        axiRead(16#44#, d);
        report "CH2 max/min = " & integer'image(to_integer(signed(d(31 downto 16)))) & " / " & integer'image(to_integer(signed(d(15 downto 0)))) & " counts";
        check(abs(to_integer(signed(d(31 downto 16))) - 9830) < 40 and abs(to_integer(signed(d(15 downto 0))) - 3277) < 40, "CH2_MAXMIN = 1.5 V / 0.5 V");
        axiRead(16#48#, d);
        check(to_integer(unsigned(d)) = 64, "CAPTURE_LENGTH reads the buffer length (64 in this sim)");
        axiRead(16#4C#, d);
        check(d = x"00060002", "VERSION = 0x00060002");
        axiRead(16#50#, d);
        check(d = x"00000000", "unused offset 0x50 reads 0");

        -- 4. live sample with NEW_SAMPLE flag ------------------------------------
        clearFlags(16#12#, 0);                       -- NEW_SAMPLE and OVERRUN
        waitFlag(1, 100 us, ok);
        axiRead(16#28#, d);
        live1 := to_integer(signed(d(15 downto 0)));
        live2 := to_integer(signed(d(31 downto 16)));
        check(ok and live1 = lastCh1 and live2 = lastCh2,
              "LIVE_SAMPLE = newest conversion (ch1 " & integer'image(live1) & ", ch2 " & integer'image(live2) & ")");

        -- 5. last 64 samples ------------------------------------------------------
        clearFlags(16#01#, 0);
        axiWrite(16#18#, x"00000100");               -- hold
        waitFlag(0, 1 ms, ok);
        check(ok, "CAPTURE_DONE set after hold");
        axiRead(16#3C#, d);
        check(to_integer(unsigned(d(22 downto 16))) = 64, "STATUS[22:16] = 64 samples held");
        n0 := convstFalls;
        for i in 0 to 63 loop
            axiWrite(16#1C#, std_logic_vector(to_unsigned(i, 32)));
            axiRead(16#24#, d);
            c1(i) := to_integer(signed(d(15 downto 0)));
            c2(i) := to_integer(signed(d(31 downto 16)));
        end loop;
        n1 := convstFalls;
        report "conversions during the read-out: " & integer'image(n1 - n0) & " (buffer must not change)";
        -- A sampled sine obeys x[n+1] + x[n-1] = 2 cos(w T) x[n].  If the
        -- samples are in order, evenly spaced and none are missing, the
        -- residual is only rounding.
        k1 := 2.0 * cos(MATH_2_PI * CH1_F * 6.0e-6);
        k2 := 2.0 * cos(MATH_2_PI * CH2_F * 6.0e-6);
        worst1 := 0.0; worst2 := 0.0;
        for i in 1 to 62 loop
            resid := abs(real(c1(i+1)) + real(c1(i-1)) - k1 * real(c1(i)));
            if resid > worst1 then worst1 := resid; end if;
            resid := abs((real(c2(i+1)) - 6553.6) + (real(c2(i-1)) - 6553.6) - k2 * (real(c2(i)) - 6553.6));
            if resid > worst2 then worst2 := resid; end if;
        end loop;
        report "capture residuals: ch1 " & real'image(worst1) & ", ch2 " & real'image(worst2) & " counts";
        check(worst1 < 6.0 and worst2 < 6.0, "64 captured samples are oldest-first, evenly spaced, none missing");
        -- entry 63 is the newest; the next conversion after the hold is not in it
        check(c1(0) /= c1(63), "capture holds 64 different samples");
        axiWrite(16#18#, x"00000000");               -- release
        wait for 50 us;
        axiRead(16#3C#, d);
        check(to_integer(unsigned(d(22 downto 16))) < 64, "release starts the count over");

        -- 6. sample rate select ---------------------------------------------------
        spacingCheck <= false;
        axiWrite(16#00#, x"80000033");               -- rate 11
        wait until falling_edge(an7606convst);
        wait until falling_edge(an7606convst);
        t0 := now;
        wait until falling_edge(an7606convst);
        check(now - t0 = 48 us, "rate 11: conversions every 48 us (2400 clocks), measured " & time'image(now - t0));
        axiWrite(16#00#, x"80000003");
        wait until falling_edge(an7606convst);
        wait until falling_edge(an7606convst);
        t0 := now;
        wait until falling_edge(an7606convst);
        check(now - t0 = 6 us, "rate 00: conversions every 6 us (300 clocks), measured " & time'image(now - t0));
        spacingCheck <= true;

        -- 7. trigger mode stores screens ------------------------------------------
        -- (1000 samples x 6 us = 6 ms per screen)
        waitFlag(2, 8 ms, ok);
        check(ok, "SCOPE_FRAME flag set by a trigger-mode screen");
        report "first trigger-mode screen stored by " & time'image(now);

        -- 8. forced mode ----------------------------------------------------------
        axiWrite(16#00#, x"80000007");               -- forced mode
        loop                                          -- let a screen in progress finish
            axiRead(16#3C#, d);
            exit when d(6) = '0';
            wait for 20 us;
        end loop;
        clearFlags(16#06#, 0);                        -- SCOPE_FRAME, NEW_SAMPLE
        wait for 200 us;
        axiRead(16#20#, d);
        check(d(1) = '1', "forced mode keeps sampling (NEW_SAMPLE set while waiting)");
        check(d(2) = '0', "forced mode stores no screen without a request");
        axiRead(16#3C#, d);
        check(d(9) = '1' and d(6) = '0', "STATUS: forced mode bit set, not storing");
        axiWrite(16#00#, x"8000000F");               -- bit 3 0 -> 1: single capture
        wait for 20 us;
        axiRead(16#3C#, d);
        check(d(6) = '1' and d(7) = '0', "single capture: storing started, request cleared");
        wait for 100 us;
        axiWrite(16#00#, x"80000007");
        spacingCheck <= false;
        wait for 1 ns;
        check(oddSpacings = 0, integer'image(checkedSpacings) & " conversion intervals checked across trigger, memory-full, forced and single-capture paths: all exactly 6 us");

        -- 9. scope run bit --------------------------------------------------------
        axiWrite(16#00#, x"00000007");               -- bit 31 = 0: scope held in reset
        n0 := convstFalls;
        wait for 50 us;
        check(convstFalls = n0, "SCOPE_CTRL[31] = 0 stops the AD7606 conversions");
        axiRead(16#14#, d);
        check(to_integer(unsigned(d)) = 2000, "FG registers unaffected by the scope reset");
        axiWrite(16#00#, x"80000003");

        if errors = 0 then
            report "ALL TESTS PASSED";
        else
            report integer'image(errors) & " TEST(S) FAILED" severity error;
        end if;
        done <= true;
        wait;
    end process;

end sim;
