// simdos.c: boot an FM-11 MS-DOS disk image in a software 8086 (Unicorn)
// usage: simdos IMAGE.2hd [options]   (simdos --help; cc ... -lunicorn)
#include <setjmp.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unicorn/unicorn.h>

#define BOOTTRK     3328
#define HOT_MAX     0x110000L
#define LAST_MAX    64
#define DUMP_MAX    32
#define LSN_MAX     40
#define DWLOG_MAX   8

typedef struct Buf {
    uint8_t*    p;
    size_t      n;
    size_t      cap;
    size_t      head;
} Buf;

typedef struct Opt {
    char const* image;
    long        max;
    char const* type;
    char const* stype;
    long        ram;
    long        hot;
    long        stop_idle;
    char const* dw;
    char const* dwsave;
    long        dwfault;
    long        dwdrop;
    long        dwdropn;
    long        dwreqdrop;
    long        type_after_dwbad;
    int         dwnocrc;
    char const* save;
    char const* dump[DUMP_MAX];
    int         ndump;
    long        trace_at;
    long        trace_n;
    int         ref;
    long        cslog;
    long        csto;
    long        brk;
    long        brk_words;
    long        brk_n;
    int         zcatch;
    long        catch_from;
    long        stack;
    long        ips;
    int         log;
} Opt;

typedef struct Dw {
    int         on;
    Buf         img;
    uint8_t     buf[5 + 256 + 2];
    int         n;
    uint8_t     data[256];
    long        fault;
    long        drop;
    long        dropn;
    int         nocrc;
    long        reqdrop;
    long        nrq;
    int         skip;
    long        nreq;
    long        reads;
    long        writes;
    long        retries;
    long        bad;
    int         log[DWLOG_MAX];
    int         nlog;
    char        lsnk[LSN_MAX];
    long        lsn[LSN_MAX];
    int         nlsn;
} Dw;

typedef struct Hw {
    Buf         img;
    int         dma_flip;
    unsigned    dma_addr;
    unsigned    dma_count;
    unsigned    dma_bank;
    unsigned    dma_mode;
    unsigned    fd[6];
    int         halted;
    uint8_t     shram[128];
    Buf         screen;
    Buf         serial;
    Buf         err2;
    Buf         keys;
    long        keys_after_bad;
    int         keys_wait;
    Buf         srx;
    long        reads;
    long        writes;
} Hw;

enum { K_INT, K_NUM, K_STR, K_FLAG, K_DUMP };

typedef struct OptDef {
    char const* name;
    int         kind;
    void*       p;
    char const* help;
} OptDef;

static Opt      s_o;
static Hw       s_hw;
static Dw       s_dw;
static jmp_buf  s_jmp;
static int      s_inhook;
static char     s_err[300];
static int      s_failed;
static uint32_t s_hot[HOT_MAX];
static uint32_t s_first[HOT_MAX];
static uint32_t s_seq;
static uint64_t s_last[LAST_MAX];
static unsigned long s_lastn;
static long     s_idle;
static unsigned s_ticks;
static long     s_brkc;
static int      s_brk_done;
static long     s_trace;
static int      s_tr0;
static int      s_cs_set;
static unsigned s_cs;
static long     s_csn;
static uint64_t s_lastaddr;
static uint8_t  s_tmp[0x10000];

static OptDef const s_defs[] = {
    { "max", K_INT, &s_o.max, "instructions" },
    { "type", K_STR, &s_o.type, "keys given to the sub CPU INKEY" },
    { "stype", K_STR, &s_o.stype, "bytes received by the USART (\\r = CR, \\e = ESC)" },
    { "ram", K_INT, &s_o.ram,
      "RAM size in KB: above it the memory ignores writes (the boot RAM probe stops there)" },
    { "hot", K_INT, &s_o.hot, "the number of hot spots shown" },
    { "stop-idle", K_INT, &s_o.stop_idle,
      "stop after N INT 16h key polls in a row with no key to give (the DOS is at its prompt)" },
    { "dw", K_STR, &s_o.dw,
      "a DriveWire server on the USART with this disk image (the shim: REM FM11=... WIRE in CONFIG.SYS)" },
    { "dwsave", K_STR, &s_o.dwsave, "write the DriveWire disk image (with the writes) to this file at the end" },
    { "dwfault", K_INT, &s_o.dwfault,
      "the first N DriveWire reads answer with a wrong status (the retry test)" },
    { "dwdrop", K_INT, &s_o.dwdrop,
      "the answer to the N-th DriveWire read request loses one byte (the retry test)" },
    { "dwdropn", K_INT, &s_o.dwdropn, "with --dwdrop: so many read answers in a row lose a byte" },
    { "dwreqdrop", K_INT, &s_o.dwreqdrop,
      "the N-th DriveWire read request loses a byte on its way to the server" },
    { "type-after-dwbad", K_INT, &s_o.type_after_dwbad,
      "--type keys are given only after so many bad DriveWire sums (the answer to a critical error)" },
    { "dwnocrc", K_FLAG, &s_o.dwnocrc,
      "like drivewire.exe (C host): a READEX with a wrong sum is answered 0, not E$CRC" },
    { "save", K_STR, &s_o.save, "write the disk image (with the writes) to this file at the end" },
    { "dump", K_DUMP, NULL, "ADDR:LEN physical memory to show at the end" },
    { "trace-at", K_NUM, &s_o.trace_at,
      "physical address: from its first execution print --trace-n instructions with registers" },
    { "trace-n", K_INT, &s_o.trace_n, "" },
    { "ref", K_FLAG, &s_o.ref,
      "no shim: simdos implements the BIOS interrupts (a reference); the MS-DOS boot sector is started directly" },
    { "cslog", K_INT, &s_o.cslog, "log the first N changes of CS" },
    { "csto", K_NUM, &s_o.csto, "with --cslog: only the changes to this CS" },
    { "brk", K_NUM, &s_o.brk, "physical address: dump registers/stack the first time it is executed" },
    { "brk-words", K_INT, &s_o.brk_words, "" },
    { "brk-n", K_INT, &s_o.brk_n, "the Nth execution of --brk" },
    { "catch", K_FLAG, &s_o.zcatch, "stop at the first instruction executed in zeroed memory" },
    { "catch-from", K_NUM, &s_o.catch_from, "physical address from which --catch works" },
    { "stack", K_INT, &s_o.stack, "with --log: show N stack words at each INT" },
    { "ips", K_INT, &s_o.ips, "with --log: show the last N instruction addresses at each INT" },
    { "log", K_FLAG, &s_o.log, "log the INTs (not INT 10h/1Ah, not INT 13h reads)" },
};

