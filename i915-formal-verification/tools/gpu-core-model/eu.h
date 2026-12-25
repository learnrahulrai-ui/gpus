/* Functional model of an Xe2/Xe3 EU thread, and of Xe-HPG (Arc A-series) with 32-byte registers. Executes decoded machine code. */
#pragma once
#include <math.h>
#include <fenv.h>
#include <stdint.h>
#include <string.h>
#include <stdarg.h>
#include <stdio.h>
#include <string>
#include <vector>
#include "compiler/gen/gen.h"
#include "util/half_float.h"
#include "haz.h"

typedef __int128 i128;
typedef unsigned __int128 u128;

static inline unsigned tsz(gen_reg_type t) { return 1u << (t & GEN_TYPE_SIZE_MASK); }
static inline bool tflt(gen_reg_type t) { return (t & GEN_TYPE_BASE_MASK) == GEN_TYPE_BASE_FLOAT; }
static inline bool tsint(gen_reg_type t) { return (t & GEN_TYPE_BASE_MASK) == GEN_TYPE_BASE_SINT; }

static double addodd(double A, double B, double z);
static double madodd(double a, double b, double c);
struct MemRegion { uint64_t base; std::vector<uint8_t> d; const char *name; bool ro; };

struct Val { bool flt; i128 i; double f; };

struct Eu {
   const intel_device_info *di;
   std::vector<gen_inst> p;
   uint8_t grf[256 * 64];
   uint8_t acc[16 * 64];
   i128 wide[16][32];
   uint8_t flag[16];
   uint8_t a0[64], s0[64];
   uint32_t cr0[4];
   uint32_t dispatch;
   unsigned width;
   std::vector<MemRegion> mem;
   std::vector<uint8_t> scratch, slm, ind; uint32_t ind_base = 0; /* ind: arguments and local ids, read through BTI 255 */
   std::string err;
   int err_ip = -1;
   int pc = 0;
   int pcip[32];
   bool trace = false;
   uint64_t steps = 0;
   bool ended = false;
   unsigned max_grf = 128;
   unsigned G = 64; /* bytes in a register */
   bool grf_init[256 * 64];
   Haz *hz = nullptr; std::vector<std::pair<int, uint8_t>> rd, wrt; bool rec = false;

   void fail(const char *fmt, ...) {
      if (!err.empty()) return;
      char b[512]; va_list a; va_start(a, fmt); vsnprintf(b, sizeof b, fmt, a); va_end(a);
      err = b; err_ip = pc;
   }
   void init(const intel_device_info *d, unsigned w, uint32_t disp) {
      di = d; width = w; dispatch = disp; G = d->ver >= 20 ? 64 : 32;
      for (unsigned i = 0; i < sizeof grf; i++) grf[i] = 0xa5 ^ (i * 7);
      memset(acc, 0x5a, sizeof acc); memset(wide, 0x33, sizeof wide);
      memset(flag, 0x96, sizeof flag); memset(a0, 0x77, sizeof a0); memset(s0, 0x77, sizeof s0); memset(cr0, 0, sizeof cr0);
      scratch.assign(4 << 20, 0xcd); slm.assign(1 << 16, 0);
      for (int i = 0; i < 32; i++) pcip[i] = 0;
      pc = 0; ended = false; err.clear(); steps = 0;
   }
   uint8_t *memptr(uint64_t a, unsigned n, bool wr) {
      for (auto &r : mem) if (a >= r.base && a + n <= r.base + r.d.size()) {
         if (wr && r.ro) { fail("store to read-only %s at 0x%llx", r.name, (unsigned long long)a); return nullptr; }
         return &r.d[a - r.base];
      }
      fail("%s outside of any buffer: address 0x%llx size %u", wr ? "store" : "load", (unsigned long long)a, n);
      return nullptr;
   }
   /* pointer into a register file */
   uint8_t *regptr(gen_file file, unsigned nr, unsigned off, unsigned n, bool w = false) {
      if (rec) { int ix = Haz::index(file, nr, off); if (ix >= 0) (w ? wrt : rd).push_back({ix, (uint8_t)n}); }
      if (file == GEN_GRF) {
         unsigned a = nr * G + off;
         if (a + n > max_grf * G) { fail("GRF access out of range r%u.%u", nr, off); return grf; }
         return grf + a;
      }
      unsigned k = nr & 0xf0, i = nr & 0xf;
      static uint8_t junk[4096];
      switch (k) {
      case GEN_ARF_NULL: return junk;
      case GEN_ARF_ACCUMULATOR: if (i * G + off + n > sizeof acc) { fail("acc out of range"); return junk; } return acc + i * G + off;
      case GEN_ARF_FLAG: if (i * 4 + off + n > sizeof flag) { fail("flag out of range"); return junk; } return flag + i * 4 + off;
      case GEN_ARF_ADDRESS: if (off + n > sizeof a0) { fail("a0 out of range"); return junk; } return a0 + off;
      case GEN_ARF_SCALAR: if (off + n > sizeof s0) { fail("s0 out of range"); return junk; } return s0 + off;
      case GEN_ARF_CONTROL: return (uint8_t *)cr0 + off;
      case 0x70: { static uint32_t sr[8]; sr[2] = sr[3] = dispatch; return (uint8_t *)sr + off; } /* sr0.2: lanes the thread was started with */
      case 0x40: { static uint32_t ce; ce = lanes_at(pc); return (uint8_t *)&ce + off; } /* ce0: lanes which are awake here */
      default: fail("ARF 0x%x not modelled", nr); return junk;
      }
   }
   static double hf2d(uint16_t h) { return _mesa_half_to_float(h); }

   Val decode(uint64_t raw, gen_reg_type t) {
      Val v = {}; unsigned b = tsz(t) * 8;
      if (tflt(t)) {
         v.flt = true;
         if (b == 16) v.f = hf2d(raw); else if (b == 32) { float f; uint32_t u = raw; memcpy(&f, &u, 4); v.f = f; } else memcpy(&v.f, &raw, 8);
         if (b == 32 && isnan(v.f)) v.f = NAN;
      } else if (tsint(t)) v.i = b == 64 ? (i128)(int64_t)raw : (i128)((int64_t)(raw << (64 - b)) >> (64 - b));
      else v.i = b == 64 ? (i128)raw : (i128)(raw & ((1ull << b) - 1));
      return v;
   }
   bool denorm_preserve(unsigned bits) { return cr0[0] & (bits == 16 ? (1u << 10) : bits == 32 ? (1u << 7) : (1u << 6)); }
   double flush(double x, unsigned bits) {
      if (denorm_preserve(bits) || x == 0 || isnan(x) || isinf(x)) return x;
      double lim = bits == 16 ? ldexp(1, -14) : bits == 32 ? ldexp(1, -126) : ldexp(1, -1022);
      return fabs(x) < lim ? copysign(0.0, x) : x;
   }

