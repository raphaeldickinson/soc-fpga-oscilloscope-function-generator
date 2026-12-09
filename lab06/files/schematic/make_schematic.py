#!/usr/bin/env python3
"""Draw the Lab 6 schematic of scopeFg_ip_slave_lite_v1_0_S00_AXI as SVG."""
import sys

GREEN = "#1a7f37"   # written by the ARM (slv_reg bits)
BLUE = "#0b5cad"    # read by the ARM (through the read mux)
ORANGE = "#c2410c"  # leaves the chip (package pins)
GREY = "#8a8a8a"
BLACK = "#111111"
FONT = "Liberation Sans, Arial, Helvetica, sans-serif"

out = []


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def text(x, y, s, size=13, color=BLACK, anchor="start", weight="normal", style="normal", family=FONT):
    out.append(f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" fill="{color}" '
               f'text-anchor="{anchor}" font-weight="{weight}" font-style="{style}">{esc(s)}</text>')


def rect(x, y, w, h, stroke=BLACK, fill="none", sw=1.5, dash=None, rx=0):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{d}/>')


def line(x1, y1, x2, y2, color=BLACK, sw=1.3, arrow=None, dash=None):
    a = ""
    if arrow == "end":
        a = f' marker-end="url(#arr_{color[1:]})"'
    elif arrow == "start":
        a = f' marker-start="url(#arrs_{color[1:]})"'
    elif arrow == "both":
        a = f' marker-end="url(#arr_{color[1:]})" marker-start="url(#arrs_{color[1:]})"'
    d = f' stroke-dasharray="{dash}"' if dash else ""
    out.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{sw}"{a}{d}/>')


def poly(points, color=BLACK, sw=1.3, arrow=None, dash=None):
    a = f' marker-end="url(#arr_{color[1:]})"' if arrow == "end" else ""
    d = f' stroke-dasharray="{dash}"' if dash else ""
    pts = " ".join(f"{x},{y}" for x, y in points)
    out.append(f'<polyline points="{pts}" fill="none" stroke="{color}" stroke-width="{sw}"{a}{d}/>')


def bus_slash(x, y, n, color):
    """Bus width mark: a slash across the wire with the width written above."""
    line(x - 5, y + 6, x + 5, y - 6, color, 1.2)
    text(x + 6, y - 5, str(n), 10, color)


def component(x, y, w, h, title, inst):
    rect(x, y, w, h, BLACK, "#fbfbf8", 1.8)
    text(x + 8, y + 22, title, 17, BLACK, weight="bold")
    text(x + 8, y + 40, inst, 12, GREY, style="italic")


def pin_in_left(bx, y, pin, net, color, width=None, stub=150):
    """Input on the left side of a component box at bx: arrow from the net label into the pin."""
    line(bx - stub, y, bx, y, color, 1.3, "end")
    text(bx - stub - 4, y + 4, net, 12.5, color, "end")
    text(bx + 6, y + 4, pin, 12.5, BLACK)
    if width:
        bus_slash(bx - stub / 2, y, width, color)


def pin_out_left(bx, y, pin, net, color, width=None, stub=150):
    """Output drawn on the left side (goes back toward the register block)."""
    line(bx, y, bx - stub, y, color, 1.3, "end")
    text(bx - stub - 4, y + 4, net, 12.5, color, "end")
    text(bx + 6, y + 4, pin, 12.5, BLACK)
    if width:
        bus_slash(bx - stub / 2, y, width, color)


def pin_out_right(bx, y, pin, net, color, width=None, x2=None):
    x2 = x2 or bx + 130
    line(bx, y, x2, y, color, 1.3, "end")
    text(bx - 6, y + 4, pin, 12.5, BLACK, "end")
    text(x2 + 4, y + 4, net, 12.5, color)
    if width:
        bus_slash(bx + 40, y, width, color)


# ---------------------------------------------------------------- geometry
W, H = 2620, 1720
CHIP_X, CHIP_Y, CHIP_W, CHIP_H = 150, 50, 2060, 1645       # zynq7010
IP_X, IP_Y, IP_W, IP_H = 430, 90, 1730, 1590               # scopeFg_ip
AX_X, AX_Y, AX_W, AX_H = 600, 150, 1520, 1515              # S00_AXI
CHIP_R = CHIP_X + CHIP_W                                    # 2210
IP_R = IP_X + IP_W
AX_R = AX_X + AX_W
CB_X, CB_W = 1560, 270                                      # component boxes
CB_R = CB_X + CB_W                                          # 1830
STUB = 120
GL_X = 1130                                                 # glue logic column