#define NDEFS   ((int)(sizeof s_defs / sizeof s_defs[0]))

static void die(char const* fmt, ...)
{
    va_list ap;

    va_start(ap, fmt);
    fprintf(stderr, "simdos: ");
    vfprintf(stderr, fmt, ap);
    fprintf(stderr, "\n");
    va_end(ap);
    exit(1);
}

static void fail(uc_engine* uc, char const* fmt, ...)
{
    va_list ap;

    va_start(ap, fmt);
    vsprintf(s_err, fmt, ap);
    va_end(ap);
    if (!s_inhook)
        die("%s", s_err);
    s_failed = 1;
    uc_emu_stop(uc);
    longjmp(s_jmp, 1);
}

static void chk(uc_err e)
{
    if (e != UC_ERR_OK)
        die("unicorn: %s", uc_strerror(e));
}

static void buf_add(Buf* b, void const* p, size_t n)
{
    if (b->n + n > b->cap) {
        b->cap = (b->n + n) * 2 + 256;
        b->p = (uint8_t*)realloc(b->p, b->cap);
        if (!b->p)
            die("no memory");
    }
    if (n)
        memcpy(b->p + b->n, p, n);
    b->n += n;
}

static void buf_ch(Buf* b, int c)
{
    uint8_t v = (uint8_t)c;

    buf_add(b, &v, 1);
}

static int buf_any(Buf const* b)
{
    return b->head < b->n;
}

static int buf_pop(Buf* b)
{
    return b->p[b->head++];
}

static void buf_load(Buf* b, char const* path)
{
    FILE* fp = fopen(path, "rb");
    size_t n;

    if (!fp)
        die("cannot open %s", path);
    while ((n = fread(s_tmp, 1, sizeof s_tmp, fp)) > 0)
        buf_add(b, s_tmp, n);
    fclose(fp);
}

static void buf_save(Buf const* b, char const* path)
{
    FILE* fp = fopen(path, "wb");

    if (!fp)
        die("cannot write %s", path);
    fwrite(b->p, 1, b->n, fp);
    fclose(fp);
}

static uint8_t const* img_get(Buf const* b, long off, long size, long* n)
{
    *n = 0;
    if (off < 0 || (size_t)off >= b->n)
        return b->p;
    *n = (size_t)(off + size) > b->n ? (long)(b->n - off) : size;
    return b->p + off;
}

static void img_put(Buf* b, long off, uint8_t const* p, long size)
{
    static uint8_t const s_zero[256];

    if (off < 0)
        return;
    while (b->n < (size_t)(off + size))
        buf_add(b, s_zero, (size_t)(off + size) - b->n > 256 ? 256 : (size_t)(off + size) - b->n);
    memcpy(b->p + off, p, size);
}

static unsigned reg(uc_engine* uc, int id)
{
    uint16_t v = 0;

    chk(uc_reg_read(uc, id, &v));
    return v;
}

static void setreg(uc_engine* uc, int id, unsigned val)
{
    uint16_t v = (uint16_t)val;

    chk(uc_reg_write(uc, id, &v));
}

static void rd(uc_engine* uc, long addr, void* p, long n)
{
    uc_err e = uc_mem_read(uc, addr, p, n);

    if (e != UC_ERR_OK)
        fail(uc, "%s", uc_strerror(e));
}

static void wr(uc_engine* uc, long addr, void const* p, long n)
{
    uc_err e = uc_mem_write(uc, addr, p, n);

    if (e != UC_ERR_OK)
        fail(uc, "%s", uc_strerror(e));
}

static unsigned rd8(uc_engine* uc, long addr)
{
    uint8_t v;

    rd(uc, addr, &v, 1);
    return v;
}

static unsigned rd16(uc_engine* uc, long addr)
{
    uint8_t v[2];

    rd(uc, addr, v, 2);
    return v[0] | (v[1] << 8);
}

static void wr16(uc_engine* uc, long addr, unsigned val)
{
    uint8_t v[2];

    v[0] = (uint8_t)val;
    v[1] = (uint8_t)(val >> 8);
    wr(uc, addr, v, 2);
}

static void puthex(uc_engine* uc, long addr, long n)
{
    long i;

    rd(uc, addr, s_tmp, n);
    for (i = 0; i < n; i++)
        printf("%02x", s_tmp[i]);
}

static void dw_lsn(Dw* d, int kind, long lsn)
{
    if (d->nlsn < LSN_MAX) {
        d->lsnk[d->nlsn] = (char)kind;
        d->lsn[d->nlsn++] = lsn;
    }
}

static unsigned dw_sum(uint8_t const* p)
{
    unsigned s = 0;
    int i;

    for (i = 0; i < 256; i++)
        s += p[i];
    return s & 0xFFFF;
}

