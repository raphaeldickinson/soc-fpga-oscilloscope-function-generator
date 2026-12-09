/******************************************************************************
* @file    helloworld.c
* @author  Raphael Dickinson (built on the Lab 5 file by Christopher Coulston
*          and Morgan Kasch)
* @date    Fall 2026
*
* @brief   EENG 484 Lab 6 - serial interface to the scopeFg_ip oscilloscope
*          and two-channel function generator (hardware revision 2).
*
* PuTTY: the CP210x COM port, 115200 8N1, flow control None.
*
* Main menu                       Each submenu: ? lists its keys, q or Esc
*   1  Function generator         goes back to the main menu.
*   2  Oscilloscope
*   3  Live measurements          frequency, period, Vpp, Vmax, Vmin, Vmid of
*                                 both channels, redrawn every second
*   4  FFT                        16,384-point capture, Hann window, peak
*                                 list and ASCII spectrum
*   5  Debug                      registers, flags, last 64 samples
*   s  show all settings   c  clear screen   ?  this menu
*
* The function generator sweep runs in the TTC0 interrupt (1 kHz): every
* millisecond the frequency register gets start + (end - start) * t / T.
* The same interrupt counts milliseconds for the time-outs (msTicks).
*
* No libm: the FFT uses its own sin / cos / sqrt / log routines, because
* the Vitis standalone build links only libc.
******************************************************************************/
#include <stdio.h>
#include <string.h>
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "xuartps_hw.h"
#include "platform.h"

#include "xil_exception.h"
#include "xttcps.h"
#include "xscugic.h"

/*---------------------------------------------------------------------------
 * Base addresses
 *---------------------------------------------------------------------------*/
#if defined(XPAR_SCOPEFG_IP_0_BASEADDR)
#define SCOPEFG_BASEADDR        XPAR_SCOPEFG_IP_0_BASEADDR
#elif defined(XPAR_SCOPEFG_IP_0_S00_AXI_BASEADDR)
#define SCOPEFG_BASEADDR        XPAR_SCOPEFG_IP_0_S00_AXI_BASEADDR
#else
#error "Find the scopeFg_ip base address in xparameters.h and put it here"
#endif

#if defined(XPAR_UART1_BASEADDR)
#define USART_BASEADDR          XPAR_UART1_BASEADDR
#elif defined(XPAR_XUARTPS_0_BASEADDR)
#define USART_BASEADDR          XPAR_XUARTPS_0_BASEADDR
#else
#define USART_BASEADDR          XPAR_PS7_UART_1_BASEADDR
#endif

/*---------------------------------------------------------------------------
 * scopeFg_ip register map (see scopeFg_ip_slave_lite_v1_0_S00_AXI.vhd)
 *---------------------------------------------------------------------------*/
#define SCOPE_CTRL_OFFSET       0x00    /* R/W */
#define TRIGGER_LEVEL_OFFSET    0x04    /* R/W  signed AD7606 counts */
#define FG1_CTRL_OFFSET         0x08    /* R/W  [0] enable [1] sinc */
#define FG1_FREQ_OFFSET         0x0C    /* R/W  Hz */
#define FG2_CTRL_OFFSET         0x10
#define FG2_FREQ_OFFSET         0x14
#define FLAG_CTRL_OFFSET        0x18    /* R/W  [7:0] flag clear, [8] capture hold */
#define CAPTURE_INDEX_OFFSET    0x1C    /* R/W  0 oldest .. length-1 newest */
#define FLAGS_OFFSET            0x20    /* R */
#define CAPTURE_DATA_OFFSET     0x24    /* R    ch2 << 16 | ch1 */
#define LIVE_SAMPLE_OFFSET      0x28    /* R    ch2 << 16 | ch1 */
#define CH1_PP_OFFSET           0x2C    /* R    counts */
#define CH2_PP_OFFSET           0x30
#define CH1_FREQ_OFFSET         0x34    /* R    Hz */
#define CH2_FREQ_OFFSET         0x38
#define STATUS_OFFSET           0x3C    /* R    [9:0] scope status, [30:16] pairs held */
#define CH1_MAXMIN_OFFSET       0x40    /* R    [31:16] max, [15:0] min, counts */
#define CH2_MAXMIN_OFFSET       0x44
#define CAPTURE_LENGTH_OFFSET   0x48    /* R    16384 */
#define VERSION_OFFSET          0x4C    /* R    0x00060002 */
#define NUM_REGS                20

#define HW_VERSION              0x00060002u

/* SCOPE_CTRL bits */
#define SC_CH1_ENB              (1u << 0)
#define SC_CH2_ENB              (1u << 1)
#define SC_FORCED_MODE          (1u << 2)
#define SC_SINGLE_CAPTURE       (1u << 3)
#define SC_RATE_SHIFT           4
#define SC_RATE_MASK            (3u << SC_RATE_SHIFT)
#define SC_TRIGGER_CH2          (1u << 6)
#define SC_TRIGGER_ZERO         (1u << 7)
#define SC_RUN                  (1u << 31)

/* FG_CTRL bits */
#define FG_ENABLE               (1u << 0)
#define FG_SINC                 (1u << 1)

/* FLAGS bits */
#define FLAG_CAPTURE_DONE       (1u << 0)
#define FLAG_NEW_SAMPLE         (1u << 1)
#define FLAG_SCOPE_FRAME        (1u << 2)
#define FLAG_MEASURE_READY      (1u << 3)
#define FLAG_OVERRUN            (1u << 4)
#define CAPTURE_HOLD            (1u << 8)

#define FG_MAX_HZ               781249u     /* largest value the hardware accepts */
#define FG_CLEAN_MAX_HZ         3051u       /* 195.3 kHz PWM / 64 table entries */

#define KEY_ESC                 27

#define REG_WRITE(offset, value)    Xil_Out32(SCOPEFG_BASEADDR + (offset), (u32)(value))
#define REG_READ(offset)            Xil_In32(SCOPEFG_BASEADDR + (offset))

/*---------------------------------------------------------------------------
 * TTC0: 1 kHz tick for the frequency sweep and the millisecond counter
 *---------------------------------------------------------------------------*/
#define TTC0_0_DEVICE_ID        0U
#define TTC0_0_INTR_ID          XPS_TTC0_0_INT_ID       /* in xparameters_ps.h */
#define INTC_DEVICE_ID          0U
#define SWEEP_TICK_HZ           1000

typedef struct {
    u32 OutputHz;           /* Output frequency */
    XInterval Interval;     /* Interval value */
    u8 Prescaler;           /* Prescaler value */
    u16 Options;            /* Option settings */
} TmrCntrSetup;

#define NUM_TTC0_INDEX  1

int SetupIntervalTimerWithInterrupt(void);
static int SetupInterruptSystem(u16 IntcDeviceID, XScuGic *IntcInstancePtr);
static void Ttc0IsrHander(void *CallBackRef, u32 StatusEvent);

XScuGic InterruptController;
XTtcPs  TtcPsInst[NUM_TTC0_INDEX];
TmrCntrSetup SettingsTable[NUM_TTC0_INDEX] = {
        {SWEEP_TICK_HZ, 0, 0, 0}
};

static volatile u32 msTicks = 0;           /* advanced by the TTC0 ISR */

/*---------------------------------------------------------------------------
 * Function generator settings
 *---------------------------------------------------------------------------*/
typedef enum { FG_OFF = 0, FG_FIXED = 1, FG_SWEEP = 2 } fgMode_t;

