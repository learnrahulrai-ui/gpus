/* Compile a compute shader written in GLSL (as SPIR-V), run the machine code on
 * the model in eu.h and print what it stores.
 *
 *   glslangValidator --target-env vulkan1.3 -o a.spv a.comp
 *   glsl a.spv [-p bmg|lnl|ptl] [-w 16|32] [-b (old compiler)] [-d (print code)] [-h/-H (check waits)]
 *
 * Memory: input words at 0x100000000, output at 0x300000000, use
 * GL_EXT_buffer_reference in the shader to reach them.
 */
#include <getopt.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "compiler/brw/brw_compiler.h"
#include "compiler/brw/brw_nir.h"
#include "compiler/gen/gen.h"
#include "compiler/spirv/nir_spirv.h"
#include "compiler/spirv/spirv_info.h"
#include "dev/intel_debug.h"
#include "dev/intel_device_info.h"
#include "nir_builder.h"
#include "util/ralloc.h"
extern "C" {
#include "compiler/jay/jay.h"
}
#include "eu.h"

static void nolog(void *, unsigned *, const char *, ...) {}
int main(int argc, char **argv)
{
   const char *plat = "bmg"; bool old = false, dump = false, trace = false, pn = false; int simd = 0, haz = 0, words = 0; unsigned mul = 1, add = 0; uint32_t dispatch = ~0u; int c; bool rnd = false; const char *infile = NULL;
   while ((c = getopt(argc, argv, "p:w:bdvhHno:m:a:rD:i:")) != -1) switch (c) { case 'p': plat = optarg; break; case 'w': simd = atoi(optarg); break; case 'b': old = true; break; case 'd': dump = true; break; case 'v': trace = true; break; case 'h': haz = 2; break; case 'H': haz = 1; break; case 'n': pn = true; break; case 'o': words = atoi(optarg); break; case 'm': mul = strtoul(optarg, 0, 0); break; case 'a': add = strtoul(optarg, 0, 0); break; case 'r': rnd = true; break; case 'D': dispatch = strtoul(optarg, 0, 0); break; case 'i': infile = optarg; break; }
   FILE *f = fopen(argv[optind], "rb"); if (!f) { perror(argv[optind]); return 1; } std::vector<uint32_t> spv; uint32_t w; while (fread(&w, 4, 1, f) == 1) spv.push_back(w); fclose(f);
   glsl_type_singleton_init_or_ref();
   static struct intel_device_info devinfo;
   if (!intel_get_device_info_from_pci_id(intel_device_name_to_pci_device_id(plat), &devinfo)) return 1;
   devinfo.mem_alignment = 4096;
   process_intel_debug_variable();
   void *ctx = ralloc_context(NULL);
   brw_compiler *compiler = brw_compiler_create(ctx, &devinfo); compiler->shader_debug_log = compiler->shader_perf_log = nolog;
   static struct spirv_capabilities caps; memset(&caps, 1, sizeof caps);
   struct spirv_to_nir_options so = {}; so.environment = NIR_SPIRV_VULKAN; so.capabilities = &caps;
   so.ubo_addr_format = nir_address_format_32bit_index_offset; so.ssbo_addr_format = nir_address_format_32bit_index_offset;
   so.phys_ssbo_addr_format = nir_address_format_64bit_global; so.push_const_addr_format = nir_address_format_logical; so.shared_addr_format = nir_address_format_32bit_offset;
   so.min_ubo_alignment = 64; so.min_ssbo_alignment = 4;
   nir_shader *nir = spirv_to_nir(spv.data(), spv.size(), NULL, MESA_SHADER_COMPUTE, "main", &so, &compiler->nir_options[MESA_SHADER_COMPUTE]);
   if (!nir) return 1;
   ralloc_steal(ctx, nir);
   /* like vk_spirv_to_nir() and anv */
   NIR_PASS(_, nir, nir_lower_variable_initializers, nir_var_function_temp);
   NIR_PASS(_, nir, nir_lower_returns);
   NIR_PASS(_, nir, nir_inline_functions);
   NIR_PASS(_, nir, nir_opt_copy_prop);
   NIR_PASS(_, nir, nir_opt_constant_folding);
   NIR_PASS(_, nir, nir_opt_deref);
   nir_remove_non_cmat_call_entrypoints(nir);
   NIR_PASS(_, nir, nir_lower_variable_initializers, (nir_variable_mode)~0);
   NIR_PASS(_, nir, nir_split_per_member_structs);
   NIR_PASS(_, nir, nir_remove_dead_variables, (nir_variable_mode)(nir_var_shader_in | nir_var_shader_out | nir_var_system_value), NULL);
   NIR_PASS(_, nir, nir_propagate_invariant, false);
   nir_opt_access_options ao = {}; ao.is_vulkan = true; NIR_PASS(_, nir, nir_opt_access, &ao);
   brw_nir_select_divergence_options(compiler, nir, !old);
   struct brw_nir_compiler_opts o = {};
   brw_preprocess_nir(compiler, nir, &o);
   NIR_PASS(_, nir, nir_opt_barrier_modes);
   NIR_PASS(_, nir, nir_opt_acquire_release_barriers, SCOPE_QUEUE_FAMILY);
   NIR_PASS(_, nir, nir_lower_explicit_io, nir_var_mem_global, nir_address_format_64bit_global);
   if (!nir->info.shared_memory_explicit_layout) NIR_PASS(_, nir, nir_lower_vars_to_explicit_types, nir_var_mem_shared, glsl_get_natural_size_align_bytes);
   NIR_PASS(_, nir, nir_lower_explicit_io, nir_var_mem_shared, nir_address_format_32bit_offset);
   if (simd) nir->info.min_subgroup_size = nir->info.max_subgroup_size = nir->info.api_subgroup_size = simd;
   nir_shader_gather_info(nir, nir_shader_get_entrypoint(nir));
   if (pn) nir_print_shader(nir, stdout);
   struct intel_cs_dispatch_params dp0 = {};
   NIR_PASS(_, nir, brw_nir_lower_cs_intrinsics, &devinfo, &dp0);
   static union brw_any_prog_key key; memset(&key, 0, sizeof key);
   intel_shader_bin *bin; char *err = NULL;
   if (old) { struct brw_compile_params p = {}; p.mem_ctx = ctx; p.nir = nir; p.key = &key.base; p.cs.dispatch = dp0; bin = (intel_shader_bin *)brw_compile(compiler, &p); err = p.error_str; }
   else { struct jay_compile_params p = {}; p.mem_ctx = ctx; p.nir = nir; p.key = &key; p.error_str = &err; p.cs.dispatch = dp0; bin = jay_compile(&devinfo, &p); }
   if (!bin) { printf("compile failed: %s\n", err ? err : "?"); return 1; }
   if (dump) { gen_print_params pp = {}; pp.devinfo = &devinfo; pp.fp = stdout; pp.raw_bytes = bin->code; pp.raw_bytes_size = bin->code_size; pp.validate = true; gen_print(&pp); }
   gen_decode_params dp = {}; dp.devinfo = &devinfo; dp.raw_bytes = bin->code; dp.raw_bytes_size = bin->code_size; dp.mem_ctx = ctx;
   if (!gen_decode(&dp)) { printf("decode failed\n"); return 1; }
   unsigned W = simd ? simd : 32;
   static Eu eu; eu.init(&devinfo, W, dispatch & (W == 32 ? ~0u : (1u << W) - 1)); eu.max_grf = 256; eu.trace = trace;
   static Haz hz; if (haz) { hz.reset(&devinfo); hz.strict = haz - 1; eu.hz = &hz; }
   eu.p.assign(dp.insts, dp.insts + dp.num_insts);
   { unsigned r = 1; for (int c = 0; c < 3; c++) if (dp0.generate_local_id & (1 << c)) { for (unsigned l = 0; l < W; l++) { uint16_t v = c ? 0 : l; memcpy(&eu.grf[64 * r + 2 * l], &v, 2); } r++; } } /* local ids from the walker */
   std::vector<uint8_t> in(1 << 20), out(1 << 20, 0xee); uint32_t x = 12345;
   for (unsigned i = 0; i < in.size() / 4; i++) { uint32_t v; if (rnd) { x ^= x << 13; x ^= x >> 17; x ^= x << 5; v = x; } else v = i * mul + add; memcpy(&in[i * 4], &v, 4); }
   if (infile) { FILE *g = fopen(infile, "r"); unsigned v, i = 0; while (g && fscanf(g, "%i", &v) == 1) memcpy(&in[4 * i++], &v, 4); if (g) fclose(g); }
   eu.mem.push_back({0x100000000ull, in, "input", true}); eu.mem.push_back({0x300000000ull, out, "output", false});
   bool ok = eu.run(4000000);
   printf("%s simd%u, %d instructions: %s\n", old ? "brw" : "jay", W, dp.num_insts, ok ? "ran" : eu.err.c_str());
   auto &O = eu.mem[1].d; unsigned n = words ? words : W;
   for (unsigned i = 0; i < n; i++) { uint32_t v; memcpy(&v, &O[4 * i], 4); printf("%s%08x", i % 8 ? " " : i ? "\n   " : "   ", v); } printf("\n");
   return ok ? 0 : 2;
}