static void dw_feed(Dw* d, unsigned b, Buf* out)
{
    unsigned op;
    long lsn, n;
    uint8_t const* p;

    if (d->skip) {
        if (--d->skip == 0)
            return;
    }
    if (d->n == 0 && (b == 0xD2 || b == 0xF2)) {
        if (++d->nrq == d->reqdrop)
            d->skip = 2;
    }
    d->buf[d->n++] = (uint8_t)b;
    op = d->buf[0];
    lsn = ((long)d->buf[2] << 16) | (d->buf[3] << 8) | d->buf[4];
    if (op == 0xD2 || op == 0xF2) {
        if (d->n == 5) {
            int lose;

            dw_lsn(d, 'R', lsn);
            memset(d->data, 0, 256);
            p = img_get(&d->img, lsn * 256, 256, &n);
            memcpy(d->data, p, n);
            d->nreq++;
            lose = d->drop && d->drop <= d->nreq && d->nreq < d->drop + d->dropn;
            if (lose) {
                buf_add(out, d->data, 100);
                buf_add(out, d->data + 101, 155);
            } else {
                buf_add(out, d->data, 256);
            }
            if (op == 0xF2)
                d->retries++;
        } else if (d->n == 7) {
            int ok = (unsigned)((d->buf[5] << 8) | d->buf[6]) == dw_sum(d->data) && d->fault == 0;

            if (d->fault)
                d->fault--;
            buf_ch(out, ok || d->nocrc ? 0 : 0xF3);
            if (ok)
                d->reads++;
            else
                d->bad++;
            d->n = 0;
        }
    } else if (op == 0x57 || op == 0x77) {
        if (d->n == 5 + 256 + 2) {
            dw_lsn(d, 'W', lsn);
            if ((unsigned)((d->buf[261] << 8) | d->buf[262]) != dw_sum(d->buf + 5)) {
                buf_ch(out, 0xF3);
                d->bad++;
            } else {
                img_put(&d->img, lsn * 256, d->buf + 5, 256);
                buf_ch(out, 0);
                d->writes++;
            }
            d->n = 0;
        }
    } else {
        if (d->nlog < DWLOG_MAX)
            d->log[d->nlog++] = (int)op;
        d->n = 0;
    }
}

static long sector_offset(Hw const* h, long* size)
{
    long g = h->fd[1] * 2L + (h->fd[4] & 1);
    long sec = h->fd[2];

    if (g == 0) {
        *size = 128;
        return (sec - 1) * 128;
    }
    *size = 256;
    return BOOTTRK + ((g - 1) * 26 + sec - 1) * 256;
}

static void fdc_cmd(uc_engine* uc, Hw* h, unsigned cmd)
{
    long off, size, n;
    long phys = ((long)h->dma_bank << 16) | h->dma_addr;
    uint8_t const* p;

    if ((cmd & 0xF0) == 0x00) {
        h->fd[1] = 0;
    } else if ((cmd & 0xF0) == 0x10) {
        h->fd[1] = h->fd[3];
    } else if ((cmd & 0xC0) == 0x80 && (cmd & 0x20) == 0) {
        off = sector_offset(h, &size);
        if ((h->dma_mode & 0x0C) != 0x04)
            fail(uc, "DMA mode for a read: %02x", h->dma_mode);
        p = img_get(&h->img, off, size, &n);
        wr(uc, phys, p, n);
        h->reads++;
    } else if ((cmd & 0xE0) == 0xA0) {
        off = sector_offset(h, &size);
        if ((h->dma_mode & 0x0C) != 0x08)
            fail(uc, "DMA mode for a write: %02x", h->dma_mode);
        rd(uc, phys, s_tmp, size);
        img_put(&h->img, off, s_tmp, size);
        h->writes++;
    }
    h->fd[0] = 0;
}

static void sub_run(uc_engine* uc, Hw* h)
{
    uint8_t* s = h->shram;
    unsigned i;

    switch (s[2]) {
    case 0x03:
        for (i = 0; i < s[3]; i++) {
            if (4 + i >= sizeof h->shram)
                fail(uc, "the sub CPU PUT is longer than the shared RAM");
            buf_ch(&h->screen, s[4 + i]);
        }
        break;
    case 0x02:
        buf_add(&h->screen, "<CLS>", 5);
        break;
    case 0x29:
        if (buf_any(&h->keys) && s_dw.on && s_dw.bad < h->keys_after_bad) {
            h->keys_wait = 20;
        } else if (buf_any(&h->keys) && h->keys_wait) {
            h->keys_wait--;
        } else if (buf_any(&h->keys)) {
            s[3] = (uint8_t)buf_pop(&h->keys);
            s[4] = 1;
        } else {
            s[3] = 0;
            s[4] = 0;
        }
        break;
    default:
        break;
    }
}

static unsigned hw_inb(Hw* h, unsigned port)
{
    if (port >= 0xFD30 && port <= 0xFD35)
        return port != 0xFD30 ? h->fd[port - 0xFD30] : 0;
    if (port == 0xFD05)
        return h->halted ? 0x80 : 0;
    if (port >= 0xFD18 && port <= 0xFD1F)
        return 0;
    if (port >= 0xFC80 && port <= 0xFCFF)
        return h->shram[port - 0xFC80];
    if (port == 0xFD07)
        return 0x01 | (buf_any(&h->srx) ? 2 : 0) | (s_dw.on ? 0x80 : 0);
    if (port == 0xFD06 && buf_any(&h->srx))
        return buf_pop(&h->srx);
    return port >= 0xFD00 ? 0xFF : 0;
}