typedef struct {
    volatile fgMode_t mode;
    volatile u8  sinc;              /* 0 sine, 1 sinc */
    volatile u32 fixedHz;
    volatile u32 sweepStartHz;
    volatile u32 sweepEndHz;
    volatile u32 sweepDurationMs;
    volatile u32 sweepElapsedMs;    /* advanced by the ISR */
    volatile u32 currentHz;         /* what is in the frequency register */
    u32 ctrlOffset;
    u32 freqOffset;
} fgChannel_t;

static fgChannel_t fg[2] = {
    { FG_OFF, 0, 1000, 100, 2000, 5000, 0, 0, FG1_CTRL_OFFSET, FG1_FREQ_OFFSET },
    { FG_OFF, 0, 1000, 100, 2000, 5000, 0, 0, FG2_CTRL_OFFSET, FG2_FREQ_OFFSET }
};
static u8 fgSelected = 0;          /* 0 = channel 1, 1 = channel 2 */

/* Shadow of SCOPE_CTRL: run, both traces on, trigger mode, fastest rate */
static u32 scopeCtrl = SC_RUN | SC_CH1_ENB | SC_CH2_ENB;
static s32 triggerMv = 0;
static u32 captureLength = 64;     /* read from the hardware at start-up */

static const char *modeName[3] = { "off", "fixed", "sweep" };
static const u32 samplePeriodClocks[4] = { 300, 600, 1200, 2400 };   /* at 50 MHz */
static const u32 samplePeriodUs[4] = { 6, 12, 24, 48 };
static const u32 sampleRateHz[4] = { 166667, 83333, 41667, 20833 };

/*---------------------------------------------------------------------------
 * FFT settings and buffers (16384-point maximum)
 *---------------------------------------------------------------------------*/
#define FFT_MAX_LOG2    14
#define FFT_MAX         (1u << FFT_MAX_LOG2)

static float fftRe[FFT_MAX], fftIm[FFT_MAX];
static float twRe[FFT_MAX / 2], twIm[FFT_MAX / 2];
static float fftPower[FFT_MAX / 2 + 1];
static int   twiddlesReady = 0;

static u8  fftChannel = 1;          /* 1 or 2 */
static u32 fftPoints = FFT_MAX;
static u8  fftHann = 1;             /* 1 Hann, 0 rectangular */
static u32 fftSpanHz = 0;           /* 0 = automatic */
static int fftValid = 0;            /* a result is in fftPower */
static u32 fftLastN = 0, fftLastRate = 0;
static u8  fftLastChannel = 1;
static double fftLastMeanMv = 0.0;


/*===========================================================================
 * Small helpers
 *===========================================================================*/

/* AD7606 +/-5 V range: 32768 counts = 5000 mV */
static s32 countsToMv(s32 counts)
{
    return (counts * 5000) / 32768;
}

static s32 mvToCounts(s32 mv)
{
    return (mv * 32768) / 5000;
}

static u32 currentRate(void)
{
    return (scopeCtrl & SC_RATE_MASK) >> SC_RATE_SHIFT;
}

static double sampleRateExact(void)
{
    return 50.0e6 / (double)samplePeriodClocks[currentRate()];
}

/* Clear flag bits the way the flag register expects: write 1, then 0.
 * The capture hold bit shares the register, so it is kept as it is. */
static void clearFlags(u32 mask)
{
    u32 hold = REG_READ(FLAG_CTRL_OFFSET) & CAPTURE_HOLD;
    REG_WRITE(FLAG_CTRL_OFFSET, hold | mask);
    REG_WRITE(FLAG_CTRL_OFFSET, hold);
}

/* Wait for a flag bit for at most timeoutMs.  Returns 1 if it was set. */
static int waitFlagMs(u32 mask, u32 timeoutMs)
{
    u32 start = msTicks;
    while ((msTicks - start) < timeoutMs) {
        if (REG_READ(FLAGS_OFFSET) & mask) return 1;
    }
    return (REG_READ(FLAGS_OFFSET) & mask) ? 1 : 0;
}

static u8 getKey(void)
{
    return XUartPs_RecvByte(USART_BASEADDR);
}

static int keyWaiting(void)
{
    return XUartPs_IsReceiveData(USART_BASEADDR);
}

static void clearScreen(void)
{
    printf("\x1b[2J\x1b[H");
}

/* Print v with 0 - 4 decimals, no float printf needed */
static void printFixed(double v, int decimals, int width)
{
    char buf[40];
    long scale = 1, whole, frac;
    int i, len, neg = (v < 0.0);

    if (decimals < 0) decimals = 0;
    if (decimals > 4) decimals = 4;
    for (i = 0; i < decimals; i++) scale *= 10;
    if (neg) v = -v;
    whole = (long)(v * scale + 0.5);
    frac = whole % scale;
    whole = whole / scale;
    len = snprintf(buf, 24, "%s%ld", neg ? "-" : "", whole);
    if (len < 0 || len > 22) len = 22;
    if (decimals > 0) {
        buf[len++] = '.';
        for (i = decimals - 1; i >= 0; i--) {          /* fraction digits, zero padded */
            buf[len + i] = (char)('0' + frac % 10);
            frac /= 10;
        }
        len += decimals;
    }
    buf[len] = 0;
    printf("%*s", width, buf);
}

/* Read a decimal number from the terminal.  Accepts a leading '-' when
 * allowNegative, echoes digits, handles backspace.  Enter finishes;
 * ESC cancels (returns 0).  Returns 1 with *value set otherwise. */
static int readNumber(s32 *value, int allowNegative)
{
    u8 c;
    s32 v = 0;
    int digits = 0, negative = 0;

    while (1) {
        c = getKey();
        if (c == '\r' || c == '\n') {
            break;
        } else if (c == KEY_ESC) {
            printf(" (cancelled)\r\n");
            return 0;
        } else if ((c == 8 || c == 127) && (digits > 0 || negative)) {
            if (digits > 0) { v /= 10; digits--; }
            else negative = 0;
            printf("\b \b");
        } else if (c == '-' && allowNegative && digits == 0 && !negative) {
            negative = 1;
            putchar(c);
        } else if (c >= '0' && c <= '9' && digits < 9) {
            v = v * 10 + (c - '0');
            digits++;
            putchar(c);
        }
    }
    printf("\r\n");
    if (digits == 0) {
        printf("no number entered\r\n");
        return 0;
    }
    *value = negative ? -v : v;
    return 1;
}

static void writeScopeCtrl(void)
{
    REG_WRITE(SCOPE_CTRL_OFFSET, scopeCtrl);
}


/*===========================================================================
 * Function generator
 *===========================================================================*/

/* Put one channel's settings into the hardware.  Called with interrupts
 * off so the sweep ISR does not write the frequency register in between. */
static void applyFg(u8 ch)
{
    fgChannel_t *p = &fg[ch];
    u32 ctrl = (p->sinc ? FG_SINC : 0);

    switch (p->mode) {
    case FG_FIXED:
        p->currentHz = p->fixedHz;
        REG_WRITE(p->freqOffset, p->currentHz);
        ctrl |= FG_ENABLE;
        break;
    case FG_SWEEP:
        p->sweepElapsedMs = 0;
        p->currentHz = p->sweepStartHz;
        REG_WRITE(p->freqOffset, p->currentHz);
        ctrl |= FG_ENABLE;
        break;
    default:                                            /* off: 0 V DC */
        break;
    }
    REG_WRITE(p->ctrlOffset, ctrl);
}

static void updateFg(u8 ch)
{
    Xil_ExceptionDisable();
    applyFg(ch);
    Xil_ExceptionEnable();
}

