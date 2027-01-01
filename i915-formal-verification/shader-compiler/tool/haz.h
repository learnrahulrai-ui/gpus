/* Dynamic check of software scoreboard annotations: watches the executed
 * instruction stream and reports accesses which are not covered by a wait. */
#pragma once
#include <string.h>
#include <stdint.h>
#include "compiler/gen/gen.h"

struct Haz {
   enum { NP = GEN_PIPE_ALL, NB = 256 * 64 + 16 * 64 + 16 + 64 + 64 };
   const intel_device_info *di;
   int strict = 0; bool lenient = false;
   uint32_t issued[NP], done[NP];
   uint32_t inst_no[32], dst_done[32], src_done[32];
   /* per byte */
   struct B { uint8_t wp; uint32_t ws; uint32_t rs[NP]; int8_t wt; uint32_t wi; uint32_t rt[2]; int8_t rtok[2]; int wpc; int rpc; } *b;
   char msg[400]; bool bad = false;
   Haz() { b = (B *)calloc(NB, sizeof(B)); }
   void reset(const intel_device_info *d) { di = d; memset(b, 0, NB * sizeof(B)); for (int i = 0; i < NB; i++) { b[i].wt = -1; b[i].rtok[0] = b[i].rtok[1] = -1; } memset(issued, 0, sizeof issued); memset(done, 0, sizeof done); memset(inst_no, 0, sizeof inst_no); memset(dst_done, 0, sizeof dst_done); memset(src_done, 0, sizeof src_done); bad = false; msg[0] = 0; }

   static unsigned maxdep(int p) { return p == GEN_PIPE_SCALAR ? 2 : p == GEN_PIPE_MATH ? 18 : p == GEN_PIPE_LONG ? 15 : 11; }

   gen_pipe exec_pipe(const gen_inst &I) {
      gen_reg_type t = I.dst.type;
      switch (I.opcode) {
      case GEN_OP_SEND: case GEN_OP_SENDC: case GEN_OP_DPAS: case GEN_OP_SYNC: case GEN_OP_NOP: return GEN_PIPE_NONE;
      case GEN_OP_MATH: return GEN_PIPE_MATH;
      default: break;
      }
      if (di->ver >= 30 && I.exec_size == 1 && I.dst.file == GEN_ARF && (I.dst.nr & 0xf0) == GEN_ARF_SCALAR && I.src[0].file == GEN_IMM) return GEN_PIPE_SCALAR;
      bool f = (t & GEN_TYPE_BASE_MASK) == GEN_TYPE_BASE_FLOAT || (t & GEN_TYPE_BASE_MASK) == GEN_TYPE_BASE_BFLOAT;
      if (f && (t & GEN_TYPE_SIZE_MASK) == 3) return GEN_PIPE_LONG;
      return f ? GEN_PIPE_FLOAT : GEN_PIPE_INT;
   }
   gen_pipe sync_pipe(const gen_inst &I) {
      if (I.opcode == GEN_OP_SEND || I.opcode == GEN_OP_SENDC) return GEN_PIPE_ALL;
      if (I.opcode == GEN_OP_SYNC) return GEN_PIPE_ALL;
      if (exec_pipe(I) == GEN_PIPE_SCALAR) return GEN_PIPE_SCALAR;
      gen_reg_type t = I.src[0].type; bool f = (t & GEN_TYPE_BASE_MASK) == GEN_TYPE_BASE_FLOAT || (t & GEN_TYPE_BASE_MASK) == GEN_TYPE_BASE_BFLOAT;
      if ((t & GEN_TYPE_SIZE_MASK) == 3 && f) return GEN_PIPE_LONG;
      return f ? GEN_PIPE_FLOAT : GEN_PIPE_INT;
   }
   static int index(gen_file file, unsigned nr, unsigned off) {
      if (file == GEN_GRF) return nr * 64 + off;
      unsigned k = nr & 0xf0, i = nr & 0xf;
      if (k == GEN_ARF_ACCUMULATOR) return 256 * 64 + i * 64 + off;
      if (k == GEN_ARF_FLAG) return 256 * 64 + 16 * 64 + i * 4 + off;
      if (k == GEN_ARF_ADDRESS) return 256 * 64 + 16 * 64 + 16 + off;
      if (k == GEN_ARF_SCALAR) return 256 * 64 + 16 * 64 + 16 + 64 + off;
      return -1;
   }
   static void name(int i, char *o) { if (i < 256 * 64) sprintf(o, "r%d.%d", i / 64, i % 64); else if (i < 256 * 64 + 1024) sprintf(o, "acc%d.%d", (i - 256 * 64) / 64, (i - 256 * 64) % 64); else if (i < 256 * 64 + 1024 + 16) sprintf(o, "f%d.%d", (i - 256 * 64 - 1024) / 4, (i - 256 * 64 - 1024) % 4); else if (i < 256 * 64 + 1024 + 16 + 64) sprintf(o, "a0.%d", i - 256 * 64 - 1024 - 16); else sprintf(o, "s0.%d", i - 256 * 64 - 1024 - 16 - 64); }