out.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')
out.append("<defs>")
for c in (GREEN, BLUE, ORANGE, GREY, BLACK):
    out.append(f'<marker id="arr_{c[1:]}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto">'
               f'<path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>')
    out.append(f'<marker id="arrs_{c[1:]}" viewBox="0 0 10 10" refX="1" refY="5" markerWidth="7" markerHeight="7" orient="auto">'
               f'<path d="M10,0 L0,5 L10,10 z" fill="{c}"/></marker>')
out.append("</defs>")
out.append(f'<rect x="0" y="0" width="{W}" height="{H}" fill="white"/>')

# ---------------------------------------------------------------- outer boxes
rect(CHIP_X, CHIP_Y, CHIP_W, CHIP_H, BLACK, "none", 2.2)
text(CHIP_X + 14, CHIP_Y + 28, "zynq7010  (xc7z010clg400-1, ALINX AX7010)", 20, BLACK, weight="bold")

rect(IP_X, IP_Y, IP_W, IP_H, BLACK, "none", 2)
text(IP_X + 12, IP_Y + 25, "scopeFg_ip", 19, BLACK, weight="bold")
text(IP_X + 12, IP_Y + 44, "scopeFg_ip.vhd: only wires the ports through", 12, GREY, style="italic")

rect(AX_X, AX_Y, AX_W, AX_H, BLACK, "none", 2)
text(AX_X + 12, AX_Y + 25, "scopeFg_ip_slave_lite_v1_0_S00_AXI", 19, BLACK, weight="bold")
text(AX_X + 12, AX_Y + 44, "all clocked by S_AXI_ACLK = FCLK_CLK0 = 50 MHz", 12, GREY, style="italic")

# ---------------------------------------------------------------- PS side
rect(175, 520, 225, 190, BLACK, "#f3f6fb", 1.8)
text(287, 552, "Arm Cortex-A9", 19, BLACK, "middle", "bold")
text(287, 578, "helloworld.c", 14, BLACK, "middle")
text(287, 604, "TTC0 IRQ, 1 kHz:", 13, BLACK, "middle")
text(287, 622, "writes FGx_FREQ during sweeps", 12, BLACK, "middle")
text(287, 648, "UART1 115200 8N1", 13, BLACK, "middle")
text(287, 666, "(MIO, to the CP210x)", 12, BLACK, "middle")

rect(175, 780, 225, 120, BLACK, "#f3f6fb", 1.8)
text(287, 810, "AXI Interconnect", 18, BLACK, "middle", "bold")
text(287, 834, "M_AXI_GP0", 13, BLACK, "middle")
text(287, 856, "FCLK_CLK0 50 MHz", 13, BLACK, "middle")
text(287, 876, "proc_sys_reset: aresetn", 12, BLACK, "middle")

line(287, 712, 287, 778, BLACK, 4.5, "both")
line(402, 840, 428, 840, BLACK, 4.5, "end")

rect(12, 560, 120, 110, BLACK, "#f7f7f7", 1.5)
text(72, 590, "PC", 16, BLACK, "middle", "bold")
text(72, 612, "PuTTY on the", 12, BLACK, "middle")
text(72, 628, "CP210x COM", 12, BLACK, "middle")
text(72, 644, "port", 12, BLACK, "middle")
line(134, 615, 173, 615, BLACK, 2.5, "both")

# ---------------------------------------------------------------- AXI pins
axi = ["aclk", "aresetn", "awaddr", "awprot", "awvalid", "awready", "wdata", "wstrb", "wvalid",
       "wready", "bresp", "bvalid", "bready", "araddr", "arprot", "arvalid", "arready", "rdata",
       "rresp", "rvalid", "rready"]
y0 = 560
for i, n in enumerate(axi):
    y = y0 + i * 14.5
    text(IP_X + 6, y, "s00_axi_" + n, 10.5, GREY)
    text(AX_X + 6, y, "S_AXI_" + n.upper(), 10.5, GREY)
    line(IP_X + 118, y - 4, AX_X - 2, y - 4, "#c8c8c8", 0.8)