static int readFrequency(const char *prompt, u32 *hz)
{
    s32 v;
    printf("%s (1 - %u Hz): ", prompt, FG_MAX_HZ);
    if (!readNumber(&v, 0)) return 0;
    if (v < 1 || (u32)v > FG_MAX_HZ) {
        printf("out of range\r\n");
        return 0;
    }
    *hz = (u32)v;
    if (*hz > FG_CLEAN_MAX_HZ) {
        printf("note: above %u Hz the table advances more than one entry per\r\n"
               "      PWM period (5.12 us), so the output has fewer than 64 steps\r\n", FG_CLEAN_MAX_HZ);
    }
    return 1;
}

static void printFgLine(u8 ch)
{
    fgChannel_t *p = &fg[ch];
    printf("FG%u%s %-5s %s  fixed %lu Hz  sweep %lu -> %lu Hz in %lu ms",
           ch + 1, (ch == fgSelected) ? "*" : " ", modeName[p->mode],
           p->sinc ? "sinc" : "sine", (unsigned long)p->fixedHz,
           (unsigned long)p->sweepStartHz, (unsigned long)p->sweepEndHz,
           (unsigned long)p->sweepDurationMs);
    if (p->mode != FG_OFF) printf("  (now %lu Hz)", (unsigned long)p->currentHz);
    printf("\r\n");
}

static void printScopeLines(void)
{
    u32 rate = currentRate();
    printf("Scope: %s mode, trigger ch%u at %ld mV%s\r\n",
           (scopeCtrl & SC_FORCED_MODE) ? "forced" : "trigger",
           (scopeCtrl & SC_TRIGGER_CH2) ? 2 : 1, (long)triggerMv,
           (scopeCtrl & SC_TRIGGER_ZERO) ? " (0 V override on)" : "");
    printf("       sample rate %lu: %lu S/s (%lu us)   ch1 trace %s   ch2 trace %s\r\n",
           (unsigned long)rate, (unsigned long)sampleRateHz[rate], (unsigned long)samplePeriodUs[rate],
           (scopeCtrl & SC_CH1_ENB) ? "on" : "off",
           (scopeCtrl & SC_CH2_ENB) ? "on" : "off");
}

static void printSettings(void)
{
    printf("--------------------------------------------------------------\r\n");
    printFgLine(0);
    printFgLine(1);
    printScopeLines();
    printf("FFT:   ch%u, %lu points, %s window, span %s",
           fftChannel, (unsigned long)fftPoints, fftHann ? "Hann" : "rectangular",
           fftSpanHz ? "" : "auto");
    if (fftSpanHz) printf("%lu Hz", (unsigned long)fftSpanHz);
    printf("\r\n--------------------------------------------------------------\r\n");
}

static void printFgMenu(void)
{
    printf("\r\n--- Function generator ---  (* = selected channel)\r\n");
    printFgLine(0);
    printFgLine(1);
    printf("1/2  select channel             m  mode (0 off, 1 fixed, 2 sweep)\r\n");
    printf("w    waveform (0 sine, 1 sinc)  f  fixed frequency, Hz\r\n");
    printf("s    sweep start, Hz            e  sweep end, Hz\r\n");
    printf("u    sweep duration, ms         a  show both channels\r\n");
    printf("?    this menu                  q/Esc  back to main menu\r\n");
}

static void fgMenu(void)
{
    u8 c;
    s32 v;
    u32 hz;
    fgChannel_t *p;

    printFgMenu();
    while (1) {
        printf("fg%u> ", fgSelected + 1);
        c = getKey();
        printf("%c\r\n", (c >= ' ' && c < 127) ? c : ' ');
        p = &fg[fgSelected];

        switch (c) {
        case 'q':
        case KEY_ESC:
            return;
        case '?':
            printFgMenu();
            break;
        case '1':
        case '2':
            fgSelected = c - '1';
            printf("channel %u selected\r\n", fgSelected + 1);
            break;
        case 'a':
            printFgLine(0);
            printFgLine(1);
            break;
        case 'm':
            printf("FG%u mode (0 off, 1 fixed, 2 sweep): ", fgSelected + 1);
            if (!readNumber(&v, 0)) break;
            if (v < 0 || v > 2) { printf("mode must be 0, 1 or 2\r\n"); break; }
            p->mode = (fgMode_t)v;
            updateFg(fgSelected);
            printFgLine(fgSelected);
            break;
        case 'w':
            printf("FG%u waveform (0 sine, 1 sinc): ", fgSelected + 1);
            if (!readNumber(&v, 0)) break;
            if (v != 0 && v != 1) { printf("waveform must be 0 or 1\r\n"); break; }
            p->sinc = (u8)v;
            updateFg(fgSelected);
            printFgLine(fgSelected);
            break;
        case 'f':
            if (!readFrequency("fixed frequency", &hz)) break;
            p->fixedHz = hz;
            if (p->mode == FG_FIXED) updateFg(fgSelected);
            printFgLine(fgSelected);
            if (p->mode != FG_FIXED) printf("(used in fixed mode: m then 1)\r\n");
            break;
        case 's':
            if (!readFrequency("sweep start", &hz)) break;
            p->sweepStartHz = hz;
            if (p->mode == FG_SWEEP) updateFg(fgSelected);
            printFgLine(fgSelected);
            break;
        case 'e':
            if (!readFrequency("sweep end", &hz)) break;
            p->sweepEndHz = hz;
            if (p->mode == FG_SWEEP) updateFg(fgSelected);
            printFgLine(fgSelected);
            break;
        case 'u':
            printf("sweep duration (1 - 600000 ms): ");
            if (!readNumber(&v, 0)) break;
            if (v < 1 || v > 600000) { printf("out of range\r\n"); break; }
            p->sweepDurationMs = (u32)v;
            if (p->mode == FG_SWEEP) updateFg(fgSelected);
            printFgLine(fgSelected);
            break;
        case '\r':
        case '\n':
            break;
        default:
            printf("unknown key, ? lists the keys\r\n");
            break;
        }
    }
}


/*===========================================================================
 * Oscilloscope
 *===========================================================================*/

static void printScopeMenu(void)
{
    printf("\r\n--- Oscilloscope ---\r\n");
    printScopeLines();
    printf("t  trigger voltage, mV          z  trigger level 0 V override on/off\r\n");
    printf("c  trigger channel 1/2          m  forced / trigger mode\r\n");
    printf("s  single capture (forced)      r  sample rate 0-3\r\n");
    printf("1  ch1 trace on/off             2  ch2 trace on/off\r\n");
    printf("h  reset scope + HDMI           ?  this menu\r\n");
    printf("q/Esc  back to main menu\r\n");
}

