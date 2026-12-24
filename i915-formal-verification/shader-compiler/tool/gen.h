/* Random programs: one description, two uses. build() turns it into NIR,
 * interp() computes what each lane must store. */
#pragma once
#include <random>
#include <vector>
#include "nir_builder.h"
#include "nir_constant_expressions.h"

struct Rng { uint64_t s; uint32_t next() { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return (uint32_t)(s >> 16); } unsigned n(unsigned k) { return next() % k; } bool p(unsigned pc) { return n(100) < pc; } };

enum SK { S_ALU, S_CONST, S_IF, S_LOOP, S_STORE, S_BREAK, S_CONT, S_LOAD, S_ULOAD, S_LANE, S_SUBGROUP, S_ALOAD, S_ASTORE };
struct Stmt { SK k; int dst = -1; nir_op op = nir_num_opcodes; unsigned bits = 32; int src[4] = {-1, -1, -1, -1}; uint64_t imm = 0; int slot = 0; unsigned iters = 0; int cvar = -1; int sub = 0; std::vector<Stmt> a, b; };
struct Var { unsigned bits; bool flt; };

static const uint64_t IN_BASE = 0x100000000ull, UNI_BASE = 0x200000000ull, OUT_BASE = 0x300000000ull, ARR_BASE = 0x400000000ull;
static const unsigned IN_STRIDE = 256, OUT_STRIDE = 1024, ARR_STRIDE = 256;

struct Opts { bool flt = false, cf = true, loops = true, subgroup = false, bits8 = true, bits16 = true, bits64 = true, arr = false; int nstmt = 20; int nvars = 12; std::vector<nir_op> only, no; bool noshuf = false; };

struct Program {
   std::vector<Var> vars; std::vector<Stmt> body; int nslots = 0; unsigned simd = 32; uint32_t dispatch = ~0u; Opts o;
};

static const nir_op int_ops[] = {
   nir_op_iadd, nir_op_iadd, nir_op_isub, nir_op_imul, nir_op_ineg, nir_op_iabs, nir_op_iand, nir_op_ior, nir_op_ixor, nir_op_inot,
   nir_op_ishl, nir_op_ishr, nir_op_ushr, nir_op_imin, nir_op_imax, nir_op_umin, nir_op_umax, nir_op_ieq, nir_op_ine, nir_op_ilt, nir_op_ige, nir_op_ult, nir_op_uge,
   nir_op_bcsel, nir_op_bcsel, nir_op_b2i32, nir_op_b2i16, nir_op_b2i8, nir_op_b2i64,
   nir_op_i2i8, nir_op_i2i16, nir_op_i2i32, nir_op_i2i64, nir_op_u2u8, nir_op_u2u16, nir_op_u2u32, nir_op_u2u64,
   nir_op_umul_high, nir_op_imul_high, nir_op_bit_count, nir_op_bitfield_reverse,
   nir_op_ufind_msb, nir_op_ifind_msb, nir_op_find_lsb, nir_op_ubitfield_extract, nir_op_ibitfield_extract, nir_op_bitfield_insert,
   nir_op_extract_u8, nir_op_extract_i8, nir_op_extract_u16, nir_op_extract_i16,
   nir_op_iadd_sat, nir_op_uadd_sat, nir_op_isub_sat, nir_op_usub_sat, nir_op_ihadd, nir_op_uhadd, nir_op_irhadd, nir_op_urhadd, nir_op_isign,
   nir_op_uabs_isub, nir_op_uabs_usub, nir_op_urol, nir_op_uror,
   nir_op_pack_64_2x32_split, nir_op_unpack_64_2x32_split_x, nir_op_unpack_64_2x32_split_y, nir_op_pack_32_2x16_split, nir_op_unpack_32_2x16_split_x, nir_op_unpack_32_2x16_split_y,
   nir_op_udiv, nir_op_idiv, nir_op_umod, nir_op_imod, nir_op_irem, nir_op_iand, nir_op_ior, nir_op_ixor, nir_op_inot,
   nir_op_umul_2x32_64, nir_op_imul_2x32_64, nir_op_sdot_4x8_iadd, nir_op_udot_4x8_uadd, nir_op_sudot_4x8_iadd,
};
static const nir_op flt_ops[] = { nir_op_fadd, nir_op_fsub, nir_op_fmul, nir_op_fneg, nir_op_fabs, nir_op_fsat, nir_op_fmin, nir_op_fmax, nir_op_flt, nir_op_fge, nir_op_feq, nir_op_fneu, nir_op_ffloor, nir_op_fceil, nir_op_ftrunc, nir_op_fround_even, nir_op_ffma, nir_op_bcsel, nir_op_b2f32, nir_op_fsign, nir_op_ffract, nir_op_b2f16, nir_op_f2f32, nir_op_f2f16, nir_op_i2f32, nir_op_u2f32, nir_op_i2f16, nir_op_u2f16 };