   uint64_t raw(const gen_operand &o, unsigned ch, const gen_inst &I, int si) {
      gen_reg_type t = o.type;
      if (o.file == GEN_IMM) {
         /* IGC HWConformity.cpp: "HW reads a bfe src2 imm16 as (imm16 << 16 | imm16)", "DP4A only supports a 16-bit immediate in src0" */
         if (si == 2 && I.opcode == GEN_OP_BFE && tsz(t) == 2) return (o.imm & 0xffff) * 0x10001ull;
         if (I.opcode == GEN_OP_DP4A && tsz(t) < 4 && o.imm != 0) fail("dp4a with a nonzero sub-dword immediate: HW expansion not modelled");
         if (t == GEN_TYPE_UV) return (o.imm >> (4 * (ch % 8))) & 0xf;
         if (t == GEN_TYPE_V) { int x = (o.imm >> (4 * (ch % 8))) & 0xf; if (x & 8) x -= 16; return (uint16_t)x; }
         if (t == GEN_TYPE_VF) { fail("VF imm"); return 0; }
         unsigned b = tsz(t) * 8; return b == 64 ? o.imm : o.imm & ((1ull << b) - 1);
      }
      unsigned n = tsz(t); int off;
      unsigned w = o.region.width ? o.region.width : 1;
      if (o.indirect) {
         int base; uint16_t a;
         if (o.region.vstride == GEN_VSTRIDE_ONE_DIMENSIONAL) {
            if (w == 1) { memcpy(&a, a0 + 2 * (o.subnr & 15) + 2 * ch, 2); off = 0; }
            else { memcpy(&a, a0 + 2 * (o.subnr & 15) + 2 * (ch / w), 2); off = (ch % w) * o.region.hstride * n; }
         } else { memcpy(&a, a0 + 2 * (o.subnr & 15), 2); off = ((ch / w) * o.region.vstride + (ch % w) * o.region.hstride) * n; }
         base = a + o.addr_imm;
         int A = base + off; uint64_t r = 0;
         if (A < 0 || A + n > max_grf * G) { fail("indirect GRF access out of range: %d", A); return 0; }
         if (rec) { rd.push_back({A, (uint8_t)n}); rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ADDRESS, 2 * (o.subnr & 15)), 2}); }
         memcpy(&r, grf + A, n); return r;
      }
      off = si == 2 ? ch * o.region.hstride * n : ((ch / w) * o.region.vstride + (ch % w) * o.region.hstride) * n;
      uint64_t r = 0; memcpy(&r, regptr(o.file, o.nr, o.subnr + off, n), n);
      return r;
   }
   static gen_reg_type immt(gen_reg_type t) { return t == GEN_TYPE_UV ? GEN_TYPE_UW : t == GEN_TYPE_V ? GEN_TYPE_W : t; }

   Val src(const gen_inst &I, int s, unsigned ch) {
      const gen_operand &o = I.src[s];
      gen_reg_type t = immt(o.type);
      Val v = decode(raw(o, ch, I, s), t);
      if (v.flt) {
         bool copy = I.opcode == GEN_OP_MOV && I.dst.type == t && !o.negate && !o.abs && !I.saturate;
         if (!copy) v.f = flush(v.f, tsz(t) * 8);
         if (o.abs) v.f = fabs(v.f);
         if (o.negate) v.f = -v.f;
      } else {
         bool logic = I.opcode == GEN_OP_AND || I.opcode == GEN_OP_OR || I.opcode == GEN_OP_XOR || I.opcode == GEN_OP_NOT || I.opcode == GEN_OP_BFN;
         if (logic) { if (o.negate) v.i = ~v.i; }
         else if (o.file == GEN_ARF && (o.nr & 0xf0) == GEN_ARF_ACCUMULATOR) { /* accumulators have extra bits, see brw_lower_sub_sat */ if (o.abs && v.i < 0) v.i = -v.i; if (o.negate) v.i = -v.i; } else if (tsint(t)) { /* signed: a source is widened to the execution type first (IGC, MixedIntSource::addNeg), so INT_MIN only stays if it has that width (see brw_lower_sub_sat) */ unsigned ew = 2; for (unsigned k = 0; k < gen_inst_num_sources(di, &I); k++) if (I.src[k].file != GEN_BAD_FILE && !tflt(immt(I.src[k].type))) ew = ew > tsz(immt(I.src[k].type)) ? ew : tsz(immt(I.src[k].type)); if (ew > tsz(t)) { if (o.abs && v.i < 0) v.i = -v.i; if (o.negate) v.i = -v.i; } else { if (o.abs && v.i < 0) v = decode((uint64_t)-v.i, t); if (o.negate) v = decode((uint64_t)-v.i, t); } } else { if (o.negate) v.i = -v.i; }
      }
      return v;
   }
   bool condz = false; /* zero / non-zero look at the result after saturation, others before (KBL PRM vol 7) */
   int rm() { int m = (cr0[0] >> 4) & 3; return m == 0 ? FE_TONEAREST : m == 1 ? FE_UPWARD : m == 2 ? FE_DOWNWARD : FE_TOWARDZERO; }

   /* convert to destination type, return raw bits. "cond" receives the value for the conditional modifier. */
   uint64_t encode(Val v, gen_reg_type t, bool sat, Val *cond) {
      unsigned b = tsz(t) * 8;
      if (tflt(t)) {
         double f = v.flt ? v.f : (double)v.i;
         if (!v.flt && b == 32) { fesetround(rm()); float x = (float)(__int128)v.i; f = x; fesetround(FE_TONEAREST); }
         double pre = f;
         if (sat) f = isnan(f) ? 0 : f < 0 ? 0 : f > 1 ? 1 : f;
         if (cond) { cond->flt = true; cond->f = condz ? f : pre; }
         if (b == 64) { f = flush(f, 64); uint64_t u; memcpy(&u, &f, 8); return u; }
         if (b == 32) { fesetround(rm()); volatile float x = (float)f; fesetround(FE_TONEAREST); float y = (float)flush(x, 32); uint32_t u; memcpy(&u, &y, 4); return u; }
         uint16_t h;
         if (rm() == FE_TOWARDZERO) h = _mesa_float_to_float16_rtz((float)f); else h = _mesa_double_to_half_rtne_(f);
         double g = hf2d(h); if (!isnan(g) && flush(g, 16) != g) h &= 0x8000;
         return h;
      }
      i128 lo = tsint(t) ? -((i128)1 << (b - 1)) : 0, hi = tsint(t) ? ((i128)1 << (b - 1)) - 1 : ((i128)1 << b) - 1;
      i128 i;
      if (v.flt) {
         double f = v.f;
         if (isnan(f)) i = 0; else if (f <= (double)lo) i = lo; else if (f >= (double)hi) i = hi;
         else { int m = rm(); f = m == FE_TONEAREST && false ? nearbyint(f) : trunc(f); i = (i128)f; }
      } else i = v.i;
      if (sat) i = i < lo ? lo : i > hi ? hi : i;
      uint64_t u = (uint64_t)i; if (b < 64) u &= (1ull << b) - 1;
      if (cond) { *cond = decode(u, t); }
      return u;
   }
   static uint16_t _mesa_double_to_half_rtne_(double d) {
      /* correct single rounding double -> half, round to nearest even */
      if (isnan(d)) return 0x7e00;
      uint16_t s = signbit(d) ? 0x8000 : 0; d = fabs(d);
      if (d >= 65520.0) return s | 0x7c00;
      if (d == 0) return s;
      int e; frexp(d, &e); e--; if (e < -14) e = -14;
      double q = ldexp(d, 10 - e); double r = nearbyint(q);
      uint32_t m = (uint32_t)r; if (m >= 2048) { m >>= 1; e++; }
      if (m < 1024) return s | m;
      return s | ((e + 15) << 10) | (m - 1024);
   }
   static bool cmpz(gen_condition c, const Val &a, const Val &z) {
      if (a.flt || z.flt) { double x = a.flt ? a.f : (double)a.i, y = z.flt ? z.f : (double)z.i;
         switch (c) { case GEN_CONDITION_EQ: return x == y; case GEN_CONDITION_NE: return !(x == y); case GEN_CONDITION_GT: return x > y;
         case GEN_CONDITION_GE: return x >= y; case GEN_CONDITION_LT: return x < y; case GEN_CONDITION_LE: return x <= y; default: return false; } }
      switch (c) { case GEN_CONDITION_EQ: return a.i == z.i; case GEN_CONDITION_NE: return a.i != z.i; case GEN_CONDITION_GT: return a.i > z.i;
      case GEN_CONDITION_GE: return a.i >= z.i; case GEN_CONDITION_LT: return a.i < z.i; case GEN_CONDITION_LE: return a.i <= z.i; default: return false; }
   }
   bool flagbit(unsigned nr, unsigned sub, unsigned lane) { if (rec) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_FLAG + nr, (sub * 16 + lane) / 8), 1}); uint32_t v; memcpy(&v, flag + nr * 4, 4); unsigned b = sub * 16 + lane; return b < 32 && ((v >> b) & 1); }
   void setflag(unsigned nr, unsigned sub, unsigned lane, bool x) { unsigned b = sub * 16 + lane; if (b >= 32) { fail("flag bit %u", b); return; }
      if (rec) wrt.push_back({Haz::index(GEN_ARF, GEN_ARF_FLAG + nr, b / 8), 1});
      uint32_t v; memcpy(&v, flag + nr * 4, 4); v = (v & ~(1u << b)) | ((uint32_t)x << b); memcpy(flag + nr * 4, &v, 4); }

   uint32_t predmask(const gen_inst &I) {
      uint32_t m = 0;
      if (I.pred_control == GEN_PREDICATE_NONE) return ~0u;
      unsigned n = I.exec_size;
      if (I.pred_control == GEN_PREDICATE_NORMAL) { for (unsigned c = 0; c < n; c++) if (flagbit(I.flag_nr, I.flag_subnr, I.chan_offset + c) != I.pred_inv) m |= 1u << c; return m; }
      if (di->ver < 20 && I.pred_control >= GEN_PREDICATE_ANY2H && I.pred_control <= GEN_PREDICATE_ALL32H) {
         unsigned g = 2u << ((I.pred_control - GEN_PREDICATE_ANY2H) / 2); bool isall = (I.pred_control - GEN_PREDICATE_ANY2H) & 1;
         for (unsigned c = 0; c < n; c++) { unsigned f = (I.chan_offset + c) / g * g; bool an = false, al = true; for (unsigned k = f; k < f + g; k++) { bool x = flagbit(I.flag_nr, I.flag_subnr, k) != I.pred_inv; an |= x; al &= x; } if (isall ? al : an) m |= 1u << c; }
         return m; }
      bool any = false, all = true;
      for (unsigned c = 0; c < n; c++) { bool x = flagbit(I.flag_nr, I.flag_subnr, I.chan_offset + c) != I.pred_inv; any |= x; all &= x; }
      if (I.pred_control == GEN_PREDICATE_XE2_ANY) return any ? ~0u : 0;
      if (I.pred_control == GEN_PREDICATE_XE2_ALL) return all ? ~0u : 0;
      fail("predicate control %d", I.pred_control); return 0;
   }
   uint32_t lanes_at(int ip) { uint32_t m = 0; for (unsigned i = 0; i < width; i++) if (((dispatch >> i) & 1) && pcip[i] == ip) m |= 1u << i; return m; }

   int jip(const gen_inst &I, int s) { return pc + (int32_t)I.src[s].imm / 16; }

   void advance(uint32_t en, int next) { for (unsigned i = 0; i < width; i++) if ((en >> i) & 1) pcip[i] = next; }

   bool branch(const gen_inst &I) {
      uint32_t en = lanes_at(pc);
      uint32_t pm = predmask(I) << I.chan_offset;
      uint32_t t = en & pm, nt = en & ~pm;
      int next = pc + 1;
      switch (I.opcode) {
      case GEN_OP_IF: advance(t, pc + 1); advance(nt, jip(I, 0)); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      case GEN_OP_ELSE: advance(en, jip(I, 1)); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      case GEN_OP_ENDIF: advance(en, pc + 1); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      case GEN_OP_BREAK: advance(t, jip(I, 1) + 1); advance(nt, pc + 1); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      case GEN_OP_CONTINUE: advance(t, jip(I, 1)); advance(nt, pc + 1); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      case GEN_OP_WHILE: advance(t, jip(I, 0)); advance(nt, pc + 1); if (t) next = jip(I, 0); break;
      case GEN_OP_HALT: advance(t, jip(I, 1)); advance(nt, pc + 1); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      /* goto: lanes which take it wait at UIP; the rest goes on; nobody left -> JIP (forward) or back to UIP (backward, loops) */
      case GEN_OP_GOTO: { int u = jip(I, 1); if (I.no_mask) { en = lanes_at(pc); t = predmask(I) ? en : 0; nt = en & ~t; } advance(t, u); advance(nt, pc + 1); if (u <= pc) { if (t) next = u; else if (!lanes_at(pc + 1)) next = jip(I, 0) > pc ? jip(I, 0) : pc + 1; } else if (!lanes_at(pc + 1)) next = jip(I, 0); break; }
      case GEN_OP_JOIN: advance(en, pc + 1); if (!lanes_at(pc + 1)) next = jip(I, 0); break;
      case GEN_OP_JMPI: { en = lanes_at(pc); if (predmask(I) & 1) { next = pc + (int32_t)I.src[0].imm / 16; if (I.src[0].file != GEN_IMM) fail("jmpi through a register"); } advance(en, next); pc = next; return true; }
      default: return false;
      }
      if (next <= pc && I.opcode != GEN_OP_WHILE && I.opcode != GEN_OP_GOTO) fail("backward jump");
      pc = next;
      return true;
   }

   void send(const gen_inst &I, uint32_t en);
   void alu(const gen_inst &I, uint32_t en);
   bool step();
   bool run(uint64_t limit) { while (!ended && err.empty()) { if (pc < 0 || pc >= (int)p.size()) { fail("ran off the end"); break; } if (++steps > limit) { fail("too many steps"); break; } step(); } return err.empty(); }
};