static void scopeMenu(void)
{
    u8 c;
    s32 v;
    u32 i;

    printScopeMenu();
    while (1) {
        printf("scope> ");
        c = getKey();
        printf("%c\r\n", (c >= ' ' && c < 127) ? c : ' ');

        switch (c) {
        case 'q':
        case KEY_ESC:
            return;
        case '?':
            printScopeMenu();
            break;
        case 't':
            printf("trigger voltage (-4999 to 4999 mV): ");
            if (!readNumber(&v, 1)) break;
            if (v < -4999 || v > 4999) { printf("out of range\r\n"); break; }
            triggerMv = v;
            REG_WRITE(TRIGGER_LEVEL_OFFSET, (u32)(mvToCounts(v) & 0xFFFF));
            printf("trigger %ld mV = %ld counts\r\n", (long)v, (long)mvToCounts(v));
            break;
        case 'z':
            scopeCtrl ^= SC_TRIGGER_ZERO;
            writeScopeCtrl();
            printf("trigger level 0 V override %s\r\n", (scopeCtrl & SC_TRIGGER_ZERO) ? "on" : "off");
            break;
        case 'c':
            scopeCtrl ^= SC_TRIGGER_CH2;
            writeScopeCtrl();
            printf("trigger on ch%u\r\n", (scopeCtrl & SC_TRIGGER_CH2) ? 2 : 1);
            break;
        case 'm':
            scopeCtrl ^= SC_FORCED_MODE;
            writeScopeCtrl();
            printf("%s mode\r\n", (scopeCtrl & SC_FORCED_MODE) ? "forced (s takes a screen)" : "trigger");
            break;
        case 's':
            if (!(scopeCtrl & SC_FORCED_MODE)) {
                printf("single capture works in forced mode (m)\r\n");
                break;
            }
            clearFlags(FLAG_SCOPE_FRAME);
            REG_WRITE(SCOPE_CTRL_OFFSET, scopeCtrl | SC_SINGLE_CAPTURE);   /* 0 -> 1 starts it */
            REG_WRITE(SCOPE_CTRL_OFFSET, scopeCtrl);
            if (waitFlagMs(FLAG_SCOPE_FRAME, 200))
                printf("screen captured\r\n");
            else
                printf("capture started (not finished yet)\r\n");
            break;
        case 'r':
            printf("sample rate (0 166.7k, 1 83.3k, 2 41.7k, 3 20.8k S/s): ");
            if (!readNumber(&v, 0)) break;
            if (v < 0 || v > 3) { printf("rate must be 0 - 3\r\n"); break; }
            scopeCtrl = (scopeCtrl & ~SC_RATE_MASK) | ((u32)v << SC_RATE_SHIFT);
            writeScopeCtrl();
            printf("%lu S/s, %lu us per sample, %lu us across the screen\r\n",
                   (unsigned long)sampleRateHz[v], (unsigned long)samplePeriodUs[v],
                   (unsigned long)(1000 * samplePeriodUs[v]));
            break;
        case '1':
            scopeCtrl ^= SC_CH1_ENB;
            writeScopeCtrl();
            printf("ch1 trace %s\r\n", (scopeCtrl & SC_CH1_ENB) ? "on" : "off");
            break;
        case '2':
            scopeCtrl ^= SC_CH2_ENB;
            writeScopeCtrl();
            printf("ch2 trace %s\r\n", (scopeCtrl & SC_CH2_ENB) ? "on" : "off");
            break;
        case 'h':
            REG_WRITE(SCOPE_CTRL_OFFSET, scopeCtrl & ~SC_RUN);
            for (i = 0; i < 1000; i++) (void)REG_READ(STATUS_OFFSET);  /* a few us */
            writeScopeCtrl();
            printf("scope reset\r\n");
            break;
        case '\r':
        case '\n':
            break;
        default:
            printf("unknown key, ? lists the keys\r\n");
            break;
        }
    }
}


/*===========================================================================
 * Live measurements
 *===========================================================================*/

typedef struct {
    u32 freqHz;
    s32 ppMv, maxMv, minMv, midMv;
} measure_t;

static void readMeasure(int ch, measure_t *m)
{
    u32 maxmin = REG_READ(ch == 1 ? CH1_MAXMIN_OFFSET : CH2_MAXMIN_OFFSET);
    s32 mx = (s16)(maxmin >> 16), mn = (s16)(maxmin & 0xFFFF);
    m->freqHz = REG_READ(ch == 1 ? CH1_FREQ_OFFSET : CH2_FREQ_OFFSET);
    m->ppMv = countsToMv((s32)REG_READ(ch == 1 ? CH1_PP_OFFSET : CH2_PP_OFFSET));
    m->maxMv = countsToMv(mx);
    m->minMv = countsToMv(mn);
    m->midMv = countsToMv((mx + mn) / 2);
}

static void printMeasureRow(int ch, const measure_t *m)
{
    printf("\x1b[K  Channel %d   ", ch);
    printf("%7lu Hz  ", (unsigned long)m->freqHz);
    if (m->freqHz > 0) printFixed(1.0e6 / (double)m->freqHz, 1, 10);
    else printf("%10s", "--");
    printf(" us  %6ld mV  %6ld mV  %6ld mV  %6ld mV\r\n",
           (long)m->ppMv, (long)m->maxMv, (long)m->minMv, (long)m->midMv);
}

static void printFgShort(u8 ch)
{
    fgChannel_t *p = &fg[ch];
    printf("FG%u %s %s", ch + 1, modeName[p->mode], p->sinc ? "sinc" : "sine");
    if (p->mode == FG_FIXED) printf(" %lu Hz", (unsigned long)p->fixedHz);
    if (p->mode == FG_SWEEP) printf(" %lu->%lu Hz (now %lu)", (unsigned long)p->sweepStartHz,
                                    (unsigned long)p->sweepEndHz, (unsigned long)p->currentHz);
}

/* Full-screen view, redrawn in place every time the hardware finishes a
 * 1 s measurement gate.  Any of q / Esc returns to the main menu. */
static void liveMenu(void)
{
    measure_t m1, m2;
    u32 updates = 0;
    u8 c;
    u32 rate;

    clearScreen();
    printf("\x1b[?25l");                                    /* hide cursor */
    printf("Live measurements  (hardware, 1 s window, new line every second)\r\n");
    printf("q or Esc: back to the main menu\r\n\r\n");
    printf("               Frequency      Period         Vpp       Vmax       Vmin       Vmid\r\n");
    printf("\r\n\r\n\r\n\r\n\r\n");
    printf("waiting for the first 1 s window...\r\n");

    clearFlags(FLAG_MEASURE_READY);
    while (1) {
        while (!(REG_READ(FLAGS_OFFSET) & FLAG_MEASURE_READY)) {
            if (keyWaiting()) {
                c = getKey();
                if (c == 'q' || c == KEY_ESC) {
                    printf("\x1b[?25h\x1b[12;1H\r\n");     /* cursor back, below the view */
                    return;
                }
            }
        }
        readMeasure(1, &m1);
        readMeasure(2, &m2);
        clearFlags(FLAG_MEASURE_READY);
        updates++;
        rate = currentRate();

        printf("\x1b[5;1H");                                /* row 5: channel 1 */
        printMeasureRow(1, &m1);
        printMeasureRow(2, &m2);
        printf("\x1b[K\r\n\x1b[K  sample rate %lu S/s   ", (unsigned long)sampleRateHz[rate]);
        printFgShort(0);
        printf("   ");
        printFgShort(1);
        printf("\r\n\x1b[K  updates: %lu\r\n", (unsigned long)updates);
        printf("\x1b[K\r\n\x1b[K");
        if (m1.freqHz > sampleRateHz[rate] / 4 || m2.freqHz > sampleRateHz[rate] / 4)
            printf("  note: a frequency above 1/4 of the sample rate reads low; raise the rate\r\n");
        else
            printf("\r\n");
    }
}


/*===========================================================================
 * Capture buffer (shared by the FFT and the 64-sample listing)
 *===========================================================================*/

/* Hold the capture buffer and wait until it is full of fresh samples.
 * Returns 1 on success.  The caller releases it with captureRelease(). */
static int captureHold(void)
{
    u32 needMs = (u32)((u64)captureLength * samplePeriodUs[currentRate()] / 1000u) + 500u;

    clearFlags(FLAG_CAPTURE_DONE);
    REG_WRITE(FLAG_CTRL_OFFSET, CAPTURE_HOLD);
    if (!waitFlagMs(FLAG_CAPTURE_DONE, needMs)) {
        REG_WRITE(FLAG_CTRL_OFFSET, 0);
        printf("no samples: is the scope running (main menu 2, then h resets it)?\r\n");
        return 0;
    }
    return 1;
}