text(IP_X + 6, y0 - 16, "AXI4-Lite bus", 12, BLACK, weight="bold")

# ---------------------------------------------------------------- register block
RB_X, RB_Y, RB_W, RB_H = 715, 210, 335, 1430
rect(RB_X, RB_Y, RB_W, RB_H, BLACK, "#fcfcfc", 1.8)
text(RB_X + 10, RB_Y + 24, "AXI4-Lite registers", 17, BLACK, weight="bold")
text(RB_X + 10, RB_Y + 42, "(Xilinx template handshake, 32 slots, 20 used)", 11.5, GREY, style="italic")

text(RB_X + 10, RB_Y + 72, "Written by the ARM  (S_AXI_WDATA)", 13.5, GREEN, weight="bold")
regs_w = [
    ("slv_reg0", "0x00 SCOPE_CTRL", ["(0) ch1Enb   (1) ch2Enb", "(2) forcedMode", "(3) single capture (0→1)",
                                     "(5:4) sampleRateSelect", "(6) triggerOnCh2", "(7) trigger level = 0 V",
                                     "(31) scope run → resetn_int"]),
    ("slv_reg1", "0x04 TRIGGER_LEVEL", ["(15:0) signed counts, 6553.6 / V"]),
    ("slv_reg2", "0x08 FG1_CTRL", ["(0) enable   (1) 0 sine / 1 sinc"]),
    ("slv_reg3", "0x0C FG1_FREQ", ["(19:0) frequency, Hz"]),
    ("slv_reg4", "0x10 FG2_CTRL", ["(0) enable   (1) 0 sine / 1 sinc"]),
    ("slv_reg5", "0x14 FG2_FREQ", ["(19:0) frequency, Hz"]),
    ("slv_reg6", "0x18 FLAG_CTRL", ["(7:0) flag clear   (8) capture hold"]),
    ("slv_reg7", "0x1C CAPTURE_INDEX", ["(13:0) 0 oldest .. 16383 newest"]),
]
y = RB_Y + 98
for name, addr, fields in regs_w:
    text(RB_X + 12, y, name, 13.5, GREEN, weight="bold")
    text(RB_X + 92, y, addr, 13, GREEN)
    y += 18
    for f in fields:
        text(RB_X + 30, y, f, 12, GREEN)
        y += 16
    y += 9

y += 14
line(RB_X + 8, y - 16, RB_X + RB_W - 8, y - 16, "#cccccc", 1)
text(RB_X + 10, y + 4, "Read by the ARM  (read mux → S_AXI_RDATA)", 13.5, BLUE, weight="bold")
y += 28
reads = [
    ("0x00-0x1C", "slv_reg0 - slv_reg7 (read back)"),
    ("0x20 FLAGS", "flagQ(7:0)"),
    ("0x24 CAPTURE_DATA", "captureData = ch2 & ch1"),
    ("0x28 LIVE_SAMPLE", "ch2Sample & ch1Sample"),
    ("0x2C CH1_PP", "ch1PeakToPeak(16:0)"),
    ("0x30 CH2_PP", "ch2PeakToPeak(16:0)"),
    ("0x34 CH1_FREQ", "ch1FrequencyHz(23:0)"),
    ("0x38 CH2_FREQ", "ch2FrequencyHz(23:0)"),
    ("0x3C STATUS", "captureCount(14:0) at (30:16),"),
    ("", "scopeStatus(9:0) at (9:0)"),
    ("0x40 CH1_MAXMIN", "ch1Max & ch1Min"),
    ("0x44 CH2_MAXMIN", "ch2Max & ch2Min"),
    ("0x48 CAPTURE_LEN", "constant 16384"),
    ("0x4C VERSION", "constant 0x00060002"),
]
for a_, src in reads:
    text(RB_X + 12, y, a_, 12.5, BLUE, weight="bold")
    text(RB_X + 152, y, src, 12, BLUE)
    y += 19

y += 18
line(RB_X + 8, y - 14, RB_X + RB_W - 8, y - 14, "#cccccc", 1)
text(RB_X + 10, y + 4, "Flag bits (flagRegister Q)", 13.5, BLUE, weight="bold")
y += 24
for f in ["(0) CAPTURE_DONE  buffer full + held", "(1) NEW_SAMPLE  new ch1/ch2 pair",
          "(2) SCOPE_FRAME  screen stored", "(3) MEASURE_READY  new p-p / freq",
          "(4) OVERRUN  pair missed by the ARM", "ARM clears: write 1, then 0,",
          "to FLAG_CTRL(7:0)"]:
    text(RB_X + 14, y, f, 12, BLUE if f.startswith("(") else BLACK)
    y += 17

