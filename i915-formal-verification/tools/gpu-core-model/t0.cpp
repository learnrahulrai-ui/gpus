#include <stdio.h>
#include <stdlib.h>
#include <string.h>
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
/* x = load; if (c) store(x); out = x + 1 */
static void nolog(void *, unsigned *, const char *, ...) {}
int main(int argc, char **argv)
{
   void *ctx = ralloc_context(NULL);
   glsl_type_singleton_init_or_ref();
   struct intel_device_info devinfo;
   int id = intel_device_name_to_pci_device_id(argc > 1 ? argv[1] : "bmg");
   if (!intel_get_device_info_from_pci_id(id, &devinfo)) { printf("no devinfo\n"); return 1; }
   devinfo.mem_alignment = 4096;
   process_intel_debug_variable();
   brw_compiler *compiler = brw_compiler_create(ctx, &devinfo); compiler->shader_debug_log = compiler->shader_perf_log = nolog;
   nir_builder bb = nir_builder_init_simple_shader(MESA_SHADER_COMPUTE, &compiler->nir_options[MESA_SHADER_COMPUTE], "t0");
   nir_builder *b = &bb;
   unsigned simd = argc > 2 ? atoi(argv[2]) : 32;
   auto &I = b->shader->info; I.internal = false;
   I.workgroup_size[0] = simd; I.workgroup_size[1] = 1; I.workgroup_size[2] = 1;
   I.min_subgroup_size = I.max_subgroup_size = I.api_subgroup_size = simd;
   nir_def *lane = nir_load_subgroup_invocation(b);
   nir_def *a = nir_iadd(b, nir_imm_int64(b, 0x100000000ull), nir_u2u64(b, nir_imul_imm(b, lane, 64)));
   nir_def *c = nir_load_global(b, 1, 32, nir_iadd_imm(b, a, 32), .align_mul = 4);
   nir_def *x = nir_load_global(b, 1, 32, a, .align_mul = 4);
   nir_def *off = nir_iadd_imm(b, a, 0x10000000);
   nir_def *old = nir_load_global(b, 1, 32, off, .align_mul = 4);
   nir_push_if(b, nir_ult(b, c, old));
   nir_store_global(b, x, off, .align_mul = 4);
   nir_pop_if(b, NULL);
   nir_store_global(b, nir_iadd(b, x, old), nir_iadd_imm(b, a, 0x20000000), .align_mul = 4);
   nir_shader *nir = b->shader;
   brw_nir_select_divergence_options(compiler, nir, true);
   nir_shader_gather_info(nir, nir_shader_get_entrypoint(nir));
   struct brw_nir_compiler_opts opts = {};
   brw_preprocess_nir(compiler, nir, &opts);
   nir_shader_gather_info(nir, nir_shader_get_entrypoint(nir));
   struct intel_cs_dispatch_params dispatch = {};
   NIR_PASS(_, nir, brw_nir_lower_cs_intrinsics, &devinfo, &dispatch);
   union brw_any_prog_key key; memset(&key, 0, sizeof key);
   char *err = NULL;
   struct jay_compile_params p2 = {}; p2.mem_ctx = ctx; p2.nir = nir; p2.key = &key; p2.error_str = &err; p2.cs.dispatch = dispatch;
   intel_shader_bin *bin = jay_compile(&devinfo, &p2);
   if (!bin) { printf("compile failed: %s\n", err ? err : "?"); return 1; }
   gen_print_params pp = {}; pp.devinfo = &devinfo; pp.fp = stdout; pp.raw_bytes = bin->code; pp.raw_bytes_size = bin->code_size; pp.validate = true;
   gen_print(&pp);
   return 0;
}