static void hw_outb(uc_engine* uc, Hw* h, unsigned port, unsigned v)
{
    if (port == 0x1C) {
        h->dma_flip = 0;
    } else if (port == 0x12) {
        h->dma_addr = h->dma_flip == 0 ? ((h->dma_addr & 0xFF00) | v) : ((h->dma_addr & 0xFF) | (v << 8));
        h->dma_flip ^= 1;
    } else if (port == 0x13) {
        h->dma_count = h->dma_flip == 0 ? ((h->dma_count & 0xFF00) | v) : ((h->dma_count & 0xFF) | (v << 8));
        h->dma_flip ^= 1;
    } else if (port == 0x21) {
        h->dma_bank = v;
    } else if (port == 0x1B) {
        h->dma_mode = v;
    } else if (port == 0xFD30) {
        fdc_cmd(uc, h, v);
    } else if (port >= 0xFD31 && port <= 0xFD35) {
        h->fd[port - 0xFD30] = v;
    } else if (port == 0xFD05) {
        if (v & 0x80) {
            h->halted = 1;
        } else if (h->halted) {
            h->halted = 0;
            sub_run(uc, h);
        }
    } else if (port >= 0xFC80 && port <= 0xFCFF) {
        h->shram[port - 0xFC80] = (uint8_t)v;
    } else if (port == 0xFD06) {
        if (s_dw.on)
            dw_feed(&s_dw, v, &h->srx);
        else
            buf_ch(&h->serial, v);
    }
}

static void refdisk(uc_engine* uc, unsigned ah, unsigned al, unsigned cx, unsigned dx)
{
    long cyl = (cx >> 8) | ((cx & 0xC0) << 2);
    long lba = (cyl * 2 + (dx >> 8)) * 13 + (cx & 63) - 1;
    long buf = reg(uc, UC_X86_REG_ES) * 16L + reg(uc, UC_X86_REG_BX);
    long o, n;
    unsigned i;
    uint8_t const* p;

    for (i = 0; i < al; i++) {
        o = lba + i == 0 ? 0 : BOOTTRK + (lba + i - 1) * 512;
        if (ah == 2) {
            p = img_get(&s_hw.img, o, 512, &n);
            wr(uc, buf + 512L * i, p, n);
        } else {
            rd(uc, buf + 512L * i, s_tmp, 512);
            img_put(&s_hw.img, o, s_tmp, 512);
        }
    }
    s_hw.reads += al;
}

static void refbios(uc_engine* uc, unsigned n)
{
    unsigned ax = reg(uc, UC_X86_REG_AX);
    unsigned ah = ax >> 8;
    unsigned al = ax & 255;
    unsigned fl, cx, dx;
    unsigned cf = 0;

    if (s_o.log) {
        long st = reg(uc, UC_X86_REG_SS) * 16L + reg(uc, UC_X86_REG_SP);

        printf("REF INT %02X AX=%04X BX=%04X CX=%04X DX=%04X ES=%04X from %04X:%04X\n", n, ax,
               reg(uc, UC_X86_REG_BX), reg(uc, UC_X86_REG_CX), reg(uc, UC_X86_REG_DX), reg(uc, UC_X86_REG_ES),
               rd16(uc, st + 2), rd16(uc, st));
    }
    fl = reg(uc, UC_X86_REG_FLAGS);
    switch (n) {
    case 0x13:
        dx = reg(uc, UC_X86_REG_DX);
        cx = reg(uc, UC_X86_REG_CX);
        if (ah == 2 || ah == 3) {
            if ((dx & 255) >= 2) {
                ah = 1;
                cf = 1;
            } else {
                refdisk(uc, ah, al, cx, dx);
                ah = 0;
            }
        } else if (ah == 8) {
            if ((dx & 255) >= 2) {
                ah = 1;
                cf = 1;
            } else {
                setreg(uc, UC_X86_REG_CX, (76 << 8) | 13);
                setreg(uc, UC_X86_REG_DX, 0x0102);
                setreg(uc, UC_X86_REG_BX, (reg(uc, UC_X86_REG_BX) & 0xFF00) | 4);
                setreg(uc, UC_X86_REG_ES, 0xF000);
                setreg(uc, UC_X86_REG_DI, 0x400);
                ah = 0;
            }
        } else if (ah == 0x15) {
            ah = (dx & 255) < 2 ? 1 : 0;
        } else if (ah == 0 || ah == 4 || ah == 0x16) {
            ah = 0;
        } else {
            ah = 1;
            cf = 1;
        }
        setreg(uc, UC_X86_REG_AX, (ah << 8) | (reg(uc, UC_X86_REG_AX) & 255));
        break;
    case 0x10:
        if (ah == 0x0E)
            buf_ch(&s_hw.screen, al);
        break;
    case 0x11:
        setreg(uc, UC_X86_REG_AX, 0x41);
        break;
    case 0x12:
        setreg(uc, UC_X86_REG_AX, 448);
        break;
    case 0x14:
        setreg(uc, UC_X86_REG_AX, 0x8000 | al);
        break;
    case 0x15:
        if (ah == 0xC0) {
            setreg(uc, UC_X86_REG_ES, 0xF000);
            setreg(uc, UC_X86_REG_BX, 0x500);
            setreg(uc, UC_X86_REG_AX, al);
        } else {
            setreg(uc, UC_X86_REG_AX, 0x8600 | al);
            cf = 1;
        }
        break;
    case 0x16:
        if (ah == 1 || ah == 0x11) {
            setreg(uc, UC_X86_REG_AX, 0);
            fl |= 0x40;
        } else {
            setreg(uc, UC_X86_REG_AX, buf_any(&s_hw.keys) ? buf_pop(&s_hw.keys) : 0);
        }
        break;
    case 0x17:
        setreg(uc, UC_X86_REG_AX, 0x0100 | al);
        break;
    case 0x1A:
        if (ah == 0) {
            s_ticks++;
            setreg(uc, UC_X86_REG_CX, 0);
            setreg(uc, UC_X86_REG_DX, s_ticks & 0xFFFF);
            setreg(uc, UC_X86_REG_AX, 0);
        } else if (ah != 1) {
            setreg(uc, UC_X86_REG_CX, 0);
            setreg(uc, UC_X86_REG_DX, 0);
            cf = 1;
        }
        break;
    default:
        break;
    }
    setreg(uc, UC_X86_REG_FLAGS, (fl & ~1u) | cf);
}