static void captureRelease(void)
{
    REG_WRITE(FLAG_CTRL_OFFSET, 0);
}

/* Sample i of the held buffer, 0 = oldest */
static s32 captureSample(u32 i, int ch)
{
    u32 raw;
    REG_WRITE(CAPTURE_INDEX_OFFSET, i);
    raw = REG_READ(CAPTURE_DATA_OFFSET);
    return (ch == 1) ? (s16)(raw & 0xFFFF) : (s16)(raw >> 16);
}


/*===========================================================================
 * FFT
 *===========================================================================*/

#define PI_D        3.14159265358979323846

/* sin and cos of x in [0, 2*pi), Taylor series after quadrant reduction */
static void sinCos(double x, double *s, double *c)
{
    double halfPi = PI_D / 2.0;
    int q = (int)(x / halfPi + 0.5);
    double r = x - q * halfPi;                           /* |r| <= pi/4 */
    double r2 = r * r;
    double sr = r * (1.0 - r2 / 6.0 * (1.0 - r2 / 20.0 * (1.0 - r2 / 42.0 * (1.0 - r2 / 72.0 * (1.0 - r2 / 110.0)))));
    double cr = 1.0 - r2 / 2.0 * (1.0 - r2 / 12.0 * (1.0 - r2 / 30.0 * (1.0 - r2 / 56.0 * (1.0 - r2 / 90.0))));
    switch (q & 3) {
    case 0:  *s =  sr; *c =  cr; break;
    case 1:  *s =  cr; *c = -sr; break;
    case 2:  *s = -sr; *c = -cr; break;
    default: *s = -cr; *c =  sr; break;
    }
}

static double mySqrt(double v)
{
    double x;
    int i;
    if (v <= 0.0) return 0.0;
    x = (v > 1.0) ? v : 1.0;
    for (i = 0; i < 60; i++) {
        double nx = 0.5 * (x + v / x);
        if (nx == x) break;
        x = nx;
    }
    return x;
}

/* log10 for v > 0: split off the power of two, series for ln of the rest */
static double myLog10(double v)
{
    int e = 0;
    double y, y2, ln;
    if (v <= 0.0) return -300.0;
    while (v >= 2.0) { v *= 0.5; e++; }
    while (v < 1.0)  { v *= 2.0; e--; }
    y = (v - 1.0) / (v + 1.0);                           /* v in [1, 2) */
    y2 = y * y;
    ln = 2.0 * y * (1.0 + y2 * (1.0 / 3 + y2 * (1.0 / 5 + y2 * (1.0 / 7 + y2 * (1.0 / 9 + y2 * (1.0 / 11 + y2 / 13))))));
    return (ln + e * 0.69314718055994531) * 0.43429448190325183;
}

static void makeTwiddles(void)
{
    u32 k;
    double s, c;
    for (k = 0; k < FFT_MAX / 2; k++) {
        sinCos(2.0 * PI_D * (double)k / (double)FFT_MAX, &s, &c);
        twRe[k] = (float)c;
        twIm[k] = (float)(-s);
    }
    twiddlesReady = 1;
}

/* In-place radix-2 FFT of fftRe / fftIm, n a power of two <= FFT_MAX */
static void fft(u32 n)
{
    u32 i, j, k, len, half, step;
    u32 bits = 0;

    while ((1u << bits) < n) bits++;
    for (i = 0; i < n; i++) {                            /* bit reversal */
        j = 0;
        for (k = 0; k < bits; k++) j |= ((i >> k) & 1u) << (bits - 1 - k);
        if (j > i) {
            float t = fftRe[i]; fftRe[i] = fftRe[j]; fftRe[j] = t;
            t = fftIm[i]; fftIm[i] = fftIm[j]; fftIm[j] = t;
        }
    }
    for (len = 2; len <= n; len <<= 1) {                 /* butterflies */
        half = len >> 1;
        step = FFT_MAX / len;
        for (i = 0; i < n; i += len) {
            for (k = 0; k < half; k++) {
                float wr = twRe[k * step], wi = twIm[k * step];
                float ar = fftRe[i + k + half], ai = fftIm[i + k + half];
                float tr = ar * wr - ai * wi;
                float ti = ar * wi + ai * wr;
                fftRe[i + k + half] = fftRe[i + k] - tr;
                fftIm[i + k + half] = fftIm[i + k] - ti;
                fftRe[i + k] += tr;
                fftIm[i + k] += ti;
            }
        }
    }
}

/* Amplitude (mV, peak) of a single bin, window corrected.  Exact only
 * when the tone sits on the bin; used for the bin listing. */
static double binAmplitudeMv(double power, u32 n)
{
    double coherentGain = fftHann ? 0.5 : 1.0;
    double ampCounts = 2.0 * mySqrt(power) / ((double)n * coherentGain);
    return ampCounts * 5000.0 / 32768.0;
}

/* Amplitude (mV, peak) of a tone from the energy of its whole main lobe.
 * Parseval: the bins of one tone hold N * (A^2 / 4) * sum(w^2), and
 * sum(w^2) = 3N/8 for Hann, N for rectangular.  Summing the lobe removes
 * the up-to-1.4 dB error of reading one bin when the tone falls between
 * bins. */
static double toneAmplitudeMv(u32 k, u32 n)
{
    u32 half = fftHann ? 2 : 3, i;
    double energy = 0.0, sumW2 = fftHann ? 0.375 * n : (double)n;
    for (i = (k > half) ? k - half : 1; i <= k + half && i <= n / 2; i++) energy += fftPower[i];
    return 2.0 * mySqrt(energy / ((double)n * sumW2)) * 5000.0 / 32768.0;
}

typedef struct { double hz; double mv; double db; } peak_t;

/* Up to maxPeaks largest local maxima (over +/-3 bins, so window side lobes
 * are skipped), at least 5 bins apart, strongest first */
static int findPeaks(peak_t *pk, int maxPeaks, u32 n, double fs)
{
    u32 half = n / 2, k;
    int count = 0, i, j;
    u32 used[16];
    double pmax = 0.0;

    for (k = 1; k < half; k++) if (fftPower[k] > pmax) pmax = fftPower[k];
    if (pmax <= 0.0) return 0;

    for (i = 0; i < maxPeaks; i++) {
        double best = 0.0;
        u32 bk = 0;
        for (k = 3; k + 3 < half; k++) {
            int near = 0, m;
            for (m = 1; m <= 3; m++)                     /* local maximum over +/-3 bins */
                if (fftPower[k] < fftPower[k - m] || fftPower[k] < fftPower[k + m]) near = 1;
            for (j = 0; j < count; j++) if (k + 5 > used[j] && k < used[j] + 5) near = 1;
            if (near) continue;
            if (fftPower[k] > best) { best = fftPower[k]; bk = k; }
        }
        if (bk == 0 || best < pmax * 1e-6) break;        /* nothing above -60 dB */
        {
            /* parabolic interpolation on log power around the peak */
            double a = myLog10(fftPower[bk - 1] + 1e-12);
            double b = myLog10(fftPower[bk] + 1e-12);
            double c = myLog10(fftPower[bk + 1] + 1e-12);
            double den = a - 2.0 * b + c;
            double d = (den != 0.0) ? 0.5 * (a - c) / den : 0.0;
            if (d > 0.5) d = 0.5;
            if (d < -0.5) d = -0.5;
            pk[count].hz = ((double)bk + d) * fs / (double)n;
            pk[count].mv = toneAmplitudeMv(bk, n);
            pk[count].db = 10.0 * myLog10(fftPower[bk] / pmax);
        }
        used[count++] = bk;
    }
    return count;
}