line(AX_X + 92, 560 + 6 * 14.5 - 4, RB_X - 2, 560 + 6 * 14.5 - 4, GREY, 1.3, "end")      # S_AXI_WDATA in
line(RB_X - 2, 560 + 17 * 14.5 - 4, AX_X + 92, 560 + 17 * 14.5 - 4, GREY, 1.3, "end")      # S_AXI_RDATA out

# ---------------------------------------------------------------- acquireToHDMI
ay, ah = 175, 430
component(CB_X, ay, CB_W, ah, "acquireToHDMI", "scope_inst  (Lab 4 scope + Lab 6 ports)")
rows = {}
order = ["clk", "resetn", "forcedMode", "singleForcedTrigger", "triggerOnCh2",
         "triggerVolt16bitSigned", "sampleRateSelect", "ch1Enb", "ch2Enb"]
for i, n in enumerate(order):
    rows[n] = ay + 70 + i * 27
labelled = {"clk": ("S_AXI_ACLK", GREY, None), "forcedMode": ("slv_reg0(2)", GREEN, None),
            "triggerOnCh2": ("slv_reg0(6)", GREEN, None), "sampleRateSelect": ("slv_reg0(5:4)", GREEN, 2),
            "ch1Enb": ("slv_reg0(0)", GREEN, None), "ch2Enb": ("slv_reg0(1)", GREEN, None)}
for n in order:
    if n in labelled:
        net, col, wd = labelled[n]
        pin_in_left(CB_X, rows[n], n, net, col, wd, stub=STUB)
    else:
        text(CB_X + 6, rows[n] + 4, n + ("(15:0)" if n.startswith("triggerVolt") else ""), 12.5, BLACK)

# resetn_int: AND gate
yr = rows["resetn"]
gx, gy = GL_X + 110, yr - 22
out.append(f'<path d="M{gx},{gy} h26 a22,22 0 0 1 0,44 h-26 z" fill="#fbfbf8" stroke="{BLACK}" stroke-width="1.5"/>')
line(GL_X - 75, gy + 11, gx, gy + 11, GREEN, 1.3)
text(GL_X - 75, gy + 7, "slv_reg0(31)", 12, GREEN)
line(GL_X - 75, gy + 33, gx, gy + 33, GREY, 1.3)
text(GL_X - 75, gy + 29, "S_AXI_ARESETN", 12, GREY)
line(gx + 48, yr, CB_X - 2, yr, BLACK, 1.3, "end")
text(gx + 56, yr - 5, "resetn_int", 12, BLACK)

# single capture: 0->1 edge detect
ys = rows["singleForcedTrigger"]
bx, bw, bh = GL_X + 40, 150, 40
rect(bx, ys - bh / 2, bw, bh, BLACK, "#fbfbf8", 1.3)
text(bx + bw / 2, ys - 3, "0→1 edge detect", 12.5, BLACK, "middle")
text(bx + bw / 2, ys + 13, "(1 FF + AND)", 11, GREY, "middle")
line(GL_X - 75, ys, bx, ys, GREEN, 1.3, "end")
text(GL_X - 75, ys - 5, "slv_reg0(3)", 12, GREEN)
line(bx + bw, ys, CB_X - 2, ys, BLACK, 1.3, "end")
text(bx + bw + 6, ys - 5, "singleCapturePulse", 11.5, BLACK)

# trigger level mux
yt = rows["triggerVolt16bitSigned"]
mx, my = GL_X + 110, yt - 32
out.append(f'<path d="M{mx},{my} l50,12 v40 l-50,12 z" fill="#fbfbf8" stroke="{BLACK}" stroke-width="1.5"/>')
text(mx + 6, my + 20, "1", 11, BLACK)
text(mx + 6, my + 52, "0", 11, BLACK)
line(GL_X - 75, my + 16, mx, my + 16, BLACK, 1.3)
text(GL_X - 75, my + 12, 'x"0000"', 12, BLACK)
line(GL_X - 75, my + 48, mx, my + 48, GREEN, 1.3)
text(GL_X - 75, my + 44, "slv_reg1(15:0)", 12, GREEN)
bus_slash(GL_X + 60, my + 48, 16, GREEN)
line(mx + 25, my + 86, mx + 25, my + 59, GREEN, 1.3, "end")
text(mx + 25, my + 99, "slv_reg0(7)", 12, GREEN, "middle")
line(mx + 50, yt, CB_X - 2, yt, BLACK, 1.3, "end")
text(mx + 58, yt - 5, "triggerLevel", 12, BLACK)
bus_slash(mx + 160, yt, 16, BLACK)