static void put_last(char const* label, long n)
{
    unsigned long have = s_lastn < LAST_MAX ? s_lastn : LAST_MAX;
    unsigned long i;

    if (n < 0 || (unsigned long)n > have)
        n = (long)have;
    printf("%s ", label);
    for (i = s_lastn - n; i < s_lastn; i++)
        printf("%s%05lX", i == s_lastn - n ? "" : " ", (unsigned long)s_last[i % LAST_MAX]);
    printf("\n");
}

static void put_stack(uc_engine* uc, char const* label, long n)
{
    unsigned sp = reg(uc, UC_X86_REG_SP);
    long base = reg(uc, UC_X86_REG_SS) * 16L;
    long i;

    printf("%s ", label);
    for (i = 0; i < n; i++)
        printf("%s%04X", i ? " " : "", rd16(uc, base + ((sp + 2 * i) & 0xFFFF)));
    printf("\n");
}

static void intr(uc_engine* uc, unsigned intno)
{
    unsigned ax, sp, fl, cs, ip;
    long base;
    uint8_t vec[4];

    if (intno == 0x21) {
        ax = reg(uc, UC_X86_REG_AX);
        if ((ax >> 8) == 0x40 && reg(uc, UC_X86_REG_BX) == 2) {
            unsigned cx = reg(uc, UC_X86_REG_CX);

            rd(uc, reg(uc, UC_X86_REG_DS) * 16L + reg(uc, UC_X86_REG_DX), s_tmp, cx);
            buf_add(&s_hw.err2, s_tmp, cx);
        } else if ((ax >> 8) == 0x4C) {
            char t[32];

            sprintf(t, "<exit %u>", ax & 0xFF);
            buf_add(&s_hw.err2, t, strlen(t));
        }
    }
    ax = reg(uc, UC_X86_REG_AX) >> 8;
    if (s_o.stop_idle && intno == 0x16 && (ax == 0 || ax == 1 || ax == 0x10 || ax == 0x11) && !buf_any(&s_hw.keys)) {
        if (++s_idle >= s_o.stop_idle)
            uc_emu_stop(uc);
    } else if (intno != 0x16) {
        s_idle = 0;
    }
    if (s_o.ref && intno >= 0xB0 && intno <= 0xBA) {
        refbios(uc, intno - 0xA0);
        ip = reg(uc, UC_X86_REG_IP);
        if (rd8(uc, reg(uc, UC_X86_REG_CS) * 16L + ip) == 0xCD)
            setreg(uc, UC_X86_REG_IP, ip + 2);
        return;
    }
    if (s_o.log && intno != 0x10 && intno != 0x1A && !(intno == 0x13 && ax == 2)) {
        printf("INT %02X AX=%04X BX=%04X CX=%04X DX=%04X from %04X:%04X\n", intno, reg(uc, UC_X86_REG_AX),
               reg(uc, UC_X86_REG_BX), reg(uc, UC_X86_REG_CX), reg(uc, UC_X86_REG_DX), reg(uc, UC_X86_REG_CS),
               reg(uc, UC_X86_REG_IP));
        if (s_o.stack)
            put_stack(uc, "   stack:", s_o.stack);
        if (s_o.ips)
            put_last("   prev IPs:", s_o.ips);
    }
    sp = reg(uc, UC_X86_REG_SP);
    fl = reg(uc, UC_X86_REG_FLAGS);
    cs = reg(uc, UC_X86_REG_CS);
    ip = reg(uc, UC_X86_REG_IP);
    if (intno != 0 && rd8(uc, cs * 16L + ip) == 0xCD && rd8(uc, cs * 16L + ip + 1) == intno)
        ip += 2;
    base = reg(uc, UC_X86_REG_SS) * 16L;
    sp = (sp - 2) & 0xFFFF;
    wr16(uc, base + sp, fl);
    sp = (sp - 2) & 0xFFFF;
    wr16(uc, base + sp, cs);
    sp = (sp - 2) & 0xFFFF;
    wr16(uc, base + sp, ip);
    setreg(uc, UC_X86_REG_SP, sp);
    rd(uc, intno * 4L, vec, 4);
    setreg(uc, UC_X86_REG_IP, vec[0] | (vec[1] << 8));
    setreg(uc, UC_X86_REG_CS, vec[2] | (vec[3] << 8));
    setreg(uc, UC_X86_REG_FLAGS, fl & ~0x300u);
}