/* Round up to 1, 2 or 5 times a power of ten */
static double niceSpan(double v)
{
    double p = 1.0;
    while (p * 10.0 <= v) p *= 10.0;
    if (v <= p) return p;
    if (v <= 2.0 * p) return 2.0 * p;
    if (v <= 5.0 * p) return 5.0 * p;
    return 10.0 * p;
}

#define SPEC_COLS 64
#define SPEC_ROWS 15            /* 4 dB per row: 0 to -60 dB */

static void printSpectrum(u32 n, double fs, double spanHz)
{
    double colDb[SPEC_COLS];
    double pmax = 0.0, binHz = fs / (double)n;
    u32 k, col, row;
    char line[SPEC_COLS + 1];

    for (k = 1; k <= n / 2; k++) if (fftPower[k] > pmax) pmax = fftPower[k];
    for (col = 0; col < SPEC_COLS; col++) {
        double f0 = spanHz * col / SPEC_COLS, f1 = spanHz * (col + 1) / SPEC_COLS, p = 0.0;
        u32 k0 = (u32)(f0 / binHz), k1 = (u32)(f1 / binHz);
        if (k0 < 1) k0 = 1;
        if (k1 > n / 2) k1 = n / 2;
        if (k1 < k0) k1 = k0;
        for (k = k0; k <= k1; k++) if (fftPower[k] > p) p = fftPower[k];
        colDb[col] = (p > 0.0 && pmax > 0.0) ? 10.0 * myLog10(p / pmax) : -200.0;
    }
    printf("\r\n");
    for (row = 0; row < SPEC_ROWS; row++) {
        double level = -4.0 * row;                       /* top of this row */
        for (col = 0; col < SPEC_COLS; col++) line[col] = (colDb[col] >= level - 2.0) ? '#' : ' ';
        line[SPEC_COLS] = 0;
        if (row % 3 == 0) printf("%4d dB |%s\r\n", (int)level, line);
        else printf("        |%s\r\n", line);
    }
    printf("        +");
    for (col = 0; col < SPEC_COLS; col++) putchar((col % 16 == 0) ? '+' : '-');
    printf("+\r\n");
    {
        /* tick labels under columns 0, 16, 32, 48 and 64 */
        char lab[SPEC_COLS + 40];
        int pos, len, t;
        for (pos = 0; pos < (int)sizeof(lab) - 1; pos++) lab[pos] = ' ';
        lab[sizeof(lab) - 1] = 0;
        for (t = 0; t <= 4; t++) {
            char txt[16];
            double f = spanHz * t / 4.0;
            if (spanHz >= 20000.0) snprintf(txt, sizeof(txt), "%ld.%ldk", (long)(f / 1000.0), (long)(f / 100.0) % 10);
            else snprintf(txt, sizeof(txt), "%ld", (long)(f + 0.5));
            len = (int)strlen(txt);
            pos = 9 + t * 16 - ((t == 0) ? 0 : (t == 4) ? len - 1 : len / 2);
            if (pos < 0) pos = 0;
            if (pos + len < (int)sizeof(lab) - 1) memcpy(&lab[pos], txt, len);
        }
        for (pos = (int)sizeof(lab) - 2; pos > 0 && lab[pos] == ' '; pos--) lab[pos] = 0;
        printf("%s %s\r\n", lab, (spanHz >= 20000.0) ? "Hz (k = kHz)" : "Hz");
    }
}

static void fftRun(void)
{
    u32 n = fftPoints, i, start, t0;
    double fs = sampleRateExact(), sum = 0.0, mean;
    peak_t pk[5];
    int np, j;
    double spanHz;

    if (n > captureLength) n = captureLength;
    if (!twiddlesReady) makeTwiddles();

    printf("capturing %lu samples of ch%u at %lu S/s...\r\n",
           (unsigned long)n, fftChannel, (unsigned long)sampleRateHz[currentRate()]);
    if (!captureHold()) return;
    start = captureLength - n;                           /* newest n samples */
    for (i = 0; i < n; i++) {
        s32 v = captureSample(start + i, fftChannel);
        fftRe[i] = (float)v;
        sum += v;
    }
    captureRelease();

    t0 = msTicks;
    mean = sum / (double)n;
    for (i = 0; i < n; i++) {
        double w = 1.0, s, c;
        if (fftHann) {
            sinCos(2.0 * PI_D * (double)i / (double)n, &s, &c);
            w = 0.5 - 0.5 * c;
        }
        fftRe[i] = (float)((fftRe[i] - mean) * w);       /* DC removed, windowed */
        fftIm[i] = 0.0f;
    }
    fft(n);
    for (i = 0; i <= n / 2; i++) fftPower[i] = fftRe[i] * fftRe[i] + fftIm[i] * fftIm[i];
    fftValid = 1;
    fftLastN = n;
    fftLastRate = currentRate();
    fftLastChannel = fftChannel;
    fftLastMeanMv = mean * 5000.0 / 32768.0;

    np = findPeaks(pk, 5, n, fs);
    printf("FFT: %lu points, fs %lu S/s, bin width ", (unsigned long)n,
           (unsigned long)sampleRateHz[currentRate()]);
    printFixed(fs / n, 2, 0);
    printf(" Hz, %s window, %lu ms\r\n", fftHann ? "Hann" : "rectangular", (unsigned long)(msTicks - t0));
    printf("mean (DC) ");
    printFixed(fftLastMeanMv, 0, 0);
    printf(" mV, removed before the FFT\r\n");
    printf("  #   frequency (Hz)   amplitude (mV peak)   level (dB)\r\n");
    for (j = 0; j < np; j++) {
        printf("  %d ", j + 1);
        printFixed(pk[j].hz, 1, 16);
        printFixed(pk[j].mv, 1, 18);
        printFixed(pk[j].db, 1, 16);
        printf("\r\n");
    }
    if (np == 0) printf("  no peaks: the input looks flat\r\n");

    if (fftSpanHz) spanHz = fftSpanHz;
    else spanHz = (np > 0) ? niceSpan(pk[0].hz * 8.0) : fs / 2.0;
    if (spanHz > fs / 2.0) spanHz = fs / 2.0;
    if (spanHz < 20.0 * fs / n) spanHz = 20.0 * fs / n;
    printSpectrum(n, fs, spanHz);
}

static void fftDump(void)
{
    u32 k;
    double fs;
    if (!fftValid) { printf("run an FFT first (r)\r\n"); return; }
    fs = 50.0e6 / (double)samplePeriodClocks[fftLastRate];
    printf("first 64 bins of the last FFT (ch%u, %lu points)\r\n", fftLastChannel, (unsigned long)fftLastN);
    printf(" bin   frequency (Hz)   amplitude (mV)\r\n");
    for (k = 0; k < 64 && k <= fftLastN / 2; k++) {
        printf("%4lu ", (unsigned long)k);
        printFixed(k * fs / fftLastN, 1, 16);
        printFixed(k == 0 ? fftLastMeanMv : binAmplitudeMv(fftPower[k], fftLastN), 2, 16);
        printf("\r\n");
    }
}

