/* walk <listing with hex bytes>...: take machine code printed by the driver
 * (INTEL_DEBUG=hex), walk through it on random paths and report register reads
 * and writes which are not covered by a wait. Values are not computed: flags
 * get random contents, all other data is ignored.
 *   -p platform  -n paths per shader  -S (a skipped send does wait)  -A (also check a0)  -v
 */
#include <getopt.h>
#include <map>
#include <string>
#include <vector>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "compiler/gen/gen.h"
#include "compiler/gen/gen_helpers.h"
#include "util/macros.h"
#include "dev/intel_debug.h"
#include "dev/intel_device_info.h"
#include "util/ralloc.h"
#include "haz.h"

static struct intel_device_info devinfo;
struct Rng { uint64_t s; uint32_t next() { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return (uint32_t)(s >> 16); } unsigned n(unsigned k) { return next() % k; } };
typedef std::vector<std::pair<int, uint8_t>> Fp;
static unsigned tsz(gen_reg_type t) { t = t == GEN_TYPE_UV ? GEN_TYPE_UW : t == GEN_TYPE_V ? GEN_TYPE_W : t == GEN_TYPE_VF ? GEN_TYPE_F : t; return 1u << (t & GEN_TYPE_SIZE_MASK); }

static bool same_flag_ok = true;
struct Walk {
   std::vector<gen_inst> p; unsigned width; uint32_t disp; int pcip[32]; int pc; uint16_t flag[8]; Haz hz; Rng r; bool strict_a0 = false, lenient = true; int strict = 1; std::string msg; int at = -1, vs = -1; bool taken_drains = true;
   std::vector<int> trace;
   uint32_t lanes(int ip) { uint32_t m = 0; for (unsigned i = 0; i < width; i++) if (((disp >> i) & 1) && pcip[i] == ip) m |= 1u << i; return m; }
   int tgt(const gen_inst &I, int s) { return pc + (int32_t)I.src[s].imm / 16; }
   void adv(uint32_t en, int n) { for (unsigned i = 0; i < width; i++) if ((en >> i) & 1) pcip[i] = n; }
   uint16_t rf() { unsigned k = r.n(10); return k < 4 ? 0xffff : k < 8 ? 0 : (uint16_t)r.next(); }
   uint32_t fl(unsigned nr, unsigned sub, unsigned off, unsigned n, bool uniform32) { uint32_t m = 0; for (unsigned c = 0; c < n; c++) { unsigned b = sub * 16 + off + c; if (b < 32 && ((flag[nr * 2 + b / 16] >> (b % 16)) & 1)) m |= 1u << c; } return m; }
   uint32_t pred(const gen_inst &I) {
      if (I.pred_control == GEN_PREDICATE_NONE) return ~0u;
      unsigned n = I.exec_size; uint32_t f = fl(I.flag_nr, I.flag_subnr, I.chan_offset, n, false), full = n == 32 ? ~0u : (1u << n) - 1;
      if (I.pred_control == GEN_PREDICATE_NORMAL) return (I.pred_inv ? ~f : f) & full;
      if (I.pred_inv) f = ~f & full;
      if (I.pred_control == GEN_PREDICATE_XE2_ANY) return f ? ~0u : 0;
      return f == full ? ~0u : 0;
   }
   void operand(const gen_inst &I, const gen_operand &o, int s, uint32_t en, Fp &out) {
      if (o.file == GEN_IMM) return; unsigned n = tsz(o.type), w = o.region.width ? o.region.width : 1;
      if (o.indirect) { out.push_back({Haz::index(GEN_ARF, GEN_ARF_ADDRESS, 2 * (o.subnr & 15)), 2}); return; }
      if (o.file == GEN_ARF && (o.nr & 0xf0) != GEN_ARF_ACCUMULATOR && (o.nr & 0xf0) != GEN_ARF_FLAG && (o.nr & 0xf0) != GEN_ARF_ADDRESS && (o.nr & 0xf0) != GEN_ARF_SCALAR) return;
      for (unsigned c = 0; c < I.exec_size; c++) if ((en >> c) & 1) { int off = s < 0 ? c * o.region.hstride * n : s == 2 ? c * o.region.hstride * n : ((c / w) * o.region.vstride + (c % w) * o.region.hstride) * n; int ix = Haz::index(o.file, o.nr, o.subnr + off); if (ix >= 0) out.push_back({ix, (uint8_t)n}); }
   }
   bool step(bool verbose) {
      const gen_inst &I = p[pc]; at = pc; uint32_t all = lanes(pc); uint32_t en = I.no_mask ? ~0u : all >> I.chan_offset; if (I.exec_size < 32) en &= (1u << I.exec_size) - 1;
      bool ctl = I.opcode == GEN_OP_IF || I.opcode == GEN_OP_ELSE || I.opcode == GEN_OP_ENDIF || I.opcode == GEN_OP_BREAK || I.opcode == GEN_OP_CONTINUE || I.opcode == GEN_OP_WHILE || I.opcode == GEN_OP_HALT;
      bool snd = I.opcode == GEN_OP_SEND || I.opcode == GEN_OP_SENDC, sel = I.opcode == GEN_OP_SEL; Fp rd, wr;
      if (I.opcode == GEN_OP_JMPI || I.opcode == GEN_OP_CALL || I.opcode == GEN_OP_RET || I.opcode == GEN_OP_GOTO || I.opcode == GEN_OP_JOIN) { msg = "?opcode"; return false; }
      uint32_t pm = pred(I); bool shot = !ctl && I.opcode != GEN_OP_SYNC && !(sel ? en : en & pm); uint32_t sm = 0; if (I.opcode == GEN_OP_SYNC) sm = I.src[0].file == GEN_IMM ? (uint32_t)I.src[0].imm : ~0u;
      if (verbose) { printf("%4d [%08x%s] ", pc, all, shot ? " skipped" : ""); gen_print_inst(&devinfo, stdout, &I, GEN_PRINT_TRANSLATED_SENDS); printf("\n"); }
      hz.wait(I, shot, sm);
      if (!snd && I.pred_control != GEN_PREDICATE_NONE) for (unsigned c = 0; c < I.exec_size; c += 8) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_FLAG + I.flag_nr, (I.flag_subnr * 16 + I.chan_offset + c) / 8), 1});
      int next = pc + 1;
      if (ctl) {
         uint32_t e2 = all, t = e2 & (pm << I.chan_offset), nt = e2 & ~(pm << I.chan_offset); if (I.pred_control == GEN_PREDICATE_NONE) { t = e2; nt = 0; }
         switch (I.opcode) {
         case GEN_OP_IF: adv(t, pc + 1); adv(nt, tgt(I, 0)); if (!lanes(pc + 1)) next = tgt(I, 0); break;
         case GEN_OP_ELSE: adv(e2, tgt(I, 1)); if (!lanes(pc + 1)) next = tgt(I, 0); break;
         case GEN_OP_ENDIF: adv(e2, pc + 1); if (!lanes(pc + 1)) next = tgt(I, 0); break;
         case GEN_OP_BREAK: adv(t, tgt(I, 1) + 1); adv(nt, pc + 1); if (!lanes(pc + 1)) next = tgt(I, 0); break;
         case GEN_OP_CONTINUE: adv(t, tgt(I, 1)); adv(nt, pc + 1); if (!lanes(pc + 1)) next = tgt(I, 0); break;
         case GEN_OP_WHILE: adv(t, tgt(I, 0)); adv(nt, pc + 1); if (t) next = tgt(I, 0); break;
         case GEN_OP_HALT: adv(t, tgt(I, 1)); adv(nt, pc + 1); if (!lanes(pc + 1)) next = tgt(I, 0); break;
         default: break;
         }
      } else {
         if (!shot && snd) {
            unsigned L0 = gen_inst_send_src0_len(&I), L1 = I.send.ex_desc_is_reg ? I.send.src1_len : gen_inst_send_src1_len(&devinfo, &I), R = I.send.desc_is_reg ? 0 : gen_inst_send_dst_len(&devinfo, &I);
            auto span = [](Fp &o, int base, unsigned n) { while (n) { unsigned k = MIN2(n, 64u); o.push_back({base, (uint8_t)k}); base += k; n -= k; } };
            uint32_t w = en & pm; int s0 = I.src[0].nr * 64, s1 = I.src[1].nr * 64, dd = I.dst.nr * 64; bool g0 = I.src[0].file == GEN_GRF, g1 = I.src[1].file == GEN_GRF, gd = I.dst.file == GEN_GRF && !I.send.eot; bool done = false;
            unsigned sw = I.exec_size < 16 ? 16 : I.exec_size;
            if (!I.send.desc_is_reg && (I.send.sfid == GEN_SFID_UGM || I.send.sfid == GEN_SFID_SLM || I.send.sfid == GEN_SFID_TGM)) {
               gen_lsc_desc d = gen_lsc_desc_decode(&devinfo, I.send.desc_imm); static const unsigned vl[] = {1, 2, 3, 4, 8, 16, 32, 64}, rs[] = {1, 2, 4, 8, 4, 4, 4}; bool st = d.op == LSC_OP_STORE || d.op == LSC_OP_STORE_CMASK, ld = d.op == LSC_OP_LOAD || d.op == LSC_OP_LOAD_CMASK;
               unsigned r = rs[d.data_size];
               if (d.transpose && (st || ld)) { unsigned nb = vl[d.vect_size] * r; if (g0) span(rd, s0, d.addr_size == LSC_ADDR_SIZE_A64 ? 8 : 4); if (st && g1) span(rd, s1, MIN2(L1 * 64, nb)); if (st && !g1 && L0 > 1) span(rd, s0 + 64, nb); if (ld && gd) span(wr, dd, MIN2(R * 64, nb)); done = true; }
               else if ((st || ld) && I.send.sfid != GEN_SFID_TGM) { /* only the lanes which take part */
                  unsigned a = d.addr_size == LSC_ADDR_SIZE_A64 ? 8 : 4, cr = (sw * r + 63) / 64, dl = st ? L1 : R; for (unsigned c = 0; c < I.exec_size; c++) if ((w >> c) & 1) { if (g0) span(rd, s0 + c * a, a); for (unsigned k = 0; k * cr < dl; k++) { if (st && g1) span(rd, s1 + k * cr * 64 + c * r, r); if (ld && gd) span(wr, dd + k * cr * 64 + c * r, r); } } done = true; }
            }
            if (!done) { unsigned c4 = sw * 4 / 64; auto pl = [&](int base, unsigned L) { if (L % c4 == 0 && I.exec_size > 1 && I.send.sfid == GEN_SFID_TGM) { for (unsigned k = 0; k < L / c4; k++) for (unsigned c = 0; c < I.exec_size; c++) if ((w >> c) & 1) span(rd, base + k * c4 * 64 + c * 4, 4); } else span(rd, base, L * 64); }; if (g0) pl(s0, L0); if (g1) pl(s1, L1);
               /* results of samplers and images: lanes of 32 bits (or 16) */
               unsigned cr = sw * 4 / 64; if (gd && I.send.sfid != GEN_SFID_MESSAGE_GATEWAY) { if (R % cr == 0 && I.exec_size > 1) { for (unsigned k = 0; k < R / cr; k++) for (unsigned c = 0; c < I.exec_size; c++) if ((w >> c) & 1) span(wr, dd + k * cr * 64 + c * 4, 4); } else span(wr, dd, R * 64); } }
            if (I.send.ex_desc_is_reg) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ADDRESS, I.send.ex_desc_subnr), 4}); if (I.send.desc_is_reg) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ADDRESS, 0), 4});
         } else if (!shot && I.opcode != GEN_OP_SYNC && I.opcode != GEN_OP_NOP) {
            uint32_t w = sel ? en : en & pm; int ns = gen_inst_num_sources(&devinfo, &I);
            for (int s = 0; s < ns && s < 3; s++) operand(I, I.src[s], s, w, rd);
            if (I.opcode == GEN_OP_MACL || I.opcode == GEN_OP_MACH || I.opcode == GEN_OP_MAC) for (unsigned c = 0; c < I.exec_size; c++) rd.push_back({Haz::index(GEN_ARF, GEN_ARF_ACCUMULATOR, c * 4), 4});
            if (!I.dst.indirect) operand(I, I.dst, -1, w, wr);
            if (I.cmod != GEN_CONDITION_NONE && I.opcode != GEN_OP_SEL && I.opcode != GEN_OP_CSEL) {
               for (unsigned c = 0; c < I.exec_size; c += 8) wr.push_back({Haz::index(GEN_ARF, GEN_ARF_FLAG + I.flag_nr, (I.flag_subnr * 16 + I.chan_offset + c) / 8), 1});
               uint16_t v = rf(); for (unsigned c = 0; c < I.exec_size; c++) if ((w >> c) & 1) { unsigned b = I.flag_subnr * 16 + I.chan_offset + c, x = c % 16; if (I.chan_offset && c == 0 && r.n(3)) v = flag[I.flag_nr * 2] ; if (b < 32) { uint16_t &F = flag[I.flag_nr * 2 + b / 16]; F = (F & ~(1u << (b % 16))) | (((v >> x) & 1) << (b % 16)); } }
            }
            if (I.dst.file == GEN_ARF && (I.dst.nr & 0xf0) == GEN_ARF_FLAG) { unsigned b0 = (I.dst.nr & 15) * 2 + I.dst.subnr / 2; uint16_t v = rf(); if (I.src[0].file == GEN_IMM) { memcpy(&flag[b0], &I.src[0].imm, tsz(I.dst.type) >= 4 ? 4 : 2); } else if (I.src[0].file == GEN_ARF && (I.src[0].nr & 0xf0) == GEN_ARF_FLAG && I.opcode == GEN_OP_MOV) { unsigned s0 = (I.src[0].nr & 15) * 2 + I.src[0].subnr / 2; flag[b0] = flag[s0]; if (tsz(I.dst.type) >= 4) flag[b0 + 1] = flag[s0 + 1]; } else { flag[b0] = v; if (tsz(I.dst.type) >= 4) flag[b0 + 1] = v; } }
         }
         adv(all, pc + 1);
      }
      gen_pipe e = ctl ? GEN_PIPE_INT : hz.exec_pipe(I); int tok = -1; if (ctl) { for (auto &x : rd) for (int k = 0; k < x.second; k++) hz.access(x.first + k, false, e, at); rd.clear(); }
      for (auto &x : rd) for (int k = 0; k < x.second; k++) hz.access(x.first + k, false, e, at);
      for (auto &x : wr) for (int k = 0; k < x.second; k++) hz.access(x.first + k, true, e, at);
      if (e) hz.issued[e]++;
      if (snd && !I.send.eot && !shot && (I.swsb.mode & GEN_SBID_SET)) { tok = I.swsb.sbid; hz.inst_no[tok]++; }
      if (e || tok >= 0) { for (auto &x : rd) for (int k = 0; k < x.second; k++) hz.record(x.first + k, false, e, tok, at); for (auto &x : wr) for (int k = 0; k < x.second; k++) hz.record(x.first + k, true, e, tok, at); }
      if (snd && I.send.eot) { pc = -1; return true; }
      if (ctl && next != pc + 1 && taken_drains) hz.drain();
      pc = next; if (hz.bad) { msg = hz.msg; return false; }
      return pc < (int)p.size();
   }
   /* returns true when a missing wait is found */
   bool path(uint64_t seed, bool verbose) {
      r.s = seed * 0x9E3779B97F4A7C15ull + 77; for (int i = 0; i < 8; i++) r.next(); hz.reset(&devinfo); hz.strict = strict; hz.lenient = lenient; msg.clear(); for (auto &f : flag) f = rf(); disp = r.n(3) ? ~0u : (1u << (1 + r.n(width - 1))) - 1; for (int &x : pcip) x = 0; pc = 0;
      for (int n = 0; n < 30000 && pc >= 0; n++) if (!step(verbose)) break;
      return hz.bad;
   }
};