static void code(uc_engine* uc, uint64_t addr)
{
    unsigned long a = (unsigned long)addr;

    if (addr < HOT_MAX) {
        if (s_hot[addr]++ == 0)
            s_first[addr] = ++s_seq;
    }
    s_last[s_lastn++ % LAST_MAX] = addr;
    if (s_o.brk && addr == (uint64_t)s_o.brk && !s_brk_done) {
        if (++s_brkc < s_o.brk_n)
            return;
        s_brk_done = 1;
        printf("BREAK at %05lX  AX=%04X BX=%04X CX=%04X DX=%04X SI=%04X DI=%04X BP=%04X DS=%04X ES=%04X"
               " SS:SP=%04X:%04X\n", a, reg(uc, UC_X86_REG_AX), reg(uc, UC_X86_REG_BX), reg(uc, UC_X86_REG_CX),
               reg(uc, UC_X86_REG_DX), reg(uc, UC_X86_REG_SI), reg(uc, UC_X86_REG_DI), reg(uc, UC_X86_REG_BP),
               reg(uc, UC_X86_REG_DS), reg(uc, UC_X86_REG_ES), reg(uc, UC_X86_REG_SS), reg(uc, UC_X86_REG_SP));
        put_stack(uc, "  stack:", s_o.brk_words);
        put_last("  prev IPs:", 40);
    }
    if (s_trace > 0) {
        s_trace--;
        printf("  %05lX SP=%04X AX=%04X BX=%04X CX=%04X DX=%04X SI=%04X DI=%04X op=", a, reg(uc, UC_X86_REG_SP),
               reg(uc, UC_X86_REG_AX), reg(uc, UC_X86_REG_BX), reg(uc, UC_X86_REG_CX), reg(uc, UC_X86_REG_DX),
               reg(uc, UC_X86_REG_SI), reg(uc, UC_X86_REG_DI));
        puthex(uc, (long)addr, 3);
        printf("\n");
    }
    if (s_o.trace_at && addr == (uint64_t)s_o.trace_at && !s_tr0) {
        s_tr0 = 1;
        s_trace = s_o.trace_n;
    }
    if (s_o.cslog) {
        unsigned csv = reg(uc, UC_X86_REG_CS);

        if (!s_cs_set || csv != s_cs) {
            if (s_cs_set && s_csn < s_o.cslog && (!s_o.csto || csv == (unsigned)s_o.csto)) {
                s_csn++;
                printf("CS %04X -> %04X at %05lX (IP %04X) prev instr at %05lX bytes ", s_cs, csv, a,
                       reg(uc, UC_X86_REG_IP), (unsigned long)s_lastaddr);
                puthex(uc, (long)s_lastaddr, 5);
                printf("  SP=%04X\n", reg(uc, UC_X86_REG_SP));
            }
            s_cs = csv;
            s_cs_set = 1;
        }
        s_lastaddr = addr;
    }
    if (s_o.zcatch && addr >= (uint64_t)s_o.catch_from && rd16(uc, (long)addr) == 0) {
        printf("executing zeros at %05lX\n", a);
        uc_emu_stop(uc);
    }
}

static void on_intr(uc_engine* uc, uint32_t intno, void* user)
{
    (void)user;
    s_inhook = 1;
    if (!setjmp(s_jmp))
        intr(uc, intno);
    s_inhook = 0;
}

static void on_code(uc_engine* uc, uint64_t addr, uint32_t size, void* user)
{
    (void)size;
    (void)user;
    s_inhook = 1;
    if (!setjmp(s_jmp))
        code(uc, addr);
    s_inhook = 0;
}

static uint32_t on_in(uc_engine* uc, uint32_t port, int size, void* user)
{
    (void)uc;
    (void)size;
    (void)user;
    return hw_inb(&s_hw, port);
}

static void on_out(uc_engine* uc, uint32_t port, int size, uint32_t value, void* user)
{
    (void)size;
    (void)user;
    s_inhook = 1;
    if (!setjmp(s_jmp))
        hw_outb(uc, &s_hw, port, value & 0xFF);
    s_inhook = 0;
}

static bool on_prot(uc_engine* uc, uc_mem_type type, uint64_t addr, int size, int64_t value, void* user)
{
    (void)uc;
    (void)type;
    (void)addr;
    (void)size;
    (void)value;
    (void)user;
    return true;
}

static int hexval(int c)
{
    if (c >= '0' && c <= '9')
        return c - '0';
    if (c >= 'a' && c <= 'f')
        return c - 'a' + 10;
    if (c >= 'A' && c <= 'F')
        return c - 'A' + 10;
    return -1;
}

static void set_keys(Buf* b, char const* s)
{
    static char const s_from[] = "\\'\"abfnrtv";
    static char const s_to[] = "\\'\"\a\b\f\n\r\t\v";
    char const* q;
    int v, i;

    while (*s) {
        if (*s != '\\' || !s[1]) {
            buf_ch(b, *s++);
            continue;
        }
        s++;
        q = strchr(s_from, *s);
        if (q) {
            buf_ch(b, s_to[q - s_from]);
            s++;
        } else if (*s >= '0' && *s <= '7') {
            for (v = 0, i = 0; i < 3 && *s >= '0' && *s <= '7'; i++)
                v = v * 8 + *s++ - '0';
            buf_ch(b, v);
        } else if (*s == 'x' || *s == 'u') {
            int digits = *s++ == 'x' ? 2 : 4;

            for (v = 0, i = 0; i < digits && hexval(*s) >= 0; i++)
                v = v * 16 + hexval(*s++);
            buf_ch(b, v);
        } else {
            buf_ch(b, '\\');
            buf_ch(b, *s++);
        }
    }
}

static void set_srx(Buf* b, char const* s)
{
    while (*s) {
        if (s[0] == '\\' && s[1] == 'r') {
            buf_ch(b, '\r');
            s += 2;
        } else if (s[0] == '\\' && s[1] == 'e') {
            buf_ch(b, 0x1B);
            s += 2;
        } else {
            buf_ch(b, *s++);
        }
    }
}

