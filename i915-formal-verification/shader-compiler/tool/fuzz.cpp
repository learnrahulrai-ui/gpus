#include <functional>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#include <getopt.h>
#include <sys/resource.h>
#include "compiler/brw/brw_compiler.h"
#include "compiler/brw/brw_nir.h"
#include "compiler/gen/gen.h"
#include "dev/intel_debug.h"
#include "dev/intel_device_info.h"
#include "nir_builder.h"
#include "util/ralloc.h"
extern "C" {
#include "compiler/jay/jay.h"
}
#include "eu.h"
#include "gen.h"

static void nolog(void *, unsigned *, const char *, ...) {}
static struct intel_device_info devinfo;
static const char *plat = "bmg";
static bool verbose = false, dump = false, use_brw = false;
static int force_simd = 0, haz = 0;
static Opts opts;

static nir_shader *make_nir(void *ctx, const brw_compiler *compiler, Program &P)
{
   nir_builder bb = nir_builder_init_simple_shader(MESA_SHADER_COMPUTE, &compiler->nir_options[MESA_SHADER_COMPUTE], "fuzz");
   nir_builder *b = &bb;
   ralloc_steal(ctx, b->shader);
   b->fp_math_ctrl = nir_fp_no_fast_math;
   auto &I = b->shader->info; I.internal = false;
   I.workgroup_size[0] = __builtin_popcount(P.dispatch & (P.simd == 32 ? ~0u : (1u << P.simd) - 1)); I.workgroup_size[1] = I.workgroup_size[2] = 1;
   I.min_subgroup_size = I.max_subgroup_size = I.api_subgroup_size = P.simd;
   I.float_controls_execution_mode = FLOAT_CONTROLS_DENORM_PRESERVE_FP16 | FLOAT_CONTROLS_DENORM_PRESERVE_FP32 | FLOAT_CONTROLS_DENORM_PRESERVE_FP64 | FLOAT_CONTROLS_ROUNDING_MODE_RTE_FP16 | FLOAT_CONTROLS_ROUNDING_MODE_RTE_FP32 | FLOAT_CONTROLS_ROUNDING_MODE_RTE_FP64;
   Build B(b, P); B.run();
   return b->shader;
}

static intel_shader_bin *compile(void *ctx, const brw_compiler *compiler, nir_shader *nir, char **err)
{
   nir_validate_shader(nir, "after build");
   NIR_PASS(_, nir, nir_lower_continue_constructs);
   NIR_PASS(_, nir, nir_lower_vars_to_ssa);
   if (dump) nir_print_shader(nir, stdout);
   brw_nir_select_divergence_options(compiler, nir, !use_brw);
   nir_shader_gather_info(nir, nir_shader_get_entrypoint(nir));
   struct brw_nir_compiler_opts o = {};
   brw_preprocess_nir(compiler, nir, &o);
   nir_shader_gather_info(nir, nir_shader_get_entrypoint(nir));
   struct intel_cs_dispatch_params dispatch = {};
   NIR_PASS(_, nir, brw_nir_lower_cs_intrinsics, &devinfo, &dispatch);
   static union brw_any_prog_key key; memset(&key, 0, sizeof key);
   if (use_brw) {
      struct brw_compile_params p = {}; p.mem_ctx = ctx; p.nir = nir; p.key = &key.base; p.cs.dispatch = dispatch;
      intel_shader_bin *bin = (intel_shader_bin *)brw_compile(compiler, &p); *err = p.error_str; return bin;
   }
   struct jay_compile_params p = {}; p.mem_ctx = ctx; p.nir = nir; p.key = &key; p.error_str = err; p.cs.dispatch = dispatch;
   return jay_compile(&devinfo, &p);
}

/* 0 ok, 1 mismatch, 2 not comparable, 3 simulator problem */
struct Case { Program P; std::vector<uint8_t> in, uni, arr; };