struct Gen {
   Rng &r; Program &P; int depth = 0, loopdepth = 0;
   Gen(Rng &r, Program &P) : r(r), P(P) {}
   int pick(unsigned bits, bool flt) { std::vector<int> c; for (int i = 0; i < (int)P.vars.size(); i++) if (P.vars[i].bits == bits && P.vars[i].flt == flt) c.push_back(i); if (c.empty()) return -1; return c[r.n(c.size())]; }
   uint64_t rnd(unsigned bits) {
      uint64_t m = bits == 64 ? ~0ull : (1ull << bits) - 1; uint64_t v;
      switch (r.n(9)) { case 0: v = 0; break; case 1: v = 1; break; case 2: v = ~0ull; break; case 3: v = 1ull << (bits - 1); break; case 4: v = (1ull << (bits - 1)) - 1; break;
      case 5: v = r.n(70); break; case 6: v = 1ull << r.n(bits); break; case 7: v = -(int64_t)r.n(40); break; default: v = ((uint64_t)r.next() << 32) | r.next(); }
      return v & m; }
   uint64_t rndf(unsigned bits) { static const float t[] = {0.0f, 1.0f, -1.0f, 0.5f, 2.0f, 3.0f, -0.25f, 100.0f, 0.1f, 1e10f, 65504.0f, -7.75f, 1.5f, 2.5f}; float f = r.p(70) ? t[r.n(14)] : (float)((int)r.n(20001) - 10000) / 16.0f; if (bits == 16) return _mesa_float_to_half(f); if (bits == 32) { uint32_t u; memcpy(&u, &f, 4); return u; } double d = f; uint64_t u; memcpy(&u, &d, 8); return u; }
   Stmt constant() { Stmt s; s.k = S_CONST; s.dst = r.n(P.vars.size()); auto &v = P.vars[s.dst]; s.imm = v.flt ? rndf(v.bits) : v.bits == 1 ? r.n(2) : rnd(v.bits); return s; }
   bool alu(Stmt &s) {
      bool f = P.o.flt && r.p(50);
      nir_op op;
      if (!P.o.only.empty()) op = P.o.only[r.n(P.o.only.size())];
      else op = f ? flt_ops[r.n(sizeof flt_ops / sizeof *flt_ops)] : int_ops[r.n(sizeof int_ops / sizeof *int_ops)];
      for (nir_op x : P.o.no) if (x == op) return false;
      const nir_op_info *info = &nir_op_infos[op];
      static const unsigned bs[] = {8, 16, 32, 64, 32, 32};
      unsigned un = bs[r.n(6)];
      if ((op == nir_op_urol || op == nir_op_uror) && un < 32) un = 32;
      if (op == nir_op_ufind_msb || op == nir_op_ifind_msb || op == nir_op_find_lsb || op == nir_op_bit_count || op == nir_op_bitfield_reverse || op == nir_op_umul_high || op == nir_op_imul_high) un = 32;
      if ((op == nir_op_extract_u16 || op == nir_op_extract_i16) && un < 32) un = 32;
      if (f && un == 8) un = 16;
      if (f && un == 64 && !nir_alu_type_get_type_size(info->output_type)) un = 32;
      bool any = false; for (unsigned i = 0; i < info->num_inputs; i++) if (!nir_alu_type_get_type_size(info->input_types[i])) any = true;
      auto ty = [&](nir_alu_type t) { unsigned b = nir_alu_type_get_type_size(t); return b ? b : un; };
      auto fl = [&](nir_alu_type t) { return nir_alu_type_get_base_type(t) == nir_type_float; };
      if (op == nir_op_i2i8 || op == nir_op_i2i16 || op == nir_op_i2i32 || op == nir_op_i2i64) { if (un >= nir_alu_type_get_type_size(info->output_type)) return false; }
      if (op == nir_op_u2u8 || op == nir_op_u2u16 || op == nir_op_u2u32 || op == nir_op_u2u64 || op == nir_op_f2f32 || op == nir_op_f2f16) { if (un == nir_alu_type_get_type_size(info->output_type)) return false; }
      if (nir_alu_type_get_base_type(info->input_types[0]) == nir_type_bool && info->num_inputs == 1) un = 1;
      s.k = S_ALU; s.op = op; s.bits = any || !nir_alu_type_get_type_size(info->output_type) ? un : 32;
      bool selflt = op == nir_op_bcsel && f;
      unsigned ob = ty(info->output_type); bool of = selflt ? true : fl(info->output_type);
      if (nir_alu_type_get_base_type(info->output_type) == nir_type_bool) ob = 1;
      s.dst = pick(ob, of); if (s.dst < 0) return false;
      for (unsigned i = 0; i < info->num_inputs; i++) { if (info->input_sizes[i] > 1) return false; unsigned b = ty(info->input_types[i]); bool ff = (selflt && i > 0) ? true : fl(info->input_types[i]); if (nir_alu_type_get_base_type(info->input_types[i]) == nir_type_bool) b = 1; s.src[i] = pick(b, ff); if (s.src[i] < 0) return false; }
      if (op == nir_op_extract_u8 || op == nir_op_extract_i8 || op == nir_op_extract_u16 || op == nir_op_extract_i16) { s.src[1] = -2; unsigned lim = (op == nir_op_extract_u8 || op == nir_op_extract_i8) ? un / 8 : un / 16; s.imm = r.n(lim); }
      if (op == nir_op_extract_u8 || op == nir_op_extract_i8) { if (un < 16) return false; }
      return true;
   }
   void block(std::vector<Stmt> &out, int n) {
      while (n-- > 0) {
         Stmt s; unsigned c = r.n(100);
         if (P.o.cf && c < 7 && depth < 3) { int v = pick(1, false); if (v < 0) continue; s.k = S_IF; s.src[0] = v; depth++; block(s.a, 1 + r.n(5)); if (r.p(60)) block(s.b, 1 + r.n(5)); depth--; }
         else if (P.o.cf && P.o.loops && c < 10 && depth < 2 && loopdepth < 2) { s.k = S_LOOP; s.iters = 1 + r.n(4); depth++; loopdepth++; block(s.a, 2 + r.n(6)); loopdepth--; depth--; }
         else if (loopdepth && c < 18) { int v = pick(1, false); if (v < 0) continue; s.k = r.p(60) ? S_BREAK : S_CONT; s.src[0] = v; }
         else if (c < 25) s = constant();
         else if (P.o.subgroup && c < 38) { if (!subgroup(s)) continue; }
         else if (P.o.arr && c < 48) { s.k = r.p(50) ? S_ALOAD : S_ASTORE; s.src[0] = pick(32, false); int v = r.n(P.vars.size()); if (P.vars[v].bits == 1) continue; if (s.k == S_ALOAD) s.dst = v; else s.src[1] = v; if (s.src[0] < 0) continue; }
         else if (c < 50 && P.nslots < 20) { s.k = S_STORE; s.src[0] = r.n(P.vars.size()); s.slot = P.nslots++; }
         else if (!alu(s)) continue;
         out.push_back(s);
      }
   }
   bool subgroup(Stmt &s) {
      s.k = S_SUBGROUP; s.sub = r.n(10);
      if (P.o.noshuf && s.sub == 4) return false;
      int v = r.n(P.vars.size()); auto &V = P.vars[v];
      switch (s.sub) {
      case 0: case 1: { int c = pick(1, false); if (c < 0) return false; s.src[0] = c; s.dst = pick(1, false); return true; } /* vote any, all */
      case 2: { s.src[0] = pick(1, false); s.dst = pick(32, false); return s.src[0] >= 0 && s.dst >= 0; } /* ballot */
      case 3: { s.src[0] = v; s.dst = pick(V.bits, V.flt); return true; } /* read_first */
      case 4: { if (V.bits == 1) return false; s.src[0] = v; s.src[1] = pick(32, false); s.dst = pick(V.bits, V.flt); return s.src[1] >= 0; } /* shuffle, index & (simd-1) */
      case 5: { s.src[0] = v; s.imm = r.n(P.simd); s.dst = pick(V.bits, V.flt); return true; } /* broadcast */
      case 6: case 7: case 8: { if (V.bits == 1 || V.flt) return false; static const nir_op ro[] = {nir_op_iadd, nir_op_iand, nir_op_ior, nir_op_ixor, nir_op_imin, nir_op_imax, nir_op_umin, nir_op_umax}; s.op = ro[r.n(8)]; s.src[0] = v; s.dst = pick(V.bits, false); return true; } /* reduce, inclusive, exclusive scan */
      case 9: { s.src[0] = pick(32, false); s.dst = pick(1, false); return s.src[0] >= 0 && s.dst >= 0; } /* inverse ballot of a uniform value (read_first) */
      }
      return false;
   }
   void program() {
      static const unsigned bs[] = {32, 32, 1, 32, 16, 64, 1, 8, 32, 16, 64, 32, 1, 8, 32};
      for (int i = 0; i < P.o.nvars; i++) { Var v = {bs[i % 15], false}; if (v.bits == 8 && !P.o.bits8) v.bits = 32; if (v.bits == 16 && !P.o.bits16) v.bits = 32; if (v.bits == 64 && !P.o.bits64) v.bits = 32; P.vars.push_back(v); }
      if (P.o.flt) for (int i = 0; i < 6; i++) P.vars.push_back({i < 4 ? 32u : 16u, true});
      for (int i = 0; i < (int)P.vars.size(); i++) { Stmt s; unsigned c = r.n(10); auto &v = P.vars[i];
         s.dst = i; s.slot = i * 8; if (c < 6) s.k = S_LOAD; else if (c < 8) s.k = S_ULOAD; else if (c == 8 && v.bits == 32 && !v.flt) s.k = S_LANE; else { s.k = S_CONST; s.imm = v.flt ? rndf(v.bits) : v.bits == 1 ? r.n(2) : rnd(v.bits); }
         P.body.push_back(s); }
      block(P.body, P.o.nstmt);
      for (int i = 0; i < (int)P.vars.size(); i++) { Stmt s; s.k = S_STORE; s.src[0] = i; s.slot = P.nslots++; P.body.push_back(s); }
   }
};