static void put_repr(char const* label, Buf const* b, size_t tail)
{
    size_t i0 = b->n > tail ? b->n - tail : 0;
    size_t i;
    int sq = 0, dq = 0;
    unsigned c, q;

    for (i = i0; i < b->n; i++) {
        sq |= b->p[i] == '\'';
        dq |= b->p[i] == '"';
    }
    q = sq && !dq ? '"' : '\'';
    printf("%s%c", label, q);
    for (i = i0; i < b->n; i++) {
        c = b->p[i];
        if (c == q || c == '\\') {
            printf("\\%c", c);
        } else if (c == '\t') {
            printf("\\t");
        } else if (c == '\n') {
            printf("\\n");
        } else if (c == '\r') {
            printf("\\r");
        } else if (c < 0x20 || c == 0x7F || (c >= 0x80 && c <= 0xA0) || c == 0xAD) {
            printf("\\x%02x", c);
        } else if (c < 0x80) {
            putchar(c);
        } else {
            putchar(0xC0 | (c >> 6));
            putchar(0x80 | (c & 0x3F));
        }
    }
    printf("%c\n", q);
}

static void put_hot(long n)
{
    long i, k, best;

    printf("hot spots : ");
    for (k = 0; k < n; k++) {
        best = -1;
        for (i = 0; i < HOT_MAX; i++) {
            if (s_hot[i] && (best < 0 || s_hot[i] > s_hot[best] ||
                             (s_hot[i] == s_hot[best] && s_first[i] < s_first[best])))
                best = i;
        }
        if (best < 0)
            break;
        printf("%s%05lX:%lu", k ? " " : "", (unsigned long)best, (unsigned long)s_hot[best]);
        s_hot[best] = 0;
    }
    printf("\n");
}

static void usage(FILE* fp)
{
    int i;

    fprintf(fp, "usage: simdos IMAGE.2hd [options]\n");
    for (i = 0; i < NDEFS; i++) {
        OptDef const* d = &s_defs[i];
        char const* arg = d->kind == K_FLAG ? "" : d->kind == K_STR ? " TEXT" : d->kind == K_DUMP ? " ADDR:LEN" : " N";

        fprintf(fp, "  --%s%s\n        %s\n", d->name, arg, d->help);
    }
}

static long num(char const* name, char const* s, int base)
{
    char* e;
    long v = strtol(s, &e, base);

    if (e == s || *e) {
        fprintf(stderr, "simdos: --%s: invalid value '%s'\n", name, s);
        exit(2);
    }
    return v;
}

static void parse(int argc, char** argv)
{
    int i, k;

    s_o.max = 30000000;
    s_o.type = "";
    s_o.stype = "";
    s_o.hot = 12;
    s_o.dw = "";
    s_o.dwsave = "";
    s_o.dwdropn = 1;
    s_o.save = "";
    s_o.trace_n = 60;
    s_o.brk_words = 32;
    s_o.brk_n = 1;
    s_o.catch_from = 0x800;
    for (i = 1; i < argc; i++) {
        char const* a = argv[i];
        char const* v;
        OptDef const* d = NULL;
        size_t n;

        if (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0) {
            usage(stdout);
            exit(0);
        }
        if (a[0] != '-' || a[1] != '-') {
            if (s_o.image) {
                usage(stderr);
                exit(2);
            }
            s_o.image = a;
            continue;
        }
        a += 2;
        v = strchr(a, '=');
        n = v ? (size_t)(v - a) : strlen(a);
        for (k = 0; k < NDEFS; k++) {
            if (strlen(s_defs[k].name) == n && memcmp(s_defs[k].name, a, n) == 0)
                d = &s_defs[k];
        }
        if (!d) {
            fprintf(stderr, "simdos: unknown option --%s\n", a);
            exit(2);
        }
        if (d->kind == K_FLAG) {
            *(int*)d->p = 1;
            continue;
        }
        if (v) {
            v++;
        } else if (++i < argc) {
            v = argv[i];
        } else {
            fprintf(stderr, "simdos: --%s needs a value\n", d->name);
            exit(2);
        }
        switch (d->kind) {
        case K_INT:
            *(long*)d->p = num(d->name, v, 10);
            break;
        case K_NUM:
            *(long*)d->p = num(d->name, v, 0);
            break;
        case K_STR:
            *(char const**)d->p = v;
            break;
        default:
            if (s_o.ndump >= DUMP_MAX)
                die("too many --dump");
            s_o.dump[s_o.ndump++] = v;
            break;
        }
    }
    if (!s_o.image) {
        usage(stderr);
        exit(2);
    }
}

static void ref_setup(uc_engine* uc)
{
    static uint8_t const s_ints[] = { 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x1A };
    static uint8_t const s_dpt[] = { 0xDF, 2, 0x25, 2, 13, 0x2A, 0xFF, 0x50, 0xF6, 0x0F, 8 };
    static uint8_t const s_cfg[] = { 8, 0, 0xFF, 0, 0, 0, 0, 0, 0, 0 };
    uint8_t stub[5];
    size_t i;
    long n;
    uint8_t const* p = img_get(&s_hw.img, 512, 512, &n);

    chk(uc_mem_write(uc, 0x7C00, p, n));
    for (i = 0; i < sizeof s_ints; i++) {
        unsigned k = s_ints[i];

        stub[0] = 0xCD;
        stub[1] = (uint8_t)(0xA0 + k);
        stub[2] = 0xCA;
        stub[3] = 0x02;
        stub[4] = 0x00;
        chk(uc_mem_write(uc, 0xF0000 + k * 8, stub, 5));
        wr16(uc, k * 4, k * 8);
        wr16(uc, k * 4 + 2, 0xF000);
    }
    wr16(uc, 0x1E * 4, 0x400);
    wr16(uc, 0x1E * 4 + 2, 0xF000);
    chk(uc_mem_write(uc, 0xF0400, s_dpt, sizeof s_dpt));
    chk(uc_mem_write(uc, 0xF0500, s_cfg, sizeof s_cfg));
    setreg(uc, UC_X86_REG_CS, 0);
    setreg(uc, UC_X86_REG_DS, 0);
    setreg(uc, UC_X86_REG_ES, 0);
    setreg(uc, UC_X86_REG_SS, 0);
    setreg(uc, UC_X86_REG_SP, 0x1000);
    setreg(uc, UC_X86_REG_DX, 0);
}