static void make_case(uint64_t seed, Case &C)
{
   Rng r = {seed * 0x9E3779B97F4A7C15ull + 0x1234567}; for (int i = 0; i < 10; i++) r.next();
   Program &P = C.P; P.o = opts; P.simd = force_simd ? force_simd : r.p(50) ? 32 : 16;
   P.dispatch = r.p(60) ? ~0u : (1u << (1 + r.n(P.simd - 1))) - 1;
   Gen g(r, P); g.program();
   C.in.resize(32 * IN_STRIDE); C.uni.resize(4096); C.arr.resize(32 * ARR_STRIDE);
   for (unsigned i = 0; i < C.in.size(); i += 8) { uint64_t v = r.p(50) ? g.rnd(32) | (g.rnd(32) << 32) : g.rnd(64); memcpy(&C.in[i], &v, 8); }
   for (unsigned i = 0; i < C.uni.size(); i += 8) { uint64_t v = r.p(50) ? g.rnd(32) | (g.rnd(32) << 32) : g.rnd(64); memcpy(&C.uni[i], &v, 8); }
   for (unsigned i = 0; i < C.arr.size(); i += 8) { uint64_t v = g.rnd(64); memcpy(&C.arr[i], &v, 8); }
   if (opts.flt) for (int i = 0; i < (int)P.vars.size(); i++) if (P.vars[i].flt) { for (int l = 0; l < 32; l++) { uint64_t v = g.rndf(P.vars[i].bits); memcpy(&C.in[l * IN_STRIDE + i * 8], &v, P.vars[i].bits / 8); } uint64_t v = g.rndf(P.vars[i].bits); memcpy(&C.uni[i * 8], &v, P.vars[i].bits / 8); }
}

static int check(Case &C, const brw_compiler *compiler, std::string &msg)
{
   Program &P = C.P; auto &in = C.in; auto &uni = C.uni; auto &arr = C.arr;
   void *ctx = ralloc_context(NULL);
   nir_shader *nir = make_nir(ctx, compiler, P);
   unsigned mode = nir->info.float_controls_execution_mode;
   Interp ref(P, mode, in, uni, arr); ref.run();
   char *err = NULL;
   intel_shader_bin *bin = compile(ctx, compiler, nir, &err);
   if (!bin) { msg = std::string("compile failed: ") + (err ? err : "?"); ralloc_free(ctx); return 3; }
   if (dump) { gen_print_params pp = {}; pp.devinfo = &devinfo; pp.fp = stdout; pp.raw_bytes = bin->code; pp.raw_bytes_size = bin->code_size; gen_print(&pp); }
   gen_decode_params dp = {}; dp.devinfo = &devinfo; dp.raw_bytes = bin->code; dp.raw_bytes_size = bin->code_size; dp.mem_ctx = ctx;
   if (!gen_decode(&dp)) { msg = "decode failed"; ralloc_free(ctx); return 3; }
   static Eu eu; eu.mem.clear();
   eu.init(&devinfo, P.simd, P.dispatch & (P.simd == 32 ? ~0u : (1u << P.simd) - 1));
   eu.max_grf = 256; eu.trace = verbose;
   static Haz hz; if (haz) { hz.reset(&devinfo); hz.strict = haz - 1; eu.hz = &hz; } else eu.hz = nullptr;
   eu.p.assign(dp.insts, dp.insts + dp.num_insts);
   eu.mem.push_back({IN_BASE, in, "input", true}); eu.mem.push_back({UNI_BASE, uni, "uniform", true});
   eu.mem.push_back({OUT_BASE, std::vector<uint8_t>(32 * OUT_STRIDE, 0xee), "output", false}); eu.mem.push_back({ARR_BASE, arr, "array", false});
   bool ok = eu.run(400000);
   int rc = 0; char b[600];
   if (ref.give_up) rc = 2;
   else if (!ok) { snprintf(b, sizeof b, "simulator: %s at instruction %d", eu.err.c_str(), eu.err_ip); msg = b; rc = 3; }
   else {
      auto &O = eu.mem[2].d; int bad = 0;
      std::vector<int> sv(P.nslots, -1); std::vector<const Stmt *> st; std::function<void(std::vector<Stmt> &)> walk = [&](std::vector<Stmt> &B) { for (auto &x : B) { if (x.k == S_STORE) sv[x.slot] = x.src[0]; walk(x.a); walk(x.b); } }; walk(P.body);
      for (unsigned l = 0; l < P.simd && bad < 4; l++) for (int s = 0; s < P.nslots && bad < 4; s++) {
         if (sv[s] < 0) continue; auto &V = P.vars[sv[s]]; unsigned n = V.bits == 1 ? 4 : V.bits / 8; unsigned o = l * OUT_STRIDE + s * 8;
         if (ref.outvalid[o] == 2) continue;
         uint64_t a = 0, e = 0; memcpy(&a, &O[o], n); memcpy(&e, &ref.out[o], n);
         if (a == e) continue;
         if (V.flt && ref.outvalid[o]) { double x = V.bits == 16 ? _mesa_half_to_float(a) : V.bits == 32 ? uif(a) : 0, y = V.bits == 16 ? _mesa_half_to_float(e) : V.bits == 32 ? uif(e) : 0; if ((isnan(x) && isnan(y)) || (x == 0 && y == 0)) continue; }
         snprintf(b, sizeof b, "lane %u slot %d (var %d, %u bit%s): got 0x%llx expected 0x%llx%s; ", l, s, sv[s], V.bits, V.flt ? " float" : "", (unsigned long long)a, (unsigned long long)e, ref.outvalid[o] ? "" : " (must not be written)"); msg += b; bad++;
      }
      auto &A = eu.mem[3].d; for (unsigned i = 0; i < A.size() && bad < 4; i++) if (!ref.arrbad[i] && A[i] != ref.arr[i]) { snprintf(b, sizeof b, "array byte lane %u +%u: got %02x expected %02x; ", i / ARR_STRIDE, i % ARR_STRIDE, A[i], ref.arr[i]); msg += b; bad++; }
      rc = bad ? 1 : 0;
   }
   snprintf(b, sizeof b, " [simd%u lanes %08x, %d instructions]", P.simd, eu.dispatch, dp.num_insts); msg += b;
   ralloc_free(ctx);
   return rc;
}