y = ay + 330
outs = [("ch1Sample(15:0)", "ch1Sample", 16), ("ch2Sample(15:0)", "ch2Sample", 16), ("sampleValid", "sampleValid", None),
        ("frameCaptured", "frameCaptured", None), ("status(9:0)", "scopeStatus", 10)]
for pin, net, wd in outs:
    pin_out_left(CB_X, y, pin, net, BLUE, wd, stub=STUB)
    y += 22

right = [("an7606data(15:0)", "in", 16), ("an7606busy", "in", None), ("an7606convst", "out", None),
         ("an7606cs", "out", None), ("an7606rd", "out", None), ("an7606reset", "out", None),
         ("an7606od(2:0)", "out", 3), ("tmdsDataP(2:0)", "out", 3), ("tmdsDataN(2:0)", "out", 3),
         ("tmdsClkP", "out", None), ("tmdsClkN", "out", None), ("hdmiOen", "out", None)]
y = ay + 70
ypos = {}
for pin, d, wd in right:
    text(CB_R - 6, y + 4, pin, 12.5, BLACK, "end")
    if d == "in":
        line(CHIP_R, y, CB_R + 2, y, ORANGE, 1.4, "end")
    else:
        line(CB_R, y, CHIP_R - 2, y, ORANGE, 1.4, "end")
    if wd:
        bus_slash(CB_R + 55, y, wd, ORANGE)
    ypos[pin] = y
    y += 27
text(CB_R + 90, ay + 52, "user ports → Make External → <name>_0", 11.5, ORANGE, style="italic")
text(CHIP_R - 8, ypos["an7606data(15:0)"] - 7, "J10", 11, ORANGE, "end", "bold")
text(CHIP_R - 8, ypos["tmdsDataP(2:0)"] - 7, "HDMI", 11, ORANGE, "end", "bold")

# ---------------------------------------------------------------- function generator
def fg(y, n, ctrl, freq, pinname, pkg):
    component(CB_X, y, CB_W, 128, "fgChannel", f"fg{n}_inst  (DDS + 64-entry LUTs + enhancedPwm)")
    text(CB_X + 8, y + 58, "clk = S_AXI_ACLK, resetn = S_AXI_ARESETN", 11, GREY)
    pin_in_left(CB_X, y + 80, "enable", f"{ctrl}(0)", GREEN, stub=STUB)
    pin_in_left(CB_X, y + 99, "waveSelect", f"{ctrl}(1)", GREEN, stub=STUB)
    pin_in_left(CB_X, y + 118, "frequencyHz(19:0)", f"{freq}(19:0)", GREEN, 20, stub=STUB)
    text(CB_R - 6, y + 84, "pwmSignal", 12.5, BLACK, "end")
    line(CB_R, y + 80, CHIP_R - 2, y + 80, ORANGE, 1.4, "end")
    text(CB_R + 90, y + 74, f"{pinname}  →  {pkg}", 12, ORANGE)

fg(630, 1, "slv_reg2", "slv_reg3", "pwm1", "pwm1_0, J11-3, F17")
fg(775, 2, "slv_reg4", "slv_reg5", "pwm2", "pwm2_0, J11-4, F16")
text(CB_R + 20, 732, "DDS: phase += frequencyHz each clock;", 11, GREY)
text(CB_R + 20, 746, "at 781,250 the table index steps", 11, GREY)
text(CB_R + 20, 760, "(64 x 781,250 = 50 MHz \u2192 1 Hz steps)", 11, GREY)
text(CB_R + 20, 774, "disabled: duty 0 \u2192 0 V DC", 11, GREY)