/* ---------- NIR ---------- */
struct Build {
   nir_builder *b; Program &P; std::vector<nir_variable *> v; nir_def *lane;
   Build(nir_builder *b, Program &P) : b(b), P(P) {}
   static const glsl_type *ty(unsigned bits, bool f) { switch (bits) { case 1: return glsl_bool_type(); case 8: return glsl_uint8_t_type(); case 16: return f ? glsl_float16_t_type() : glsl_uint16_t_type(); case 64: return glsl_uint64_t_type(); default: return f ? glsl_float_type() : glsl_uint_type(); } }
   nir_def *g(int i) { return nir_load_var(b, v[i]); }
   void s(int i, nir_def *d) { nir_store_var(b, v[i], d, 1); }
   nir_def *addr(uint64_t base, unsigned stride, unsigned off) { return nir_iadd(b, nir_imm_int64(b, base + off), nir_u2u64(b, nir_imul_imm(b, lane, stride))); }
   nir_def *ld(nir_def *a, unsigned bits) { if (bits == 1) return nir_ine_imm(b, nir_iand_imm(b, nir_load_global(b, 1, 32, a, .align_mul = 4), 1), 0); return nir_load_global(b, 1, bits, a, .align_mul = bits / 8); }
   void st(nir_def *a, nir_def *x) { if (x->bit_size == 1) x = nir_b2i32(b, x); nir_store_global(b, x, a, .align_mul = x->bit_size / 8u); }
   void run() { lane = nir_load_subgroup_invocation(b); for (auto &V : P.vars) v.push_back(nir_local_variable_create(b->impl, ty(V.bits, V.flt), "v")); block(P.body); }
   void block(std::vector<Stmt> &B) { for (auto &x : B) stmt(x); }
   void stmt(Stmt &x) {
      switch (x.k) {
      case S_CONST: s(x.dst, P.vars[x.dst].bits == 1 ? nir_imm_bool(b, x.imm) : nir_imm_intN_t(b, x.imm, P.vars[x.dst].bits)); break;
      case S_LOAD: s(x.dst, ld(addr(IN_BASE, IN_STRIDE, x.slot), P.vars[x.dst].bits)); break;
      case S_ULOAD: s(x.dst, ld(nir_imm_int64(b, UNI_BASE + x.slot), P.vars[x.dst].bits)); break;
      case S_LANE: s(x.dst, lane); break;
      case S_ALU: { nir_def *a[4] = {}; for (unsigned i = 0; i < nir_op_infos[x.op].num_inputs; i++) a[i] = x.src[i] == -2 ? nir_imm_intN_t(b, x.imm, nir_alu_type_get_type_size(nir_op_infos[x.op].input_types[i]) ? nir_alu_type_get_type_size(nir_op_infos[x.op].input_types[i]) : x.bits) : g(x.src[i]); for (unsigned i = 0; i < nir_op_infos[x.op].num_inputs; i++) { unsigned q = nir_alu_type_get_type_size(nir_op_infos[x.op].input_types[i]); if (q && q != a[i]->bit_size) printf("op %s src %u is %u bits, wants %u\n", nir_op_infos[x.op].name, i, a[i]->bit_size, q); } s(x.dst, nir_build_alu(b, x.op, a[0], a[1], a[2], a[3])); break; }
      case S_STORE: st(addr(OUT_BASE, OUT_STRIDE, x.slot * 8), g(x.src[0])); break;
      case S_IF: nir_push_if(b, g(x.src[0])); block(x.a); if (!x.b.empty()) { nir_push_else(b, NULL); block(x.b); } nir_pop_if(b, NULL); break;
      case S_LOOP: { nir_variable *i = nir_local_variable_create(b->impl, glsl_uint_type(), "i"); nir_store_var(b, i, nir_imm_int(b, 0), 1); nir_loop *L = nir_push_loop(b); nir_loop_add_continue_construct(L); { nir_def *c = nir_load_var(b, i); nir_break_if(b, nir_uge_imm(b, c, x.iters)); nir_store_var(b, i, nir_iadd_imm(b, c, 1), 1); block(x.a); } nir_pop_loop(b, NULL); break; }
      case S_BREAK: nir_break_if(b, g(x.src[0])); break;
      case S_CONT: nir_push_if(b, g(x.src[0])); nir_jump(b, nir_jump_continue); nir_pop_if(b, NULL); break;
      case S_ALOAD: s(x.dst, ld(nir_iadd(b, addr(ARR_BASE, ARR_STRIDE, 0), nir_u2u64(b, nir_imul_imm(b, nir_iand_imm(b, g(x.src[0]), 15), 8))), P.vars[x.dst].bits)); break;
      case S_ASTORE: st(nir_iadd(b, addr(ARR_BASE, ARR_STRIDE, 0), nir_u2u64(b, nir_imul_imm(b, nir_iand_imm(b, g(x.src[0]), 15), 8))), g(x.src[1])); break;
      case S_SUBGROUP: { nir_def *a = g(x.src[0]); nir_def *d = NULL;
         switch (x.sub) { case 0: d = nir_vote_any(b, 1, a); break; case 1: d = nir_vote_all(b, 1, a); break; case 2: d = nir_ballot(b, 1, 32, a); break; case 3: d = nir_read_first_invocation(b, a); break;
         case 4: d = nir_shuffle(b, a, nir_iand_imm(b, g(x.src[1]), P.simd - 1)); break; case 5: d = nir_read_invocation(b, a, nir_imm_int(b, x.imm)); break;
         case 6: d = nir_reduce(b, a, .reduction_op = x.op); break; case 7: d = nir_inclusive_scan(b, a, .reduction_op = x.op); break; case 8: d = nir_exclusive_scan(b, a, .reduction_op = x.op); break;
         case 9: d = nir_inverse_ballot(b, nir_read_first_invocation(b, a)); break; }
         s(x.dst, d); break; }
      }
   }
};