static inline unsigned vlen(enum lsc_vect_size v) { static const unsigned t[] = {1, 2, 3, 4, 8, 16, 32, 64}; return t[v]; }

inline void Eu::send(const gen_inst &I, uint32_t en)
{
   if (I.send.eot) { ended = true; return; }
   if (I.send.desc_is_reg) { fail("send with indirect descriptor"); return; }
   std::vector<uint8_t> pay; std::vector<int> preg; bool rec0 = rec; rec = false; const unsigned L0 = gen_inst_send_src0_len(&I), L1 = I.send.ex_desc_is_reg ? I.send.src1_len : gen_inst_send_src1_len(di, &I);
   if (I.src[0].file == GEN_ARF && (I.src[0].nr & 0xf0) == GEN_ARF_SCALAR) {
      for (unsigned i = 0; i < L0; i++) { if (rec0) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_SCALAR, I.src[0].subnr + i), 1}); unsigned r = s0[I.src[0].subnr + i]; if (r >= max_grf) { fail("gather send register %u", r); return; } pay.insert(pay.end(), grf + r * 64, grf + r * 64 + 64); preg.push_back(r); }
   } else for (unsigned i = 0; i < L0; i++) { uint8_t *q = regptr(GEN_GRF, I.src[0].nr + i, 0, G); pay.insert(pay.end(), q, q + G); preg.push_back(I.src[0].nr + i); }
   for (unsigned i = 0; i < L1; i++) { uint8_t *q = regptr(GEN_GRF, I.src[1].nr + i, 0, G); pay.insert(pay.end(), q, q + G); preg.push_back(I.src[1].nr + i); }
   rec = rec0;
   if (I.send.sfid == GEN_SFID_HDC0 && di->ver < 20) { /* aligned oword block read through the stateless binding: arguments and local ids */
      if (I.send.desc_imm >> 18 & 1) { /* scratch block: 1, 2, 4 or 8 registers, offset counts registers */
         uint32_t e = I.send.desc_imm, at = (e & 0xfff) * 32, n = (1u << (e >> 12 & 3)) * 32; if (at + n > scratch.size()) { fail("scratch out of range"); return; }
         if (e >> 17 & 1) { if (pay.size() < G + n) { fail("payload too short"); return; } for (unsigned k = 0; k < n; k++) if (I.no_mask || (en >> ((k % 32) / 4) & 1) || true) scratch[at + k] = pay[G + k]; }
         else memcpy(regptr(GEN_GRF, I.dst.nr, 0, n, true), &scratch[at], n);
         return; }
      uint32_t ds = I.send.desc_imm, mt = ds >> 14 & 0x1f, ctl = ds >> 8 & 7, bti = ds & 0xff; static const unsigned ow[] = {16, 16, 32, 64, 128}; if (mt != 1 || ctl > 4 || bti < 0xfd || ind.empty()) { fail("data port message 0x%x", ds); return; }
      uint32_t a; memcpy(&a, &pay[8], 4); a -= ind_base; if (a + ow[ctl] > ind.size()) { fail("argument data out of range"); return; } memcpy(regptr(GEN_GRF, I.dst.nr, 0, ow[ctl], true), &ind[a], ow[ctl]); return; }
   if (I.send.sfid != GEN_SFID_UGM && I.send.sfid != GEN_SFID_SLM) { fail("send to sfid %d", I.send.sfid); return; }
   gen_lsc_desc d = gen_lsc_desc_decode(di, I.send.desc_imm);
   if (d.op == LSC_OP_FENCE) return;
   int base = 0;
   if (!I.send.ex_desc_is_reg) {
      gen_lsc_ex_desc x = gen_lsc_ex_desc_decode(di, d.op, d.addr_type, I.send.ex_desc_imm, I.send.ex_desc_imm_extra);
      base = d.addr_type == LSC_ADDR_SURFTYPE_FLAT ? x.flat.base_offset : d.addr_type == LSC_ADDR_SURFTYPE_BTI ? x.bti.base_offset : x.surface_state.base_offset;
   } else if (d.addr_type == LSC_ADDR_SURFTYPE_FLAT) { fail("flat with register ex_desc"); return; }
   else { gen_lsc_ex_desc x = gen_lsc_ex_desc_decode(di, d.op, d.addr_type, 0, I.send.ex_desc_imm_extra); base = x.surface_state.base_offset; }
   unsigned asz = d.addr_size == LSC_ADDR_SIZE_A64 ? 8 : d.addr_size == LSC_ADDR_SIZE_A32 ? 4 : 2;
   static const unsigned ms[] = {1, 2, 4, 8, 1, 2, 2}, rs[] = {1, 2, 4, 8, 4, 4, 4};
   unsigned m = ms[d.data_size], r = rs[d.data_size];
   unsigned n = lsc_opcode_has_cmask(d.op) ? 4 : vlen(d.vect_size);
   bool store = d.op == LSC_OP_STORE || d.op == LSC_OP_STORE_CMASK;
   bool atomic = d.op >= LSC_OP_ATOMIC_INC && d.op <= LSC_OP_ATOMIC_XOR;
   if (!store && !atomic && d.op != LSC_OP_LOAD && d.op != LSC_OP_LOAD_CMASK) { fail("LSC op %d", d.op); return; }
   unsigned sw = I.exec_size < G / 4 ? G / 4 : I.exec_size;
   unsigned aregs = d.transpose ? 1 : (sw * asz + G - 1) / G;
   auto P = [&](unsigned off, unsigned len) -> uint8_t * { if (off + len > pay.size()) { fail("payload too short"); static uint8_t z[64]; return z; } if (rec) for (unsigned k = 0; k < len; k++) rd.push_back({preg[(off + k) / 64] * 64 + (int)((off + k) % 64), 1}); return &pay[off]; };
   auto M = [&](uint64_t a, unsigned len, bool w) -> uint8_t * {
      if (I.send.sfid == GEN_SFID_SLM) { if (a + len > slm.size()) { fail("SLM out of range"); return nullptr; } return &slm[a]; }
      if (d.addr_type == LSC_ADDR_SURFTYPE_BTI && !ind.empty()) { a -= ind_base; if (w || a + len > ind.size()) { fail("argument data out of range"); return nullptr; } return &ind[a]; }
      if (d.addr_type != LSC_ADDR_SURFTYPE_FLAT) { a &= 0xffffffff; if (a + len > scratch.size()) { fail("scratch out of range 0x%llx", (unsigned long long)a); return nullptr; } return &scratch[a]; }
      return memptr(a, len, w); };
   unsigned creg = d.transpose ? 0 : (sw * r + G - 1) / G;
   std::vector<std::pair<unsigned, std::vector<uint8_t>>> out;
   for (unsigned c = 0; c < (d.transpose ? 1u : I.exec_size); c++) {
      if (!((en >> c) & 1)) continue;
      uint64_t a = 0; memcpy(&a, P(c * asz, asz), asz); a += (int64_t)base;
      unsigned slot = 0;
      if (atomic) {
         uint8_t *q = M(a, m, true); if (!q) return;
         uint64_t old = 0, s1 = 0, s2 = 0; memcpy(&old, q, m);
         unsigned nd = d.op == LSC_OP_ATOMIC_CMPXCHG ? 2 : (d.op == LSC_OP_ATOMIC_INC || d.op == LSC_OP_ATOMIC_DEC || d.op == LSC_OP_ATOMIC_LOAD) ? 0 : 1;
         if (nd > 0) memcpy(&s1, P(aregs * G + c * r, r), r);
         if (nd > 1) memcpy(&s2, P((aregs + creg) * G + c * r, r), r);
         uint64_t msk = m == 8 ? ~0ull : (1ull << (m * 8)) - 1; s1 &= msk; s2 &= msk;
         auto sx = [&](uint64_t v) { return m == 8 ? (int64_t)v : (int64_t)(v << (64 - m * 8)) >> (64 - m * 8); };
         uint64_t nv = old;
         switch (d.op) {
         case LSC_OP_ATOMIC_INC: nv = old + 1; break; case LSC_OP_ATOMIC_DEC: nv = old - 1; break; case LSC_OP_ATOMIC_LOAD: break; case LSC_OP_ATOMIC_STORE: nv = s1; break;
         case LSC_OP_ATOMIC_ADD: nv = old + s1; break; case LSC_OP_ATOMIC_SUB: nv = old - s1; break; case LSC_OP_ATOMIC_MIN: nv = sx(s1) < sx(old) ? s1 : old; break; case LSC_OP_ATOMIC_MAX: nv = sx(s1) > sx(old) ? s1 : old; break;
         case LSC_OP_ATOMIC_UMIN: nv = s1 < old ? s1 : old; break; case LSC_OP_ATOMIC_UMAX: nv = s1 > old ? s1 : old; break;
         case LSC_OP_ATOMIC_CMPXCHG: nv = old == s1 ? s2 : old; break; case LSC_OP_ATOMIC_AND: nv = old & s1; break; case LSC_OP_ATOMIC_OR: nv = old | s1; break; case LSC_OP_ATOMIC_XOR: nv = old ^ s1; break;
         default: fail("atomic %d", d.op); return; }
         memcpy(q, &nv, m);
         if (I.dst.file == GEN_GRF && (I.dst.nr || true) && !(I.dst.file == GEN_ARF)) { std::vector<uint8_t> v(r); memcpy(v.data(), &old, r < 8 ? r : 8); out.push_back({c * r, v}); }
         continue;
      }
      for (unsigned k = 0; k < n; k++) {
         if (lsc_opcode_has_cmask(d.op) && !((d.cmask >> k) & 1)) continue;
         unsigned ro = d.transpose ? k * r : slot * creg * G + c * r; slot++;
         uint8_t *q = M(a + (uint64_t)k * m, m, store); if (!q) return;
         if (store) memcpy(q, P(aregs * G + ro, m), m);
         else { std::vector<uint8_t> v(r, 0); memcpy(v.data(), q, m); out.push_back({ro, v}); }
      }
   }
   if (I.dst.file == GEN_GRF) for (auto &o : out) memcpy(regptr(GEN_GRF, I.dst.nr, o.first, o.second.size(), true), o.second.data(), o.second.size());
}