static Walk W0;
int main(int argc, char **argv)
{
   const char *plat = "bmg"; int c, paths = 40; bool rawonly = false; int only = 0; bool verbose = false; int strict = 1; bool a0 = false;
   while ((c = getopt(argc, argv, "p:n:SAvRTP:")) != -1) switch (c) { case 'p': plat = optarg; break; case 'n': paths = atoi(optarg); break; case 'S': strict = 0; break; case 'A': a0 = true; break; case 'R': rawonly = true; break; case 'P': only = atoi(optarg); break; case 'T': W0.lenient = false; break; case 'v': verbose = true; break; }
   if (!intel_get_device_info_from_pci_id(intel_device_name_to_pci_device_id(plat), &devinfo)) return 1;
   Walk &W = W0; W.strict = strict; int ok = 0, bad = 0, odd = 0;
   for (int a = optind; a < argc; a++) {
      FILE *f = fopen(argv[a], "r"); if (!f) continue; std::vector<uint8_t> b; std::vector<std::string> text; char l[4096]; W.width = 32;
      while (fgets(l, sizeof l, f)) {
         if (l[0] == ';') { char *s = strstr(l, "simd"); if (s) W.width = atoi(s + 4); continue; }
         uint8_t x[16]; int n = 0; char *q = l; while (n < 16 && isxdigit(q[0]) && isxdigit(q[1]) && q[2] == ' ') { x[n++] = strtoul(std::string(q, 2).c_str(), 0, 16); q += 3; }
         if (n == 8 || n == 16) { b.insert(b.end(), x, x + n); while (*q == ' ') q++; text.push_back(std::string(l + 48)); }
      }
      fclose(f); if (b.empty()) continue;
      void *ctx = ralloc_context(NULL); gen_decode_params dp = {}; dp.devinfo = &devinfo; dp.raw_bytes = b.data(); dp.raw_bytes_size = b.size(); dp.mem_ctx = ctx;
      if (!gen_decode(&dp)) { odd++; ralloc_free(ctx); continue; }
      W.p.assign(dp.insts, dp.insts + dp.num_insts); std::map<std::string, int> seen; bool any = false, strange = false;
      if (only) { W.path(only, true); printf("%s\n", W.msg.c_str()); return 0; }
      for (int s = 0; s < paths; s++) {
         if (W.path(s + 1, false)) { bool isa0 = strstr(W.msg.c_str(), " on a0") != NULL; if (isa0 && !a0) continue; if (rawonly && W.msg.compare(0, 16, "read after write")) continue; any = true; char k[64]; snprintf(k, sizeof k, "%s", W.msg.c_str()); if (seen[W.msg]++ == 0 && seen.size() <= 4) { printf("%s simd%u: %s (path %d)\n", argv[a], W.width, W.msg.c_str(), s + 1); int i, j; const char *z = strstr(W.msg.c_str(), "instruction "); if (z && sscanf(z, "instruction %d against instruction %d", &i, &j) == 2 && i < (int)text.size() && j < (int)text.size()) printf("     first: %s     later: %s", text[j].c_str(), text[i].c_str()); } if (verbose) { W.path(s + 1, true); return 0; } }
         if (W.msg == "?opcode") strange = true;
      }
      if (any) bad++; else if (strange) odd++; else ok++;
      ralloc_free(ctx);
   }
   printf("shaders ok %d, with missing waits %d, not understood %d\n", ok, bad, odd); return 0;
}