static const char *src_name(int v) { static char b[8][16]; static int k; k = (k + 1) % 8; if (v == -2) return "imm"; snprintf(b[k], 16, "v%d", v); return b[k]; }
static void print_block(const Program &P, const std::vector<Stmt> &B, int ind)
{
   for (auto &x : B) { printf("%*s", ind, ""); switch (x.k) {
      case S_CONST: printf("v%d = 0x%llx\n", x.dst, (unsigned long long)x.imm); break; case S_LOAD: printf("v%d = input%u[lane].%d\n", x.dst, P.vars[x.dst].bits, x.slot); break; case S_ULOAD: printf("v%d = uniform%u.%d\n", x.dst, P.vars[x.dst].bits, x.slot); break; case S_LANE: printf("v%d = lane\n", x.dst); break;
      case S_ALU: printf("v%d(%u) = %s", x.dst, P.vars[x.dst].bits, nir_op_infos[x.op].name); for (unsigned i = 0; i < nir_op_infos[x.op].num_inputs; i++) printf(" %s", src_name(x.src[i])); if (x.src[1] == -2) printf(" (imm %llu)", (unsigned long long)x.imm); printf("  [%u]\n", x.bits); break;
      case S_STORE: printf("out[lane].%d = v%d\n", x.slot, x.src[0]); break;
      case S_IF: printf("if v%d {\n", x.src[0]); print_block(P, x.a, ind + 3); if (!x.b.empty()) { printf("%*s} else {\n", ind, ""); print_block(P, x.b, ind + 3); } printf("%*s}\n", ind, ""); break;
      case S_LOOP: printf("loop %u {\n", x.iters); print_block(P, x.a, ind + 3); printf("%*s}\n", ind, ""); break; case S_BREAK: printf("break if v%d\n", x.src[0]); break; case S_CONT: printf("continue if v%d\n", x.src[0]); break;
      case S_ALOAD: printf("v%d = array[lane][v%d & 15]\n", x.dst, x.src[0]); break; case S_ASTORE: printf("array[lane][v%d & 15] = v%d\n", x.src[0], x.src[1]); break;
      case S_SUBGROUP: { static const char *n[] = {"vote_any", "vote_all", "ballot", "read_first", "shuffle", "broadcast", "reduce", "inclusive_scan", "exclusive_scan", "inverse_ballot(read_first)"}; printf("v%d(%u) = %s v%d", x.dst, P.vars[x.dst].bits, n[x.sub], x.src[0]); if (x.sub == 4) printf(" v%d", x.src[1]); if (x.sub == 5) printf(" lane %llu", (unsigned long long)x.imm); if (x.sub >= 6 && x.sub <= 8) printf(" %s", nir_op_infos[x.op].name); printf("\n"); break; } } }
}
/* run in a child, so that a crash of the compiler is an answer, too */
static int probe(Case &C)
{
   fflush(stdout); pid_t k = fork();
   if (!k) { freopen("/dev/null", "w", stderr); freopen("/dev/null", "w", stdout); void *ctx = ralloc_context(NULL); brw_compiler *c = brw_compiler_create(ctx, &devinfo); c->shader_debug_log = c->shader_perf_log = nolog; std::string m; _exit(10 + check(C, c, m)); }
   int w; waitpid(k, &w, 0); return WIFEXITED(w) ? WEXITSTATUS(w) - 10 : 100 + WTERMSIG(w);
}
static void all_blocks(std::vector<Stmt> &B, std::vector<std::vector<Stmt> *> &o) { o.push_back(&B); for (auto &x : B) { if (x.k == S_IF || x.k == S_LOOP) { all_blocks(x.a, o); all_blocks(x.b, o); } } }
static void reduce(uint64_t seed)
{
   Case C; make_case(seed, C); int want = probe(C); printf("seed %llu result %d\n", (unsigned long long)seed, want); if (want == 0 || want == 2) return;
   bool again = true;
   while (again) {
      again = false;
      std::vector<std::vector<Stmt> *> bl; all_blocks(C.P.body, bl);
      for (size_t bi = 0; bi < bl.size(); bi++) {
         for (int n = 8; n >= 1; n /= 2) for (int i = 0; i + n <= (int)bl[bi]->size();) {
            Case D = C; std::vector<std::vector<Stmt> *> dl; all_blocks(D.P.body, dl); auto &B = *dl[bi];
            B.erase(B.begin() + i, B.begin() + i + n);
            if (probe(D) == want) { C = D; again = true; bl.clear(); all_blocks(C.P.body, bl); if (bi >= bl.size()) goto next; } else i++;
         }
         for (int i = 0; i < (int)bl[bi]->size(); i++) { auto k = (*bl[bi])[i].k; if (k != S_IF && k != S_LOOP) continue; for (int side = 0; side < 2; side++) { Case D = C; std::vector<std::vector<Stmt> *> dl; all_blocks(D.P.body, dl); auto &B = *dl[bi]; std::vector<Stmt> in = side ? B[i].b : B[i].a; if (in.empty() && side) continue; B.erase(B.begin() + i); B.insert(B.begin() + i, in.begin(), in.end()); if (probe(D) == want) { C = D; again = true; goto next; } } }
         for (int i = 0; i < (int)bl[bi]->size(); i++) { auto &x = (*bl[bi])[i]; if (x.k == S_LOAD) { Case D = C; std::vector<std::vector<Stmt> *> dl; all_blocks(D.P.body, dl); (*dl[bi])[i].k = S_ULOAD; if (probe(D) == want) { C = D; bl.clear(); all_blocks(C.P.body, bl); } } }
      }
   next:;
      if (C.P.dispatch != ~0u) { Case D = C; D.P.dispatch = ~0u; if (probe(D) == want) { C = D; } }
      if (C.P.simd == 32) { Case D = C; D.P.simd = 16; if (probe(D) == want) { C = D; again = true; } }
   }
   printf("simd%u lanes %08x\n", C.P.simd, C.P.dispatch); print_block(C.P, C.P.body, 3);
   void *ctx = ralloc_context(NULL); brw_compiler *c = brw_compiler_create(ctx, &devinfo); c->shader_debug_log = c->shader_perf_log = nolog; std::string m; dump = true; fflush(stdout); int r = check(C, c, m); printf("result %d: %s\n", r, m.c_str());
}

