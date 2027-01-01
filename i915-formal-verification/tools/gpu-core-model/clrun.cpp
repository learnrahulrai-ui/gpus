/* clrun <job file>: runs kernels made by Intel's official compiler in the model.
 *  -p platform  -t trace  -z check waits (scoreboard)  -k name  -a print every kernel */
#include <getopt.h>
#include <stdlib.h>
#include "util/macros.h"
#include "util/ralloc.h"
#include "dev/intel_device_info.h"
#include "compiler/gen/gen_helpers.h"
#include "eu.h"
static struct intel_device_info devinfo;
struct Rd { const uint8_t *p, *e; uint32_t u() { uint32_t v; memcpy(&v, p, 4); p += 4; return v; } std::vector<uint8_t> v() { uint32_t n = u(); std::vector<uint8_t> r(p, p + n); p += n; return r; } };
int main(int argc, char **argv)
{
   const char *plat = "bmg", *only = NULL, *outf = NULL; bool trace = false, haz = false, all = false; int o; int wg = 32;
   while ((o = getopt(argc, argv, "p:tzk:aw:o:")) != -1) switch (o) { case 'p': plat = optarg; break; case 't': trace = true; break; case 'z': haz = true; break; case 'k': only = optarg; break; case 'o': outf = optarg; break; case 'a': all = true; break; case 'w': wg = atoi(optarg); break; }
   int id = intel_device_name_to_pci_device_id(plat); if (id < 0 || !intel_get_device_info_from_pci_id(id, &devinfo)) { printf("platform?\n"); return 2; }
   FILE *f = fopen(argv[optind], "rb"); if (!f) { perror(argv[optind]); return 2; } std::vector<uint8_t> b; { char t[65536]; size_t n; while ((n = fread(t, 1, sizeof t, f)) > 0) b.insert(b.end(), t, t + n); } fclose(f);
   Rd r = {b.data(), b.data() + b.size()}; unsigned n = r.u(), good = 0, wrong = 0, odd = 0; uint64_t steps = 0;
   for (unsigned k = 0; k < n; k++) {
      std::vector<uint8_t> nm = r.v(); std::string name(nm.begin(), nm.end()); unsigned simd = r.u(), grf = r.u(); auto code = r.v(), inl = r.v(), ind = r.v(), in = r.v(), pre = r.v(), want = r.v(); if (only && name != only) continue;
      { size_t q = 0; for (;;) { if (q + 8 > code.size()) break; uint32_t w; memcpy(&w, &code[q], 4); size_t z = w >> 29 & 1 ? 8 : 16; if (q + z > code.size()) break; q += z; } code.resize(q); } /* padding at the end may hold half an instruction */
      void *ctx = ralloc_context(NULL); gen_decode_params dp = {}; dp.devinfo = &devinfo; dp.raw_bytes = code.data(); dp.raw_bytes_size = code.size(); dp.mem_ctx = ctx;
      if (!gen_decode(&dp)) { printf("%s DECODE failed\n", name.c_str()); odd++; ralloc_free(ctx); continue; }
      { /* a jmpi distance counts bytes of the stored form, in which many instructions are half as long */
         std::vector<int> off; size_t q = 0; while ((int)off.size() < dp.num_insts && q + 8 <= code.size()) { uint32_t w; memcpy(&w, &code[q], 4); off.push_back(q); q += w >> 29 & 1 ? 8 : 16; }
         for (int i = 0; i < dp.num_insts; i++) if (dp.insts[i].opcode == GEN_OP_JMPI && dp.insts[i].src[0].file == GEN_IMM) { int t = off[i] + (int32_t)dp.insts[i].src[0].imm, j = 0; while (j < (int)off.size() && off[j] != t) j++; if (j == (int)off.size()) printf("%s jmpi into the middle\n", name.c_str()); dp.insts[i].src[0].imm = (uint32_t)((j - i) * 16); } }
      static Eu eu; std::vector<uint8_t> out = pre; std::string err; int at = -1;
      for (unsigned t = 0; t < wg / simd && err.empty(); t++) {
         Haz hz; eu.hz = haz ? &hz : nullptr; eu.trace = trace; eu.max_grf = grf; eu.p.assign(dp.insts, dp.insts + dp.num_insts); eu.init(&devinfo, simd, simd == 32 ? ~0u : (1u << simd) - 1);
         uint32_t r0[16] = {}; eu.ind_base = r0[0] = 0x4000; r0[2] = t; r0[5] = 0; memcpy(eu.grf, r0, eu.G); memset(eu.grf + eu.G, 0, eu.G); memcpy(eu.grf + eu.G, inl.data(), inl.size() < eu.G ? inl.size() : eu.G); eu.ind = ind;
         eu.mem.clear(); eu.mem.push_back({0x100000000ull, in, "input", true}); eu.mem.push_back({0x300000000ull, out, "output", false}); eu.mem.push_back({0x500000000ull, std::vector<uint8_t>(1 << 20, 0xcd), "private", false});
         eu.run(2000000); steps += eu.steps; err = eu.err; at = eu.err_ip; out = eu.mem[1].d;
      }
      if (outf) { FILE *g = fopen(outf, "wb"); fwrite(out.data(), 1, out.size(), g); fclose(g); }
      if (!err.empty()) { odd++; printf("%s simd%u MODEL %s at %d: ", name.c_str(), simd, err.c_str(), at); if (at >= 0 && at < dp.num_insts) gen_print_inst(&devinfo, stdout, &dp.insts[at], GEN_PRINT_TRANSLATED_SENDS); printf("\n"); }
      else if (out != want) { wrong++; unsigned i = 0; while (out[i] == want[i]) i++; unsigned c = 0; for (unsigned j = 0; j < out.size(); j++) c += out[j] != want[j]; printf("%s simd%u WRONG first at output %u byte %u: got %02x want %02x, %u bytes differ\n", name.c_str(), simd, i / 256, i % 256, out[i], want[i], c); }
      else { good++; if (all) printf("%s ok\n", name.c_str()); }
      ralloc_free(ctx);
   }
   printf("RESULT good %u wrong %u model %u steps %llu\n", good, wrong, odd, (unsigned long long)steps); return wrong || odd;
}