static void printFftMenu(void)
{
    printf("\r\n--- FFT ---  ch%u, %lu points, %s window, span ", fftChannel,
           (unsigned long)fftPoints, fftHann ? "Hann" : "rectangular");
    if (fftSpanHz) printf("%lu Hz", (unsigned long)fftSpanHz); else printf("auto");
    printf(", sample rate %lu S/s\r\n", (unsigned long)sampleRateHz[currentRate()]);
    printf("r  capture and run the FFT      1/2  channel\r\n");
    printf("n  points (1024 - %lu)        w  window Hann / rectangular\r\n", (unsigned long)captureLength);
    printf("z  display span, Hz (0 = auto)  d  list the first 64 bins\r\n");
    printf("?  this menu                    q/Esc  back to main menu\r\n");
    printf("Bin width = sample rate / points; change the rate in the scope menu.\r\n");
}

static void fftMenu(void)
{
    u8 c;
    s32 v;

    if (captureLength < 1024) {
        printf("the FFT needs hardware revision 2 (16384-sample buffer); this bitstream has %lu\r\n",
               (unsigned long)captureLength);
        return;
    }
    printFftMenu();
    while (1) {
        printf("fft> ");
        c = getKey();
        printf("%c\r\n", (c >= ' ' && c < 127) ? c : ' ');

        switch (c) {
        case 'q':
        case KEY_ESC:
            return;
        case '?':
            printFftMenu();
            break;
        case 'r':
        case ' ':
            fftRun();
            break;
        case '1':
        case '2':
            fftChannel = c - '0';
            printf("FFT on ch%u\r\n", fftChannel);
            break;
        case 'n':
            printf("points (1024, 2048, 4096, 8192 or 16384): ");
            if (!readNumber(&v, 0)) break;
            if (v != 1024 && v != 2048 && v != 4096 && v != 8192 && v != 16384) {
                printf("must be a power of two from 1024 to 16384\r\n");
                break;
            }
            if ((u32)v > captureLength) v = (s32)captureLength;
            fftPoints = (u32)v;
            printf("%lu points: bin width ", (unsigned long)fftPoints);
            printFixed(sampleRateExact() / fftPoints, 2, 0);
            printf(" Hz at the current sample rate\r\n");
            break;
        case 'w':
            fftHann = !fftHann;
            printf("%s window\r\n", fftHann ? "Hann" : "rectangular");
            break;
        case 'z':
            printf("display span in Hz (0 = auto): ");
            if (!readNumber(&v, 0)) break;
            if (v < 0) { printf("out of range\r\n"); break; }
            fftSpanHz = (u32)v;
            break;
        case 'd':
            fftDump();
            break;
        case '\r':
        case '\n':
            break;
        default:
            printf("unknown key, ? lists the keys\r\n");
            break;
        }
    }
}


/*===========================================================================
 * Debug
 *===========================================================================*/

static void registerDump(void)
{
    static const char *name[NUM_REGS] = {
        "SCOPE_CTRL", "TRIGGER_LEVEL", "FG1_CTRL", "FG1_FREQ",
        "FG2_CTRL", "FG2_FREQ", "FLAG_CTRL", "CAPTURE_INDEX",
        "FLAGS", "CAPTURE_DATA", "LIVE_SAMPLE", "CH1_PP",
        "CH2_PP", "CH1_FREQ", "CH2_FREQ", "STATUS",
        "CH1_MAXMIN", "CH2_MAXMIN", "CAPTURE_LENGTH", "VERSION" };
    u32 i;

    printf("scopeFg_ip at 0x%08lx\r\n", (unsigned long)SCOPEFG_BASEADDR);
    for (i = 0; i < NUM_REGS; i++) {
        printf("  0x%02lx %-14s 0x%08lx\r\n", (unsigned long)(4 * i), name[i],
               (unsigned long)REG_READ(4 * i));
    }
}

static void showFlags(void)
{
    u32 f = REG_READ(FLAGS_OFFSET);
    printf("FLAGS 0x%02lx: CAPTURE_DONE %lu  NEW_SAMPLE %lu  SCOPE_FRAME %lu  MEASURE_READY %lu  OVERRUN %lu\r\n",
           (unsigned long)f, (unsigned long)(f & 1), (unsigned long)((f >> 1) & 1), (unsigned long)((f >> 2) & 1),
           (unsigned long)((f >> 3) & 1), (unsigned long)((f >> 4) & 1));
}

static void showStatus(void)
{
    static const char *bit[10] = { "short delay done", "long delay done", "sample interval",
                                   "memory full", "ch1 trigger", "ch2 trigger", "storing into BRAM",
                                   "single capture request", "AD7606 busy", "forced mode" };
    u32 s = REG_READ(STATUS_OFFSET), i;
    printf("STATUS 0x%08lx: %lu pairs in the capture buffer\r\n", (unsigned long)s,
           (unsigned long)((s >> 16) & 0x7FFF));
    for (i = 0; i < 10; i++) printf("  sw(%lu) %-24s %lu\r\n", (unsigned long)i, bit[i], (unsigned long)((s >> i) & 1));
}

/* Last 64 samples of one channel, oldest first */
static void showLast64(void)
{
    s32 ch, sample;
    u32 i, rate, start;

    printf("channel (1 or 2): ");
    if (!readNumber(&ch, 0)) return;
    if (ch != 1 && ch != 2) {
        printf("channel must be 1 or 2\r\n");
        return;
    }
    if (!captureHold()) return;
    rate = currentRate();
    start = captureLength - 64;
    printf("last 64 ch%ld samples, %lu us apart (index 0 oldest)\r\n",
           (long)ch, (unsigned long)samplePeriodUs[rate]);
    printf(" idx   t(us)   counts      mV\r\n");
    for (i = 0; i < 64; i++) {
        sample = captureSample(start + i, ch);
        printf("%4lu  %6lu   %6ld   %5ld\r\n", (unsigned long)i,
               (unsigned long)(i * samplePeriodUs[rate]), (long)sample, (long)countsToMv(sample));
    }
    captureRelease();
}

static void showLiveSample(void)
{
    u32 raw;
    s32 c1, c2;

    clearFlags(FLAG_NEW_SAMPLE | FLAG_OVERRUN);
    if (!waitFlagMs(FLAG_NEW_SAMPLE, 100)) {
        printf("no samples: is the scope running?\r\n");
        return;
    }
    raw = REG_READ(LIVE_SAMPLE_OFFSET);
    c1 = (s16)(raw & 0xFFFF);
    c2 = (s16)(raw >> 16);
    printf("ch1 %6ld counts = %5ld mV    ch2 %6ld counts = %5ld mV\r\n",
           (long)c1, (long)countsToMv(c1), (long)c2, (long)countsToMv(c2));
}

static void printDebugMenu(void)
{
    printf("\r\n--- Debug ---\r\n");
    printf("r  register dump                f  flag register\r\n");
    printf("s  scope status word            v  last 64 samples of ch1 or ch2\r\n");
    printf("l  newest ch1 / ch2 sample      x  reset scope + HDMI\r\n");
    printf("?  this menu                    q/Esc  back to main menu\r\n");
}

static void debugMenu(void)
{
    u8 c;
    u32 i;

    printDebugMenu();
    while (1) {
        printf("debug> ");
        c = getKey();
        printf("%c\r\n", (c >= ' ' && c < 127) ? c : ' ');

        switch (c) {
        case 'q':
        case KEY_ESC:
            return;
        case '?': printDebugMenu(); break;
        case 'r': registerDump(); break;
        case 'f': showFlags(); break;
        case 's': showStatus(); break;
        case 'v': showLast64(); break;
        case 'l': showLiveSample(); break;
        case 'x':
            REG_WRITE(SCOPE_CTRL_OFFSET, scopeCtrl & ~SC_RUN);
            for (i = 0; i < 1000; i++) (void)REG_READ(STATUS_OFFSET);
            writeScopeCtrl();
            printf("scope reset\r\n");
            break;
        case '\r':
        case '\n':
            break;
        default:
            printf("unknown key, ? lists the keys\r\n");
            break;
        }
    }
}