   void drain() { for (int p = 0; p < NP; p++) done[p] = issued[p]; } /* taken branch */

   void wait(const gen_inst &I, bool shot, uint32_t syncmask) {
      /* strict: a skipped send neither takes its token nor waits for the old owner (IGA: needSyncForShootDown).
       * very strict: a skipped instruction does not wait at all. */
      if (shot && strict > 1) return;
      gen_swsb w = I.swsb;
      if (shot && strict && (w.mode & GEN_SBID_SET)) w.mode = GEN_SBID_NULL;
      if (w.regdist) {
         int p = w.pipe == GEN_PIPE_NONE ? sync_pipe(I) : w.pipe;
         for (int q = 1; q < NP; q++) if (p == GEN_PIPE_ALL || q == p) { uint32_t upto = issued[q] + 1 >= w.regdist ? issued[q] + 1 - w.regdist : 0; if (upto > done[q]) done[q] = upto; }
      }
      if (w.mode & (GEN_SBID_DST | GEN_SBID_SET)) { dst_done[w.sbid] = inst_no[w.sbid]; src_done[w.sbid] = inst_no[w.sbid]; }
      else if (w.mode & GEN_SBID_SRC) src_done[w.sbid] = inst_no[w.sbid];
      if (I.opcode == GEN_OP_SYNC) {
         if (I.sync.func == GEN_SYNC_ALLWR) for (int t = 0; t < 32; t++) if ((syncmask >> t) & 1) dst_done[t] = src_done[t] = inst_no[t];
         if (I.sync.func == GEN_SYNC_ALLRD) for (int t = 0; t < 32; t++) if ((syncmask >> t) & 1) src_done[t] = inst_no[t];
      }
   }
   void report(const char *what, int i, int pc, int other) { if (bad) return; bad = true; char n[32]; name(i, n); snprintf(msg, sizeof msg, "%s on %s: instruction %d against instruction %d", what, n, pc, other); }
   void access(int i, bool wr, gen_pipe e, int pc) {
      if (i < 0 || i >= NB || bad) return; B &x = b[i];
      bool arf = i >= 256 * 64 && i < 256 * 64 + 1024 + 16; /* accumulators and flags are safe inside a pipe */
      bool addr = i >= 256 * 64 + 1024 + 16 && i < 256 * 64 + 1024 + 16 + 64; /* a0: hardware handles RAW and WAW, not WAR (IGC: needA0WAR) */
      if (x.wp && x.ws > done[x.wp] && !addr) {
         bool far = lenient && issued[x.wp] + 1 - x.ws > maxdep(x.wp) - 1; /* brw and IGC: anything that far back in its pipe has landed */
         if (x.wp != e) { if (!far) report(wr ? "write after write (other pipe)" : "read after write (other pipe)", i, pc, x.wpc); }
         else if (!wr && !arf && issued[e] + 1 - x.ws < maxdep(e)) report("read after write (same pipe)", i, pc, x.wpc);
      }
      if (x.wt >= 0 && x.wi > dst_done[x.wt] && !addr) report(wr ? "write after write (token)" : "read after write (token)", i, pc, x.wpc);
      if (wr) {
         for (int p = 1; p < NP; p++) if (p != e && x.rs[p] > done[p] && !(lenient && issued[p] + 1 - x.rs[p] > maxdep(p) - 1)) report("write after read (other pipe)", i, pc, x.rpc);
         for (int k = 0; k < 2; k++) if (x.rtok[k] >= 0 && x.rt[k] > src_done[x.rtok[k]]) report("write after read (token)", i, pc, x.rpc);
      }
   }
   void record(int i, bool wr, gen_pipe e, int tok, int pc) {
      if (i < 0 || i >= NB) return; B &x = b[i];
      if (wr) { memset(&x, 0, sizeof x); x.wt = x.rtok[0] = x.rtok[1] = -1; x.wpc = pc; if (tok >= 0) { x.wt = tok; x.wi = inst_no[tok]; } else { x.wp = e; x.ws = issued[e]; } }
      else { x.rpc = pc; if (tok >= 0) { x.rt[1] = x.rt[0]; x.rtok[1] = x.rtok[0]; x.rt[0] = inst_no[tok]; x.rtok[0] = tok; } else if (e) x.rs[e] = issued[e]; }
   }
};