inline void Eu::alu(const gen_inst &I, uint32_t en)
{
   unsigned n = I.exec_size; gen_reg_type dt = I.dst.type; unsigned ds = tsz(dt);
   uint64_t res[32]; bool wr[32] = {}; bool fl[32] = {}, haveflag = false; i128 wd[32]; bool haswide = false;
   uint32_t pm = predmask(I);
   bool sel = I.opcode == GEN_OP_SEL;
   auto plain = [&](int k) { return I.src[k].type == dt && !I.src[k].negate && !I.src[k].abs; };
   for (unsigned c = 0; c < n; c++) {
      if (!((en >> c) & 1)) continue;
      if (!sel && !((pm >> c) & 1)) continue;
      if (I.opcode == GEN_OP_MOV && plain(0) && !I.saturate && I.cmod == GEN_CONDITION_NONE) { res[c] = raw(I.src[0], c, I, 0); wr[c] = true; continue; }
      if (sel && I.cmod == GEN_CONDITION_NONE && !I.saturate) { int k = ((pm >> c) & 1) ? 0 : 1; if (plain(k)) { res[c] = raw(I.src[k], c, I, k); wr[c] = true; continue; } }
      if (I.opcode == GEN_OP_CSEL && !I.saturate) { Val x = src(I, 2, c), z = {}; z.flt = x.flt; int k = cmpz(I.cmod, x, z) ? 0 : 1; if (plain(k)) { res[c] = raw(I.src[k], c, I, k); wr[c] = true; continue; } }
      Val a = {}, b = {}, x = {}, r = {}; Val cond; bool usecond = true;
      switch (I.opcode) {
      case GEN_OP_MOV: r = src(I, 0, c); break;
      case GEN_OP_MOVI: { uint16_t ad; memcpy(&ad, a0 + 2 * (I.src[0].subnr & 15) + 2 * c, 2); unsigned bs = I.src[1].imm & 0xffff; unsigned A = (bs & ~63u) + (((bs & 63) + ad) & 63);
         if (A + 4 > max_grf * G) { fail("movi range"); return; } if (rec) { rd.push_back({(int)A, 4}); rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ADDRESS, 2 * ((I.src[0].subnr & 15) + c)), 2}); } uint32_t v; memcpy(&v, grf + A, 4); r.i = v; break; }
      case GEN_OP_NOT: r = src(I, 0, c); r.i = ~r.i; break; /* widened first: Intel's compiler writes ~(uint)ushort as 'not :d :uw' */
      case GEN_OP_AND: a = src(I, 0, c); b = src(I, 1, c); r.i = a.i & b.i; break;
      case GEN_OP_OR: a = src(I, 0, c); b = src(I, 1, c); r.i = a.i | b.i; break;
      case GEN_OP_XOR: a = src(I, 0, c); b = src(I, 1, c); r.i = a.i ^ b.i; break;
      case GEN_OP_BFN: { a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); uint64_t o = 0; for (int k = 0; k < 64; k++) { unsigned ix = ((uint64_t)a.i >> k & 1) | (((uint64_t)b.i >> k & 1) << 1) | (((uint64_t)x.i >> k & 1) << 2); o |= (uint64_t)((I.boolean_func_ctrl >> ix) & 1) << k; } r.i = o; break; }
      case GEN_OP_ADD: a = src(I, 0, c); b = src(I, 1, c); if (a.flt || b.flt) { r.flt = true; double A = a.flt ? a.f : (double)a.i, B = b.flt ? b.f : (double)b.i; fesetround(rm()); if (ds == 8) r.f = A + B; else { volatile double z = A + B; r.f = addodd(A, B, z); } fesetround(FE_TONEAREST); } else r.i = a.i + b.i; break;
      case GEN_OP_ADDC: case GEN_OP_SUBB: { a = src(I, 0, c); b = src(I, 1, c); uint64_t A = (uint32_t)a.i, Bb = (uint32_t)b.i; uint32_t cy; if (I.opcode == GEN_OP_ADDC) { r.i = (uint32_t)(A + Bb); cy = (A + Bb) >> 32; } else { r.i = (uint32_t)(A - Bb); cy = A < Bb; } /* carry / borrow of each lane goes to the accumulator */
         memcpy(acc + 4 * c, &cy, 4); haswide = true; wd[c] = cy; if (rec) wrt.push_back({Haz::index(GEN_ARF, GEN_ARF_ACCUMULATOR, c * 4), 4}); break; }
      case GEN_OP_ADD3: a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); r.i = a.i + b.i + x.i; break;
      case GEN_OP_AVG: a = src(I, 0, c); b = src(I, 1, c); r.i = (a.i + b.i + 1) >> 1; break;
      case GEN_OP_MUL: { a = src(I, 0, c); b = src(I, 1, c);
         if (a.flt || b.flt) { r.flt = true; r.f = a.f * b.f; if (!a.flt || !b.flt) fail("mixed int/float mul"); }
         else { r.i = a.i * b.i; if (I.dst.file == GEN_ARF && (I.dst.nr & 0xf0) == GEN_ARF_ACCUMULATOR) { haswide = true; wd[c] = r.i; } }
         break; }
      case GEN_OP_MACL: case GEN_OP_MACH: { a = src(I, 0, c); b = src(I, 1, c); i128 A = wide[0][c]; if (rec) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ACCUMULATOR, c * 4), 4}); i128 hi = b.i >> 16; i128 t = A + ((a.i * hi) << 16);
         r.i = I.opcode == GEN_OP_MACL || (di->ver < 20 && !I.acc_wr_control) ? (t & 0xffffffff) : (t >> 32); /* before Xe2 macl is mach without acc write */ if (I.acc_wr_control) { haswide = true; wd[c] = t; uint32_t lo = (uint32_t)t; memcpy(acc + 4 * c, &lo, 4); } break; }
      case GEN_OP_MULLH: a = src(I, 0, c); b = src(I, 1, c); r.i = (a.i * b.i) >> 32; break;
      case GEN_OP_MAD: a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); if (a.flt || b.flt || x.flt) { r.flt = true; if (ds == 8) r.f = fma(b.f, x.f, a.f); else r.f = madodd(b.f, x.f, a.f); } else r.i = a.i + b.i * x.i; break;
      case GEN_OP_MAC: { a = src(I, 0, c); b = src(I, 1, c); uint32_t u; memcpy(&u, acc + 4 * c, 4); if (rec) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ACCUMULATOR, c * 4), 4}); Val z = decode(u, GEN_TYPE_F); z.f = flush(z.f, 32); r.flt = true; r.f = madodd(a.f, b.f, z.f); break; }
      case GEN_OP_CMP: { a = src(I, 0, c); b = src(I, 1, c); bool k = cmpz(I.cmod, a, b); fl[c] = k; haveflag = true; r.i = k ? -1 : 0; usecond = false; res[c] = ds == 8 ? (uint64_t)r.i : (uint64_t)r.i & ((1ull << (ds * 8)) - 1); wr[c] = true; continue; }
      case GEN_OP_SEL: { a = src(I, 0, c); b = src(I, 1, c); if (I.cmod == GEN_CONDITION_NONE) r = ((pm >> c) & 1) ? a : b;
         else if (I.cmod == GEN_CONDITION_LT) { if (a.flt) r = isnan(a.f) ? b : isnan(b.f) ? a : a.f < b.f ? a : b; else r = a.i < b.i ? a : b; }
         else if (I.cmod == GEN_CONDITION_GE) { if (a.flt) r = isnan(a.f) ? b : isnan(b.f) ? a : a.f >= b.f ? a : b; else r = a.i >= b.i ? a : b; }
         else fail("sel cmod"); usecond = false; break; }
      case GEN_OP_CSEL: { a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); Val z = {}; z.flt = x.flt; r = cmpz(I.cmod, x, z) ? a : b; usecond = false; break; }
      case GEN_OP_SHL: case GEN_OP_SHR: case GEN_OP_ASR: { a = src(I, 0, c); b = src(I, 1, c); bool q = ds == 8 || tsz(I.src[0].type) == 8; unsigned k = (unsigned)(uint64_t)b.i & (q ? 63 : 31);
         if (I.opcode == GEN_OP_SHL) r.i = (i128)((u128)a.i << k); else if (I.opcode == GEN_OP_ASR) r.i = a.i >> k; else { unsigned sb = tsz(I.src[0].type) * 8; if (a.i < 0) { a.i = (i128)((uint64_t)a.i & (sb == 64 ? ~0ull : (1ull << sb) - 1)); } r.i = a.i >> k; } break; }
      case GEN_OP_ROL: case GEN_OP_ROR: { a = src(I, 0, c); b = src(I, 1, c); unsigned bits = ds * 8; uint64_t v = (uint64_t)a.i; if (bits < 64) v &= (1ull << bits) - 1; unsigned k = (unsigned)(uint64_t)b.i & (bits - 1); if (I.opcode == GEN_OP_ROR) k = (bits - k) & (bits - 1);
         r.i = k ? ((v << k) | (v >> (bits - k))) : v; break; }
      case GEN_OP_BFREV: { a = src(I, 0, c); uint32_t v = (uint32_t)a.i, o = 0; for (int k = 0; k < 32; k++) if (v >> k & 1) o |= 1u << (31 - k); r.i = o; break; }
      case GEN_OP_CBIT: a = src(I, 0, c); r.i = __builtin_popcountll((uint64_t)a.i); break;
      case GEN_OP_LZD: { a = src(I, 0, c); uint32_t v = (uint32_t)a.i; r.i = v ? __builtin_clz(v) : 32; break; }
      case GEN_OP_FBL: { a = src(I, 0, c); uint32_t v = (uint32_t)a.i; r.i = v ? __builtin_ctz(v) : 0xffffffffu; break; }
      case GEN_OP_FBH: { a = src(I, 0, c); if (tsint(I.src[0].type)) { int32_t v = (int32_t)a.i; uint32_t u = v < 0 ? ~v : v; r.i = u ? __builtin_clz(u) : 0xffffffffu; } else { uint32_t v = (uint32_t)a.i; r.i = v ? __builtin_clz(v) : 0xffffffffu; } break; }
      case GEN_OP_BFE: { a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); unsigned w = (unsigned)(uint64_t)a.i & 31, o = (unsigned)(uint64_t)b.i & 31; uint32_t v = (uint32_t)x.i; bool sg = tsint(dt);
         if (w == 0) r.i = 0; else if (w + o < 32) r.i = sg ? (i128)((int32_t)(v << (32 - w - o)) >> (32 - w)) : (i128)((v << (32 - w - o)) >> (32 - w)); else r.i = sg ? (i128)((int32_t)v >> o) : (i128)(v >> o); break; }
      case GEN_OP_BFI1: { a = src(I, 0, c); b = src(I, 1, c); unsigned w = (unsigned)(uint64_t)a.i & 31, o = (unsigned)(uint64_t)b.i & 31; r.i = (uint32_t)(((1u << w) - 1) << o); break; }
      case GEN_OP_BFI2: { a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); uint32_t mk = (uint32_t)a.i, in = (uint32_t)b.i; if (mk) in <<= __builtin_ctz(mk); r.i = (uint32_t)((mk & in) | (~mk & (uint32_t)x.i)); break; }
      case GEN_OP_FRC: a = src(I, 0, c); r.flt = true; r.f = a.f - floor(a.f); if (ds == 4) { float q = (float)r.f; if (q >= 1.0f) r.f = 0x1.fffffep-1; } break;
      case GEN_OP_RNDD: a = src(I, 0, c); r.flt = true; r.f = floor(a.f); break;
      case GEN_OP_RNDZ: a = src(I, 0, c); r.flt = true; r.f = trunc(a.f); break;
      case GEN_OP_RNDE: a = src(I, 0, c); r.flt = true; r.f = nearbyint(a.f); break;
      case GEN_OP_DP4A: { a = src(I, 0, c); b = src(I, 1, c); x = src(I, 2, c); i128 s = a.i; for (int k = 0; k < 4; k++) { int bb = tsint(I.src[1].type) ? (int8_t)((uint32_t)b.i >> (8 * k)) : (uint8_t)((uint32_t)b.i >> (8 * k)); int xx = tsint(I.src[2].type) ? (int8_t)((uint32_t)x.i >> (8 * k)) : (uint8_t)((uint32_t)x.i >> (8 * k)); s += bb * xx; } r.i = s; break; }
      case GEN_OP_MATH: { a = src(I, 0, c); r.flt = true; float A = (float)a.f; switch (I.math.func) { case GEN_MATH_INV: r.f = 1.0f / A; break; case GEN_MATH_SQRT: r.f = sqrtf(A); break; case GEN_MATH_RSQ: r.f = 1.0f / sqrtf(A); break; default: fail("math %d", I.math.func); } break; }
      default: fail("opcode %s not modelled", gen_opcode_to_string(I.opcode)); return;
      }
      condz = I.cmod == GEN_CONDITION_EQ || I.cmod == GEN_CONDITION_NE;
      res[c] = encode(r, dt, I.saturate, &cond); wr[c] = true;
      if (usecond && I.cmod != GEN_CONDITION_NONE) { Val z = {}; z.flt = cond.flt; fl[c] = cmpz(I.cmod, cond, z); haveflag = true; }
   }
   for (unsigned c = 0; c < n; c++) if (wr[c]) {
      if (I.dst.indirect) { uint16_t ad; memcpy(&ad, a0 + 2 * (I.dst.subnr & 15), 2); int A = ad + I.dst.addr_imm + c * I.dst.region.hstride * ds; if (A < 0 || A + ds > max_grf * G) { fail("indirect write out of range: %d", A); return; }
         if (rec) { wrt.push_back({A, (uint8_t)ds}); rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ADDRESS, 2 * (I.dst.subnr & 15)), 2}); } memcpy(grf + A, &res[c], ds); if (haveflag && I.cmod != GEN_CONDITION_NONE && I.opcode != GEN_OP_SEL && I.opcode != GEN_OP_CSEL) setflag(I.flag_nr, I.flag_subnr, I.chan_offset + c, fl[c]); continue; }
      if (!(I.dst.file == GEN_ARF && I.dst.nr == GEN_ARF_NULL)) memcpy(regptr(I.dst.file, I.dst.nr, I.dst.subnr + c * I.dst.region.hstride * ds, ds, true), &res[c], ds);
      if (haswide) wide[I.opcode == GEN_OP_ADDC || I.opcode == GEN_OP_SUBB ? 0 : I.dst.nr & 15][c] = wd[c];
      if (haveflag && I.cmod != GEN_CONDITION_NONE && I.opcode != GEN_OP_SEL && I.opcode != GEN_OP_CSEL) setflag(I.flag_nr, I.flag_subnr, I.chan_offset + c, fl[c]);
   }
}