# ---------------------------------------------------------------- gate timer
tx, ty, tw = GL_X - 20, 955, 190
rect(tx, ty, tw, 76, BLACK, "#fbfbf8", 1.3)
text(tx + tw / 2, ty + 20, "gate timer", 13.5, BLACK, "middle", "bold")
text(tx + tw / 2, ty + 38, "counts 50,000,000 clocks", 11.5, BLACK, "middle")
text(tx + tw / 2, ty + 54, "= 1 s, then a 1-clock pulse", 11.5, BLACK, "middle")
text(tx + tw / 2, ty + 70, "reset by resetn_int", 11, GREY, "middle")
line(tx + tw, ty + 38, tx + tw + 50, ty + 38, BLACK, 1.3, "end")
text(tx + tw + 4, ty + 32, "gatePulse", 11.5, BLACK)

# ---------------------------------------------------------------- measurements
def meas(y, n, sample):
    component(CB_X, y, CB_W, 150, "signalMeasure", f"ch{n}Measure  (max-min, rising crossings)")
    text(CB_X + 8, y + 58, "clk = S_AXI_ACLK, resetn = resetn_int", 11, GREY)
    pin_in_left(CB_X, y + 78, "sampleValid", "sampleValid", BLUE, stub=STUB)
    pin_in_left(CB_X, y + 96, "sample(15:0)", sample, BLUE, 16, stub=STUB)
    pin_in_left(CB_X, y + 114, "gate", "gatePulse", BLACK, stub=STUB)
    pin_out_right(CB_R, y + 72, "peakToPeak(16:0)", f"ch{n}PeakToPeak", BLUE, 17, CB_R + 110)
    pin_out_right(CB_R, y + 92, "frequencyHz(23:0)", f"ch{n}FrequencyHz", BLUE, 24, CB_R + 110)
    pin_out_right(CB_R, y + 112, "maxValue(15:0)", f"ch{n}Max", BLUE, 16, CB_R + 110)
    pin_out_right(CB_R, y + 132, "minValue(15:0)", f"ch{n}Min", BLUE, 16, CB_R + 110)
    text(CB_R + 114, y + 148, "\u2192 read mux", 11, BLUE, style="italic")

meas(925, 1, "ch1Sample")
meas(1090, 2, "ch2Sample")

# ---------------------------------------------------------------- capture
cy = 1255
component(CB_X, cy, CB_W, 148, "sampleCapture", "capture_inst  (16384 x 32 block RAM, circular)")
text(CB_X + 8, cy + 56, "clk = S_AXI_ACLK, resetn = resetn_int", 11, GREY)
pin_in_left(CB_X, cy + 72, "sampleValid", "sampleValid", BLUE, stub=STUB)
pin_in_left(CB_X, cy + 90, "ch1Sample(15:0)", "ch1Sample", BLUE, 16, stub=STUB)
pin_in_left(CB_X, cy + 108, "ch2Sample(15:0)", "ch2Sample", BLUE, 16, stub=STUB)
pin_in_left(CB_X, cy + 126, "hold", "slv_reg6(8)", GREEN, stub=STUB)
pin_in_left(CB_X, cy + 144 - 2, "readIndex(13:0)", "slv_reg7(13:0)", GREEN, 14, stub=STUB)
pin_out_right(CB_R, cy + 72, "readData(31:0)", "captureData", BLUE, 32, CB_R + 110)
pin_out_right(CB_R, cy + 94, "count(14:0)", "captureCount", BLUE, 15, CB_R + 110)
pin_out_right(CB_R, cy + 116, "done", "captureDone", BLACK, None, CB_R + 110)

# ---------------------------------------------------------------- flag register
fy = 1420
component(CB_X, fy, CB_W, 190, "flagRegister", "flags_inst  (course code, N = 8)")
text(CB_X + 8, fy + 56, "clk = S_AXI_ACLK, resetn = S_AXI_ARESETN", 11, GREY)
sets = [("set(0)", "captureDone"), ("set(1)", "sampleValid"), ("set(2)", "frameCaptured"),
        ("set(3)", "gatePulse"), ("set(4)", "sampleValid and flagQ(1)"), ("set(7:5)", '"000"')]
y = fy + 74
for pin, net in sets:
    pin_in_left(CB_X, y, pin, net, BLACK, stub=STUB)
    y += 18
pin_in_left(CB_X, y, "clear(7:0)", "slv_reg6(7:0)", GREEN, 8, stub=STUB)
pin_out_right(CB_R, fy + 100, "Q(7:0)", "flagQ", BLUE, 8, CB_R + 110)
text(CB_R + 114, fy + 120, "→ read mux 0x20", 11, BLUE, style="italic")