/* ---------- reference ---------- */
struct Interp {
   Program &P; unsigned W; unsigned mode; std::vector<uint8_t> &in, &uni; std::vector<uint8_t> arr; std::vector<uint8_t> out; std::vector<uint8_t> outvalid;
   std::vector<std::vector<nir_const_value>> v; std::vector<std::vector<uint8_t>> bad; bool give_up = false; std::vector<uint32_t> brk, cont; std::vector<uint8_t> arrbad;
   Interp(Program &P, unsigned mode, std::vector<uint8_t> &in, std::vector<uint8_t> &uni, std::vector<uint8_t> &a) : P(P), W(P.simd), mode(mode), in(in), uni(uni), arr(a) {
      out.assign(32 * OUT_STRIDE, 0xee); outvalid.assign(out.size(), 0); arrbad.assign(arr.size(), 0); v.resize(P.vars.size()); bad.resize(P.vars.size()); for (auto &x : v) { x.resize(32); memset(x.data(), 0, sizeof(nir_const_value) * 32); } for (auto &x : bad) x.assign(32, 1); }
   static nir_const_value mk(uint64_t x, unsigned bits) { return nir_const_value_for_raw_uint(x, bits); }
   static uint64_t raw(nir_const_value c, unsigned bits) { return bits == 1 ? c.b : nir_const_value_as_uint(c, bits); }
   nir_const_value rd(std::vector<uint8_t> &m, unsigned a, unsigned bits) { uint64_t x = 0; unsigned n = bits == 1 ? 4 : bits / 8; memcpy(&x, &m[a], n); return mk(bits == 1 ? x & 1 : x, bits); }
   uint32_t live(uint32_t m) { for (auto x : brk) m &= ~x; for (auto x : cont) m &= ~x; return m; }
   uint32_t block(std::vector<Stmt> &B, uint32_t m) { for (auto &x : B) { m = live(m); if (!m || give_up) return m; stmt(x, m); } return live(m); }
   void stmt(Stmt &x, uint32_t m) {
#define LANES for (unsigned l = 0; l < W; l++) if ((m >> l) & 1)
      switch (x.k) {
      case S_CONST: LANES { v[x.dst][l] = mk(x.imm, P.vars[x.dst].bits); bad[x.dst][l] = 0; } break;
      case S_LOAD: LANES { v[x.dst][l] = rd(in, l * IN_STRIDE + x.slot, P.vars[x.dst].bits); bad[x.dst][l] = 0; } break;
      case S_ULOAD: LANES { v[x.dst][l] = rd(uni, x.slot, P.vars[x.dst].bits); bad[x.dst][l] = 0; } break;
      case S_LANE: LANES { v[x.dst][l] = mk(l, 32); bad[x.dst][l] = 0; } break;
      case S_ALU: LANES { nir_const_value a[4], *pa[4], d; memset(&d, 0, sizeof d); bool bd = false; for (unsigned i = 0; i < nir_op_infos[x.op].num_inputs; i++) { if (x.src[i] == -2) a[i] = mk(x.imm, nir_alu_type_get_type_size(nir_op_infos[x.op].input_types[i]) ? nir_alu_type_get_type_size(nir_op_infos[x.op].input_types[i]) : x.bits); else { a[i] = v[x.src[i]][l]; bd |= bad[x.src[i]][l]; } pa[i] = &a[i]; }
            if (x.op == nir_op_bcsel) { bd = bad[x.src[0]][l] || bad[a[0].b ? x.src[1] : x.src[2]][l]; }
            uint16_t po = 0; nir_eval_const_opcode(x.op, &d, &po, 1, x.bits, pa, mode); if (x.op == nir_op_ffract && nir_const_value_as_float(d, x.bits) >= 1.0) bd = true; v[x.dst][l] = d; bad[x.dst][l] = bd || po; } break;
      case S_STORE: LANES { unsigned bits = P.vars[x.src[0]].bits; uint64_t r = raw(v[x.src[0]][l], bits); unsigned n = bits == 1 ? 4 : bits / 8; memcpy(&out[l * OUT_STRIDE + x.slot * 8], &r, n); memset(&outvalid[l * OUT_STRIDE + x.slot * 8], bad[x.src[0]][l] ? 2 : 1, n); } break;
      case S_IF: { uint32_t t = 0; LANES { if (bad[x.src[0]][l]) { give_up = true; return; } if (v[x.src[0]][l].b) t |= 1u << l; } if (t) block(x.a, t); if (m & ~t) block(x.b, m & ~t); break; }
      case S_LOOP: { brk.push_back(0); cont.push_back(0); for (unsigned i = 0; i < x.iters; i++) { cont.back() = 0; if (!block(x.a, m) && !(m & ~brk.back())) break; if (give_up) break; } brk.pop_back(); cont.pop_back(); break; }
      case S_BREAK: LANES { if (bad[x.src[0]][l]) { give_up = true; return; } if (v[x.src[0]][l].b) brk.back() |= 1u << l; } break;
      case S_CONT: LANES { if (bad[x.src[0]][l]) { give_up = true; return; } if (v[x.src[0]][l].b) cont.back() |= 1u << l; } break;
      case S_ALOAD: LANES { if (bad[x.src[0]][l]) { give_up = true; return; } unsigned bits = P.vars[x.dst].bits, a = l * ARR_STRIDE + (raw(v[x.src[0]][l], 32) & 15) * 8; v[x.dst][l] = rd(arr, a, bits); bool bd = false; for (unsigned k = 0; k < bits / 8; k++) bd |= arrbad[a + k]; bad[x.dst][l] = bd; } break;
      case S_ASTORE: LANES { if (bad[x.src[0]][l]) { give_up = true; return; } unsigned bits = P.vars[x.src[1]].bits, a = l * ARR_STRIDE + (raw(v[x.src[0]][l], 32) & 15) * 8; uint64_t r = raw(v[x.src[1]][l], bits); memcpy(&arr[a], &r, bits / 8); double fv = P.vars[x.src[1]].flt ? nir_const_value_as_float(v[x.src[1]][l], bits) : 1; bool nn = isnan(fv) || fv == 0; memset(&arrbad[a], nn || bad[x.src[1]][l], bits / 8); } break;
      case S_SUBGROUP: { unsigned bits = P.vars[x.src[0]].bits; auto &A = v[x.src[0]]; std::vector<nir_const_value> d(32); bool bd = false; LANES bd |= bad[x.src[0]][l]; std::vector<uint8_t> pb(32, bd); unsigned first = __builtin_ctz(m);
         auto red = [&](nir_const_value p, nir_const_value q) { nir_const_value *pa[4] = {&p, &q}, d; memset(&d, 0, sizeof d); uint16_t po = 0; nir_eval_const_opcode(x.op, &d, &po, 1, bits, pa, mode); return d; };
         auto ident = [&]() { return nir_alu_binop_identity(x.op, bits); };
         switch (x.sub) {
         case 0: { bool a = false; LANES a |= A[l].b; LANES d[l] = mk(a, 1); break; } case 1: { bool a = true; LANES a &= A[l].b; LANES d[l] = mk(a, 1); break; }
         case 2: { uint32_t a = 0; LANES a |= (uint32_t)A[l].b << l; LANES d[l] = mk(a, 32); break; } case 3: LANES d[l] = A[first]; LANES pb[l] = bad[x.src[0]][first]; break;
         case 4: LANES { if (bad[x.src[1]][l]) { pb[l] = 1; continue; } unsigned i = raw(v[x.src[1]][l], 32) & (W - 1); d[l] = A[i]; pb[l] = !((m >> i) & 1) || bad[x.src[0]][i]; } break;
         case 5: LANES { d[l] = A[x.imm]; pb[l] = !((m >> x.imm) & 1) || bad[x.src[0]][x.imm]; } break;
         case 6: { nir_const_value a = ident(); LANES a = red(a, A[l]); LANES d[l] = a; break; } case 7: { nir_const_value a = ident(); LANES { a = red(a, A[l]); d[l] = a; } break; } case 8: { nir_const_value a = ident(); LANES { d[l] = a; a = red(a, A[l]); } break; }
         case 9: { uint32_t a = raw(A[first], 32); bool bb = bad[x.src[0]][first]; LANES { d[l] = mk((a >> l) & 1, 1); pb[l] = bb; } break; } }
         LANES { v[x.dst][l] = d[l]; bad[x.dst][l] = pb[l]; } break; }
      }
   }
   void run() { block(P.body, P.dispatch & (W == 32 ? ~0u : (1u << W) - 1)); }
};