/* Round to odd in double, so that a later rounding to float is a single one. */
static double addodd(double A, double B, double z)
{
   if (isnan(z) || isinf(z)) return z;
   double bb = z - A, e = (A - (z - bb)) + (B - bb);
   if (e == 0) return z;
   uint64_t u; memcpy(&u, &z, 8);
   if (!(u & 1)) { if ((e > 0) == (z > 0)) u++; else u--; }
   memcpy(&z, &u, 8); return z;
}
static double madodd(double a, double b, double c)
{
   double p = a * b; /* exact for float inputs */
   return addodd(p, c, p + c);
}

inline bool Eu::step()
{
   const gen_inst &I = p[pc];
   uint32_t all = lanes_at(pc);
   int at = pc;
   if (trace) { printf("%4d [%08x] ", pc, all); gen_print_inst(di, stdout, &I, GEN_PRINT_TRANSLATED_SENDS); printf("\n"); }
   uint32_t en = I.no_mask ? ~0u : all >> I.chan_offset;
   if (I.exec_size < 32) en &= (1u << I.exec_size) - 1;
   bool ctl = I.opcode == GEN_OP_IF || I.opcode == GEN_OP_ELSE || I.opcode == GEN_OP_ENDIF || I.opcode == GEN_OP_BREAK || I.opcode == GEN_OP_CONTINUE || I.opcode == GEN_OP_WHILE || I.opcode == GEN_OP_HALT || I.opcode == GEN_OP_GOTO || I.opcode == GEN_OP_JOIN || I.opcode == GEN_OP_JMPI;
   bool snd = I.opcode == GEN_OP_SEND || I.opcode == GEN_OP_SENDC;
   rec = hz != nullptr; rd.clear(); wrt.clear();
   uint32_t syncmask = 0; if (I.opcode == GEN_OP_SYNC) syncmask = I.src[0].file == GEN_IMM ? (uint32_t)I.src[0].imm : ~0u;
   if (snd) rec = false; /* a send reads its predicate when it is issued */
   uint32_t pm = predmask(I); bool sel = I.opcode == GEN_OP_SEL; rec = hz != nullptr;
   bool shot = !ctl && I.opcode != GEN_OP_SYNC && !(sel ? en : en & pm);
   if (hz) hz->wait(I, shot, syncmask);
   bool r = true;
   if (ctl) branch(I);
   else if (I.opcode == GEN_OP_SYNC || I.opcode == GEN_OP_NOP) { advance(all, pc + 1); pc++; }
   else { if (snd) send(I, en & pm); else alu(I, en); advance(all, pc + 1); pc++; }
   rec = false;
   if (hz && err.empty()) {
      gen_pipe e = hz->exec_pipe(I);
      if (shot) { rd.clear(); wrt.clear(); }
      for (auto &x : rd) for (int k = 0; k < x.second; k++) hz->access(x.first + k, false, e, at);
      for (auto &x : wrt) for (int k = 0; k < x.second; k++) hz->access(x.first + k, true, e, at);
      int tok = -1;
      if (e) hz->issued[e]++;
      if (snd && !I.send.eot && !shot) { if (I.swsb.mode & GEN_SBID_SET) { tok = I.swsb.sbid; hz->inst_no[tok]++; } else if (!hz->bad) { hz->bad = true; snprintf(hz->msg, sizeof hz->msg, "send without a token at %d", at); } }
      if (e || tok >= 0) { for (auto &x : rd) for (int k = 0; k < x.second; k++) hz->record(x.first + k, false, e, tok, at); for (auto &x : wrt) for (int k = 0; k < x.second; k++) hz->record(x.first + k, true, e, tok, at); }
      if (ctl && pc != at + 1) hz->drain();
      if (hz->bad) { char b[500]; snprintf(b, sizeof b, "HAZARD %s", hz->msg); err = b; err_ip = at; }
   }
   if (trace && I.dst.file == GEN_GRF && !snd) { printf("        ->"); for (unsigned c = 0; c < I.exec_size && c < 32; c++) { uint64_t v = 0; memcpy(&v, regptr(I.dst.file, I.dst.nr, I.dst.subnr + c * I.dst.region.hstride * tsz(I.dst.type), tsz(I.dst.type)), tsz(I.dst.type)); printf(" %llx", (unsigned long long)v); } printf("\n"); }
   return err.empty() && r;
}