/*===========================================================================
 * Main menu
 *===========================================================================*/

static void printMainMenu(void)
{
    printf("\r\n=== EENG 484 Lab 6: oscilloscope + function generator ===\r\n");
    printf("1  Function generator           4  FFT\r\n");
    printf("2  Oscilloscope                 5  Debug\r\n");
    printf("3  Live measurements (frequency, Vpp, Vmax, Vmin, updating)\r\n");
    printf("s  show all settings            c  clear screen\r\n");
    printf("?  this menu\r\n");
}

int main()
{
    u8 c;
    int Status;
    u32 version;

    init_platform();

    /* Hardware to a known state before the timer starts */
    writeScopeCtrl();
    REG_WRITE(TRIGGER_LEVEL_OFFSET, 0);
    REG_WRITE(FLAG_CTRL_OFFSET, 0);
    applyFg(0);
    applyFg(1);
    clearFlags(0xFF);

    version = REG_READ(VERSION_OFFSET);
    captureLength = REG_READ(CAPTURE_LENGTH_OFFSET);
    if (captureLength < 64 || captureLength > FFT_MAX) captureLength = 64;   /* revision 1 hardware */
    fftPoints = (captureLength >= FFT_MAX) ? FFT_MAX : captureLength;

    Status = SetupInterruptSystem(INTC_DEVICE_ID, &InterruptController);
    if (Status != XST_SUCCESS) {
        printf("!!! SetupInterruptSystem FAILED !!!\n\r");
        return XST_FAILURE;
    }

    Status = SetupIntervalTimerWithInterrupt();
    if (Status != XST_SUCCESS) {
        printf("!!! SetupIntervalTimerWithInterrupt FAILED !!!\n\r");
        return Status;
    }

    printf("\r\nLab 6 oscilloscope + function generator, hardware version 0x%08lx, %lu-sample capture\r\n",
           (unsigned long)version, (unsigned long)captureLength);
    if (version != HW_VERSION)
        printf("warning: this firmware expects hardware version 0x%08lx; rebuild or reload the bitstream\r\n",
               (unsigned long)HW_VERSION);
    printMainMenu();

    while (1) {
        printf("lab6> ");
        c = getKey();
        printf("%c\r\n", (c >= ' ' && c < 127) ? c : ' ');

        switch (c) {
        case '1': fgMenu(); printMainMenu(); break;
        case '2': scopeMenu(); printMainMenu(); break;
        case '3': liveMenu(); printMainMenu(); break;
        case '4': fftMenu(); printMainMenu(); break;
        case '5': debugMenu(); printMainMenu(); break;
        case 's': printSettings(); break;
        case 'c': clearScreen(); printMainMenu(); break;
        case '?': printMainMenu(); break;
        case '\r':
        case '\n':
            break;
        default:
            printf("unknown key, ? lists the keys\r\n");
            break;
        }
    }

    return 0;
}


/****************************************************************************/
/**
 * Sets up TTC0 to interrupt at SWEEP_TICK_HZ (same code as Lab 5).
 *****************************************************************************/
int SetupIntervalTimerWithInterrupt(void)
{
    int Status;
    TmrCntrSetup    *TimerSetup;
    XTtcPs_Config   *Config;
    XTtcPs          *TtcTimerInstPtr;

    TtcTimerInstPtr = &(TtcPsInst[TTC0_0_DEVICE_ID]);
    TimerSetup = &SettingsTable[TTC0_0_DEVICE_ID];

    TimerSetup->Options |= (XTTCPS_OPTION_INTERVAL_MODE |
                          XTTCPS_OPTION_WAVE_DISABLE);

    Config = XTtcPs_LookupConfig(TTC0_0_DEVICE_ID);
    if (NULL == Config) {
        return XST_FAILURE;
    }

    Status = XTtcPs_CfgInitialize(TtcTimerInstPtr, Config, Config->BaseAddress);
    if (Status != XST_SUCCESS) {
        return XST_FAILURE;
    }

    XTtcPs_SetOptions(TtcTimerInstPtr, TimerSetup->Options);

    XTtcPs_CalcIntervalFromFreq(TtcTimerInstPtr, TimerSetup->OutputHz,
        &(TimerSetup->Interval), &(TimerSetup->Prescaler));

    XTtcPs_SetInterval(TtcTimerInstPtr, TimerSetup->Interval);
    XTtcPs_SetPrescaler(TtcTimerInstPtr, TimerSetup->Prescaler);

    Status = XScuGic_Connect(&InterruptController, TTC0_0_INTR_ID,
        (Xil_ExceptionHandler)XTtcPs_InterruptHandler, (void *)TtcTimerInstPtr);
    if (Status != XST_SUCCESS) {
        return XST_FAILURE;
    }

    XTtcPs_SetStatusHandler(&(TtcPsInst[TTC0_0_DEVICE_ID]), &(TtcPsInst[TTC0_0_DEVICE_ID]),
                          (XTtcPs_StatusHandler)Ttc0IsrHander);

    XScuGic_Enable(&InterruptController, TTC0_0_INTR_ID);
    XTtcPs_EnableInterrupts(TtcTimerInstPtr, XTTCPS_IXR_INTERVAL_MASK);
    XTtcPs_Start(TtcTimerInstPtr);

    return Status;
}


/****************************************************************************/
/**
 * Sets up the interrupt controller (same code as Lab 5).
 *****************************************************************************/
static int SetupInterruptSystem(u16 IntcDeviceID, XScuGic *IntcInstancePtr)
{
    int Status;
    XScuGic_Config *IntcConfig;

    IntcConfig = XScuGic_LookupConfig(IntcDeviceID);
    if (NULL == IntcConfig) {
        return XST_FAILURE;
    }

    Status = XScuGic_CfgInitialize(IntcInstancePtr, IntcConfig,
        IntcConfig->CpuBaseAddress);
    if (Status != XST_SUCCESS) {
        return XST_FAILURE;
    }

    Xil_ExceptionRegisterHandler(XIL_EXCEPTION_ID_INT,
        (Xil_ExceptionHandler) XScuGic_InterruptHandler,
        IntcInstancePtr);

    Xil_ExceptionEnable();

    return XST_SUCCESS;
}


/***************************************************************************/
/**
 * TTC0 interrupt, SWEEP_TICK_HZ times a second.  Counts milliseconds and,
 * for each channel in sweep mode, advances the sweep time by 1 ms and writes
 *     f = start + (end - start) * t / duration
 * to its frequency register.  Works for falling sweeps (end < start) too.
 ***************************************************************************/
static void Ttc0IsrHander(void *CallBackRef, u32 StatusEvent)
{
    u8 ch;
    s64 span;
    u32 hz;

    (void)CallBackRef;
    if ((StatusEvent & XTTCPS_IXR_INTERVAL_MASK) == 0) return;

    msTicks++;
    for (ch = 0; ch < 2; ch++) {
        fgChannel_t *p = &fg[ch];
        if (p->mode != FG_SWEEP || p->sweepDurationMs == 0) continue;

        p->sweepElapsedMs++;
        if (p->sweepElapsedMs >= p->sweepDurationMs) p->sweepElapsedMs = 0;

        span = (s64)p->sweepEndHz - (s64)p->sweepStartHz;
        hz = (u32)((s64)p->sweepStartHz + (span * (s64)p->sweepElapsedMs) / (s64)p->sweepDurationMs);
        if (hz != p->currentHz) {
            p->currentHz = hz;
            REG_WRITE(p->freqOffset, hz);
        }
    }
}