static void report(uc_engine* uc, uc_err e)
{
    int i;

    printf("stopped at %04X:%04X  ", reg(uc, UC_X86_REG_CS), reg(uc, UC_X86_REG_IP));
    if (s_failed)
        printf("error: %s", s_err);
    else if (e != UC_ERR_OK)
        printf("error: %s", uc_strerror(e));
    printf("\n");
    printf("FDC reads %ld writes %ld\n", s_hw.reads, s_hw.writes);
    put_repr("sub screen: ", &s_hw.screen, 300);
    put_repr("serial    : ", &s_hw.serial, 300);
    put_repr("stderr    : ", &s_hw.err2, 600);
    put_last("last IPs  :", -1);
    for (i = 0; i < s_o.ndump; i++) {
        char* q;
        long ad = strtol(s_o.dump[i], &q, 0);
        long ln = *q == ':' ? strtol(q + 1, &q, 0) : -1;

        if (ln < 0 || *q)
            die("--dump %s: ADDR:LEN", s_o.dump[i]);
        printf("mem %05lX: ", (unsigned long)ad);
        while (ln > 0) {
            long n = ln > (long)sizeof s_tmp ? (long)sizeof s_tmp : ln;

            puthex(uc, ad, n);
            ad += n;
            ln -= n;
        }
        printf("\n");
    }
    if (s_dw.on) {
        printf("DriveWire : reads %ld writes %ld rereads %ld bad sums %ld unknown opcodes [", s_dw.reads,
               s_dw.writes, s_dw.retries, s_dw.bad);
        for (i = 0; i < s_dw.nlog; i++)
            printf("%s%d", i ? ", " : "", s_dw.log[i]);
        printf("] keys left %lu\n", (unsigned long)(s_hw.keys.n - s_hw.keys.head));
        printf("DriveWire requests: ");
        for (i = 0; i < s_dw.nlsn; i++)
            printf("%s%c%ld", i ? " " : "", s_dw.lsnk[i], s_dw.lsn[i]);
        printf("\n");
        if (*s_o.dwsave)
            buf_save(&s_dw.img, s_o.dwsave);
    }
    if (*s_o.save)
        buf_save(&s_hw.img, s_o.save);
    put_hot(s_o.hot);
}

int main(int argc, char** argv)
{
    uc_engine* uc;
    uc_hook h1, h2, h3, h4, h5;
    uc_err e;
    long n;
    uint8_t const* p;

    parse(argc, argv);
    buf_load(&s_hw.img, s_o.image);
    s_hw.fd[2] = 1;
    set_keys(&s_hw.keys, s_o.type);
    set_srx(&s_hw.srx, s_o.stype);
    if (*s_o.dw) {
        s_dw.on = 1;
        buf_load(&s_dw.img, s_o.dw);
        s_dw.fault = s_o.dwfault;
        s_dw.drop = s_o.dwdrop;
        s_dw.dropn = s_o.dwdropn;
        s_dw.nocrc = s_o.dwnocrc;
        s_dw.reqdrop = s_o.dwreqdrop;
        s_hw.keys_after_bad = s_o.type_after_dwbad;
    }
    chk(uc_open(UC_ARCH_X86, UC_MODE_16, &uc));
    chk(uc_mem_map(uc, 0, 0x100000, UC_PROT_ALL));
    if (s_o.ram) {
        chk(uc_mem_protect(uc, s_o.ram * 1024, 0x100000 - s_o.ram * 1024, UC_PROT_READ | UC_PROT_EXEC));
        chk(uc_hook_add(uc, &h5, UC_HOOK_MEM_WRITE_PROT, on_prot, NULL, 1, 0));
    }
    if (s_o.ref) {
        ref_setup(uc);
    } else {
        p = img_get(&s_hw.img, 0, 512, &n);
        chk(uc_mem_write(uc, 0x7C00, p, n));
        setreg(uc, UC_X86_REG_CS, 0x07C0);
        setreg(uc, UC_X86_REG_DS, 0);
        setreg(uc, UC_X86_REG_ES, 0);
        setreg(uc, UC_X86_REG_SS, 0);
        setreg(uc, UC_X86_REG_SP, 0x1000);
        setreg(uc, UC_X86_REG_AX, 0x7FFF);
        setreg(uc, UC_X86_REG_BX, 2);
        setreg(uc, UC_X86_REG_CX, 0xFFFF);
        setreg(uc, UC_X86_REG_DX, 0x12);
    }
    chk(uc_hook_add(uc, &h1, UC_HOOK_INTR, on_intr, NULL, 1, 0));
    chk(uc_hook_add(uc, &h2, UC_HOOK_INSN, on_in, NULL, 1, 0, UC_X86_INS_IN));
    chk(uc_hook_add(uc, &h3, UC_HOOK_INSN, on_out, NULL, 1, 0, UC_X86_INS_OUT));
    chk(uc_hook_add(uc, &h4, UC_HOOK_CODE, on_code, NULL, 1, 0));
    e = uc_emu_start(uc, 0x7C00, 0x1000000, 0, s_o.max);
    report(uc, e);
    return 0;
}