int main(int argc, char **argv)
{
   uint64_t from = 1, count = 100; int c; bool nofork = false; uint64_t red = 0;
   std::string only;
   while ((c = getopt(argc, argv, "p:s:n:vdbw:fFLCgi:V:18a6o:Nr:hHXx:S")) != -1) switch (c) {
   case 'p': plat = optarg; break; case 's': from = strtoull(optarg, 0, 0); break; case 'n': count = strtoull(optarg, 0, 0); break; case 'v': verbose = true; break; case 'd': dump = true; break;
   case 'b': use_brw = true; break; case 'w': force_simd = atoi(optarg); break; case 'f': opts.flt = true; break; case 'C': opts.cf = false; break; case 'L': opts.loops = false; break; case 'g': opts.subgroup = true; break;
   case 'i': opts.nstmt = atoi(optarg); break; case 'V': opts.nvars = atoi(optarg); break; case '8': opts.bits8 = false; break; case '1': opts.bits16 = false; break; case '6': opts.bits64 = false; break; case 'a': opts.arr = true; break; case 'N': nofork = true; break; case 'h': haz = 1; break; case 'H': haz = 2; break; case 'X': haz = 3; break; case 'r': red = strtoull(optarg, 0, 0); break;
   case 'S': opts.noshuf = true; break; case 'x': { for (int i = 0; i < nir_num_opcodes; i++) if (!strcmp(nir_op_infos[i].name, optarg)) opts.no.push_back((nir_op)i); break; }
   case 'o': { for (int i = 0; i < nir_num_opcodes; i++) if (!strcmp(nir_op_infos[i].name, optarg)) opts.only.push_back((nir_op)i); break; }
   }
   struct rlimit rl = {2ul << 30, 2ul << 30}; setrlimit(RLIMIT_AS, &rl);
   glsl_type_singleton_init_or_ref();
   if (!intel_get_device_info_from_pci_id(intel_device_name_to_pci_device_id(plat), &devinfo)) return 1;
   devinfo.mem_alignment = 4096;
   process_intel_debug_variable();
   if (red) { reduce(red); return 0; }
   uint64_t *cur = (uint64_t *)mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
   uint64_t *st = cur + 1; /* ok, bad, skip, sim, crash */
   uint64_t s = from, end = from + count;
   auto work = [&]() {
      void *ctx = ralloc_context(NULL); brw_compiler *compiler = brw_compiler_create(ctx, &devinfo); compiler->shader_debug_log = compiler->shader_perf_log = nolog;
      uint64_t stop = nofork || s + 150 > end ? end : s + 150; for (; s < stop; s++) { *cur = s; std::string m; Case C; make_case(s, C); int r = check(C, compiler, m); st[r]++; if (r == 1) printf("BAD %llu %s\n", (unsigned long long)s, m.c_str()); else if (r == 3) printf("SIM %llu %s\n", (unsigned long long)s, m.c_str()); fflush(stdout); }
   };
   if (nofork) { work(); }
   else while (s < end) {
      pid_t k = fork();
      if (!k) { if (!dump && !verbose) { freopen("/dev/null", "w", stderr); } work(); _exit(0); }
      int w; waitpid(k, &w, 0);
      if (WIFEXITED(w) && WEXITSTATUS(w) == 0) { s = *cur + 1; continue; }
      printf("CRASH %llu signal %d\n", (unsigned long long)*cur, WIFSIGNALED(w) ? WTERMSIG(w) : -WEXITSTATUS(w)); fflush(stdout); st[4]++; s = *cur + 1;
   }
   printf("seeds %llu..%llu on %s: ok %llu, BAD %llu, not comparable %llu, simulator %llu, crash %llu\n", (unsigned long long)from, (unsigned long long)end - 1, plat, (unsigned long long)st[0], (unsigned long long)st[1], (unsigned long long)st[2], (unsigned long long)st[3], (unsigned long long)st[4]);
   return 0;
}
