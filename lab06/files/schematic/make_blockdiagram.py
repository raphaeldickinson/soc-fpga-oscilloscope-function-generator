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



W, H = 1900, 1040
out.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')
out.append("<defs>")
for c in (GREEN, BLUE, ORANGE, GREY, BLACK):
    out.append(f'<marker id="arr_{c[1:]}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>')
    out.append(f'<marker id="arrs_{c[1:]}" viewBox="0 0 10 10" refX="1" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M10,0 L0,5 L10,10 z" fill="{c}"/></marker>')
out.append("</defs>")
out.append(f'<rect x="0" y="0" width="{W}" height="{H}" fill="white"/>')
IPC = "#eef0fb"
text(30, 40, "Block design ZynqQWithPwm (lab06.xpr)", 22, BLACK, weight="bold")
text(30, 64, "Top level: ZynqQWithPwm_wrapper.vhd.  All PL logic runs on FCLK_CLK0 = 50 MHz; the clocking wizard inside scopeFg_ip makes the 74.25 / 371.25 MHz video clocks.", 13, GREY)

# processing system
PX, PY, PW, PH = 40, 300, 360, 380
rect(PX, PY, PW, PH, BLACK, IPC, 1.8, rx=8)
text(PX + PW/2, PY + 30, "processing_system7_0", 18, BLACK, "middle", "bold")
text(PX + PW/2, PY + 50, "ZYNQ7 Processing System", 12, GREY, "middle", style="italic")
for i, l in enumerate(["Arm Cortex-A9 (666 MHz) running helloworld.c",
                       "UART1 on MIO 48-49 -> CP210x USB-UART",
                       "TTC0: 1 kHz interrupt (sweep, ms ticks)",
                       "DDR3 MT41J128M16 HA-125",
                       "Bank 1 at 1.8 V"]):
    text(PX + 16, PY + 82 + 20 * i, l, 12.5, BLACK)
pins = [("DDR", PY + 210), ("FIXED_IO", PY + 235), ("M_AXI_GP0", PY + 270), ("M_AXI_GP0_ACLK", PY + 300), ("FCLK_CLK0", PY + 330), ("FCLK_RESET0_N", PY + 355)]
for n, y in pins:
    text(PX + PW - 10, y + 4, n, 12.5, BLACK, "end")

# reset block
RX, RY, RW, RH = 520, 700, 300, 170
rect(RX, RY, RW, RH, BLACK, IPC, 1.8, rx=8)
text(RX + RW/2, RY + 28, "rst_ps7_0_50M", 17, BLACK, "middle", "bold")
text(RX + RW/2, RY + 46, "Processor System Reset", 12, GREY, "middle", style="italic")
for n, y in [("slowest_sync_clk", RY + 80), ("ext_reset_in", RY + 105)]:
    text(RX + 10, y + 4, n, 12.5, BLACK)
text(RX + RW - 10, RY + 130 + 4, "peripheral_aresetn", 12.5, BLACK, "end")

# smartconnect
SX, SY, SW, SH = 520, 360, 300, 150
rect(SX, SY, SW, SH, BLACK, IPC, 1.8, rx=8)
text(SX + SW/2, SY + 28, "axi_smc", 17, BLACK, "middle", "bold")
text(SX + SW/2, SY + 46, "AXI SmartConnect", 12, GREY, "middle", style="italic")
for n, y in [("S00_AXI", SY + 80), ("aclk", SY + 105), ("aresetn", SY + 128)]:
    text(SX + 10, y + 4, n, 12.5, BLACK)
text(SX + SW - 10, SY + 80 + 4, "M00_AXI", 12.5, BLACK, "end")

# scopeFg_ip
IX, IY, IW, IH = 960, 200, 330, 560
rect(IX, IY, IW, IH, BLACK, "#f3f9f1", 2.2, rx=8)
text(IX + IW/2, IY + 30, "scopeFg_ip_0", 19, BLACK, "middle", "bold")
text(IX + IW/2, IY + 50, "scopeFg_ip v1.0 rev 2 (custom AXI4-Lite IP)", 12, GREY, "middle", style="italic")
text(IX + IW/2, IY + 70, "base address 0x4000_0000, 4 KB", 12, GREY, "middle", style="italic")
for n, y in [("s00_axi", IY + 240), ("s00_axi_aclk", IY + 300), ("s00_axi_aresetn", IY + 330)]:
    text(IX + 10, y + 4, n, 12.5, BLACK)
user = [("an7606data[15:0]", "in", "an7606data_0[15:0]"), ("an7606busy", "in", "an7606busy_0"),
        ("an7606convst", "out", "an7606convst_0"), ("an7606cs", "out", "an7606cs_0"),
        ("an7606rd", "out", "an7606rd_0"), ("an7606reset", "out", "an7606reset_0"),
        ("an7606od[2:0]", "out", "an7606od_0[2:0]"), ("tmdsDataP[2:0]", "out", "tmdsDataP_0[2:0]"),
        ("tmdsDataN[2:0]", "out", "tmdsDataN_0[2:0]"), ("tmdsClkP", "out", "tmdsClkP_0"),
        ("tmdsClkN", "out", "tmdsClkN_0"), ("hdmiOen", "out", "hdmiOen_0"),
        ("pwm1", "out", "pwm1_0"), ("pwm2", "out", "pwm2_0")]