# ---------------------------------------------------------------- off-chip
OX = CHIP_R + 25
rect(OX, 180, 360, 340, BLACK, "#fff8f2", 1.8)
text(OX + 12, 208, "AN706 module (AD7606)", 17, BLACK, weight="bold")
text(OX + 12, 228, "on header J10", 13, BLACK)
lines_an = ["DB[15:0]: U15 U14 P16 P15 U17 T16", "   V18 V17 T15 T14 V13 U13 W13", "   V12 U12 T12",
            "BUSY W15", "CONVST R14   CS V15", "RD Y17   RESET Y16", "OS[2:0] W18 W19 P14 (tied 000)",
            "", "inputs: V1 = ch1, V2 = ch2 (±5 V)"]
y = 256
for l in lines_an:
    text(OX + 12, y, l, 12.5, ORANGE if l and not l.startswith("inputs") else BLACK)
    y += 20

rect(OX, 540, 360, 120, BLACK, "#fff8f2", 1.8)
text(OX + 12, 568, "HDMI connector → monitor", 17, BLACK, weight="bold")
text(OX + 12, 592, "TMDS_33: data V20 T20 N20,", 12.5, ORANGE)
text(OX + 12, 610, "clock N18 (N pins placed by Vivado)", 12.5, ORANGE)
text(OX + 12, 630, "hdmiOen V16", 12.5, ORANGE)
text(OX + 12, 650, "1280 x 720, scope face + 2 traces", 12, BLACK)

rect(OX, 690, 360, 170, BLACK, "#fff8f2", 1.8)
text(OX + 12, 718, "RC low-pass filters (Lab 5)", 17, BLACK, weight="bold")
text(OX + 12, 742, "J11-3 (F17) pwm1 → filter 1", 12.5, ORANGE)
text(OX + 12, 762, "J11-4 (F16) pwm2 → filter 2", 12.5, ORANGE)
text(OX + 12, 786, "jumper the filter outputs to AN706", 12, BLACK)
text(OX + 12, 804, "V1 / V2 to watch the generator on", 12, BLACK)
text(OX + 12, 822, "the scope and measure it", 12, BLACK)
poly([(OX + 360, 775), (OX + 380, 775), (OX + 380, 490), (OX + 362, 490)], BLACK, 1.3, "end", "6,4")
text(OX + 352, 484, "V1, V2", 11, BLACK, "end")

# ---------------------------------------------------------------- legend
LX, LY = 175, 960
rect(LX, LY, 225, 250, BLACK, "white", 1.2)
text(LX + 12, LY + 26, "Legend", 16, BLACK, weight="bold")
line(LX + 12, LY + 52, LX + 60, LY + 52, GREEN, 2.5, "end")
text(LX + 68, LY + 49, "from the ARM:", 12.5, GREEN, weight="bold")
text(LX + 68, LY + 64, "slv_reg bits it writes", 12, GREEN)
line(LX + 12, LY + 96, LX + 60, LY + 96, BLUE, 2.5, "end")
text(LX + 68, LY + 93, "to the ARM: read back", 12.5, BLUE, weight="bold")
text(LX + 68, LY + 108, "through the read mux", 12, BLUE)
line(LX + 12, LY + 140, LX + 60, LY + 140, ORANGE, 2.5, "end")
text(LX + 68, LY + 137, "off the chip:", 12.5, ORANGE, weight="bold")
text(LX + 68, LY + 152, "package pins (XDC)", 12, ORANGE)
line(LX + 12, LY + 184, LX + 60, LY + 184, BLACK, 2.5, "end")
text(LX + 68, LY + 181, "internal only", 12.5, BLACK, weight="bold")
bus_slash(LX + 36, LY + 222, 16, BLACK)
line(LX + 12, LY + 222, LX + 60, LY + 222, BLACK, 1.3)
text(LX + 68, LY + 226, "bus width", 12.5, BLACK)

text(175, 1250, "EENG 484 Lab 6, hardware rev. 2", 13, GREY)
text(175, 1268, "Raphael Dickinson", 13, GREY)

out.append("</svg>")
open(sys.argv[1] if len(sys.argv) > 1 else "scopeFg_schematic.svg", "w").write("\n".join(out))