y = IY + 100
for pin, d, port in user:
    text(IX + IW - 10, y + 4, pin, 12.5, BLACK, "end")
    if d == "in":
        line(1500, y, IX + IW + 2, y, ORANGE, 1.5, "end")
    else:
        line(IX + IW, y, 1498, y, ORANGE, 1.5, "end")
    out.append(f'<path d="M1500,{y-8} h14 l8,8 l-8,8 h-14 z" fill="#fff3ea" stroke="{ORANGE}" stroke-width="1.3"/>')
    text(1530, y + 4, port, 12.5, ORANGE)
    y += 32
text(1530, IY + 100 - 30, "external ports (scopeFg.xdc)", 12.5, ORANGE, weight="bold")
text(1700, IY + 100 + 3 * 32 + 4, "J10: AN706 (AD7606)", 12, GREY)
text(1700, IY + 100 + 9 * 32 + 4, "HDMI connector", 12, GREY)
text(1700, IY + 100 + 12.5 * 32 + 4, "J11-3 F17 / J11-4 F16", 12, GREY)

# DDR / FIXED_IO ports
for n, y in [("DDR", PY + 210), ("FIXED_IO", PY + 235)]:
    poly([(PX + PW, y), (PX + PW + 60, y), (PX + PW + 60, 160 if n == "DDR" else 185), (1498, 160 if n == "DDR" else 185)], "#555555", 3.2, "end")
    yy = 160 if n == "DDR" else 185
    out.append(f'<path d="M1500,{yy-8} h14 l8,8 l-8,8 h-14 z" fill="#eeeeee" stroke="#555555" stroke-width="1.3"/>')
    text(1530, yy + 4, n, 12.5, "#555555")

# AXI path
poly([(PX + PW, PY + 270), (470, PY + 270), (470, SY + 80), (SX - 2, SY + 80)], BLACK, 3.5, "end")
poly([(SX + SW, SY + 80), (900, SY + 80), (900, IY + 240), (IX - 2, IY + 240)], BLACK, 3.5, "end")
text(SX + SW + 8, SY + 72, "AXI4-Lite", 12, GREY)
text(PX + PW + 8, PY + 262, "AXI3 GP0", 12, GREY)

# clock net (blue-grey)
CLK = "#7a5195"
poly([(PX + PW, PY + 330), (450, PY + 330), (450, SY + 105), (SX - 2, SY + 105)], CLK, 1.6, "end")
line(450, PY + 330, 450, RY + 80, CLK, 1.6)
line(450, RY + 80, RX - 2, RY + 80, CLK, 1.6, "end")
poly([(450, PY + 300), (PX + PW + 2, PY + 300)], CLK, 1.6, "end")
line(450, PY + 300, 450, PY + 330, CLK, 1.6)
poly([(450, SY + 105), (450, 300), (930, 300), (930, IY + 300), (IX - 2, IY + 300)], CLK, 1.6, "end")
text(600, 292, "FCLK_CLK0  50 MHz", 12.5, CLK, weight="bold")
# reset
RST = "#b5446e"
poly([(PX + PW, PY + 355), (430, PY + 355), (430, RY + 105), (RX - 2, RY + 105)], RST, 1.6, "end")
poly([(RX + RW, RY + 130), (880, RY + 130), (880, SY + 160), (500, SY + 160), (500, SY + 128), (SX - 2, SY + 128)], RST, 1.6, "end")
poly([(880, RY + 130), (945, RY + 130), (945, IY + 330), (IX - 2, IY + 330)], RST, 1.6, "end")
text(RX + RW + 10, RY + 148, "peripheral_aresetn", 12, RST)

# legend
LX, LY = 40, 900
line(LX, LY, LX + 50, LY, BLACK, 3.5, "end"); text(LX + 60, LY + 4, "AXI bus", 12.5, BLACK)
line(LX + 160, LY, LX + 210, LY, CLK, 1.6, "end"); text(LX + 220, LY + 4, "clock", 12.5, CLK)
line(LX + 300, LY, LX + 350, LY, RST, 1.6, "end"); text(LX + 360, LY + 4, "reset", 12.5, RST)
line(LX + 440, LY, LX + 490, LY, ORANGE, 1.5, "end"); text(LX + 500, LY + 4, "package pins", 12.5, ORANGE)
text(LX, LY + 40, "EENG 484 Lab 6 - Raphael Dickinson", 12, GREY)
out.append("</svg>")
open("pl_block_diagram.svg", "w").write("\n".join(out))
