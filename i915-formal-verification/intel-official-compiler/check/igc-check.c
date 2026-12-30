/* igc-check: small OpenCL kernels on a real Intel graphics chip, every answer compared with one calculated by the processor.
 * Build:  gcc -O2 -o igc-check igc-check.c -lOpenCL
 * Run:    ./igc-check
 * Nothing is installed or changed. Exit code 0: all right, 1: at least one wrong answer, 2: could not run. */
#define CL_TARGET_OPENCL_VERSION 200
#include <CL/cl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define N 1024
typedef uint64_t u64; typedef uint32_t u32; typedef uint16_t u16;
static u32 rol32(u32 x, u32 k) { k &= 31; return k ? x << k | x >> (32 - k) : x; }
static u64 rol64(u64 x, u64 k) { k &= 63; return k ? x << k | x >> (64 - k) : x; }
/* x, y: 64-bit input of this work-item; X: inputs of all; g: first item of its subgroup */
static u32 sw32(u32 v) { return v << 24 | (v << 8 & 0xff0000) | (v >> 8 & 0xff00) | v >> 24; }
static u64 e_sw32(const u64 *X, const u64 *Y, int i, int g) { return Y[i] & 1 ? sw32((u32)X[i]) : (u32)X[i]; }
static u64 e_swc(const u64 *X, const u64 *Y, int i, int g) { return sw32((u32)X[i]); }
static u64 e_sw16(const u64 *X, const u64 *Y, int i, int g) { u32 v = (u16)X[i]; return Y[i] & 1 ? (u16)(v << 8 | v >> 8) : v; }
static u64 e_sw4(const u64 *X, const u64 *Y, int i, int g) { u32 x = (u32)X[i], y = (u32)Y[i], v[4] = {x, y, x + y, x ^ y}; if (y & 1) for (int k = 0; k < 4; k++) v[k] = sw32(v[k]); return ((u64)v[0] << 32 | v[1]) + ((u64)v[2] << 32 | v[3]); }
static u64 e_ror(const u64 *X, const u64 *Y, int i, int g) { return rol32((u32)X[i], 32 - (u32)Y[i]); }
static u64 e_ror2(const u64 *X, const u64 *Y, int i, int g) { return rol32((u32)X[i], -(u32)Y[i]); }
static u64 e_rolneg(const u64 *X, const u64 *Y, int i, int g) { return rol32(-(u32)X[i], 7); }
static u64 e_rolabs(const u64 *X, const u64 *Y, int i, int g) { int32_t v = (int32_t)X[i]; return rol32(v < 0 ? -(u32)v : (u32)v, 7); }
static u64 e_rolneg64(const u64 *X, const u64 *Y, int i, int g) { return rol64(-X[i], 7); }
static u64 e_rol(const u64 *X, const u64 *Y, int i, int g) { return rol32((u32)X[i], (u32)Y[i]); }
static u64 e_xor(const u64 *X, const u64 *Y, int i, int g) { return X[i] ^ X[g]; }
static u64 e_and(const u64 *X, const u64 *Y, int i, int g) { return X[i] & (u64)(u32)Y[g]; }
static u64 e_add(const u64 *X, const u64 *Y, int i, int g) { return X[i] + X[g]; }
static u64 e_min(const u64 *X, const u64 *Y, int i, int g) { return Y[i] & 1 ? (u32)-(int32_t)(int16_t)X[i] : (u32)X[i]; }
static u64 e_msub(const u64 *X, const u64 *Y, int i, int g) { return Y[i] & 1 ? (u32)Y[i] - (u32)(int32_t)(int16_t)X[i] : (u32)X[i]; }
static u64 e_clu(const u64 *X, const u64 *Y, int i, int g) { int j = i ^ 1; return !(Y[i] & 1) ? (u32)X[i] : (u32)X[i] ^ (Y[j] & 1 ? (u32)X[j] : 0); }
static u64 e_cluc(const u64 *X, const u64 *Y, int i, int g) { return (u32)X[i] ^ (u32)X[i ^ 1]; }
static u64 rb(u64 v) { return (v & 0xff00ff00u) | ((v >> 16) & 0xff) | ((v & 0xff) << 16); }
static u64 e_rb(const u64 *X, const u64 *Y, int i, int g) { return Y[i] & 1 ? rb((u32)X[i]) : (u32)X[i]; }
static u64 e_hx(const u64 *X, const u64 *Y, int i, int g) { return Y[i] & 1 ? ((X[i] >> 32) | (X[i] << 32)) ^ Y[i] : X[i]; }
static u64 e_refill(const u64 *X, const u64 *Y, int i, int g) { u64 v = X[i]; for (u32 n = 0; n < (u32)(Y[i] & 3); n++) v = (v << 32) | (u32)(Y[i] >> (n + 2)); return v; }
static u64 e_b3d4(const u64 *X, const u64 *Y, int i, int g) { return (u32)((int8_t)(X[i] * 3) / 4); }
static u64 e_bzero(const u64 *X, const u64 *Y, int i, int g) { uint8_t p = (uint8_t)(X[i] * (Y[i] & 0xf0)); return (p == 0 ? 256 : 512) + p; }
static u64 e_s3d4(const u64 *X, const u64 *Y, int i, int g) { return (u32)((int16_t)(X[i] * 3) / 4); }
static u64 e_dot(const u64 *X, const u64 *Y, int i, int g) { return (u32)((int8_t)X[i] * (int8_t)Y[i] + (int8_t)(X[i] >> 8) * (int8_t)(Y[i] >> 8)); }
static u64 e_asat(const u64 *X, const u64 *Y, int i, int g) { int64_t v = (int64_t)X[i], r; return __builtin_add_overflow(v, v, &r) ? (v > 0 ? (u64)INT64_MAX : (u64)INT64_MIN) : (u64)r; }
static u64 e_lbyte(const u64 *X, const u64 *Y, int i, int g) { return (u32)X[g + 4] >> 8 & 0xff; }
static u64 e_lsub(const u64 *X, const u64 *Y, int i, int g) { return Y[i] - X[g]; }
static u64 e_ldot(const u64 *X, const u64 *Y, int i, int g) { int s = 0; for (int n = 0; n < 4; n++) s += (int8_t)(X[g + 4] >> 8 * n) * (int8_t)(Y[i] >> 8 * n); return (u32)s; }
static u64 e_pair(const u64 *X, const u64 *Y, int i, int g) { int j = (i & 511) * 2; return ((X[j + 1] >> 32 << 32) | X[j] >> 32) + 1; }
static u64 e_pairc(const u64 *X, const u64 *Y, int i, int g) { int j = (i & 511) * 2; return ((u64)(u32)X[j + 1] << 32 | (u32)X[j]) + 1; }
static u64 e_pic(const u64 *X, const u64 *Y, int i, int g) { return Y[i] + X[i]; }
/* last number: 1 = needs a fixed number of lanes, 2 = needs a picture P, whose element i is (lower X, upper X, upper Y, lower Y) */
/* a text which starts with '{' is a list of statements (it sets R[i] itself), all others are one expression */
#define SWAP_OF(v) "(" v " << 24) | ((" v " << 8) & 0xff0000u) | ((" v " >> 8) & 0xff00u) | (" v " >> 24)"
#define SWAP32 SWAP_OF("v")
static const struct { const char *name, *what, *expr; u64 (*f)(const u64 *, const u64 *, int, int); int sg; } T[] = {
   {"S1", "swap bytes of a 32-bit number inside 'if' (shifts)", "{ uint v = (uint)x; if (y & 1) { v = " SWAP32 "; R[i + 1024] = y; } R[i] = v; }", e_sw32, 0},
   {"S2", "same, written as_uchar4(v).s3210", "{ uint v = (uint)x; if (y & 1) { v = as_uint(as_uchar4(v).s3210); R[i + 1024] = y; } R[i] = v; }", e_sw32, 0},
   {"S3", "swap bytes of a 16-bit number inside 'if'", "{ ushort v = ((global const ushort *)X)[i * 4]; if (y & 1) { v = (ushort)((v << 8) | (v >> 8)); R[i + 1024] = y; } R[i] = v; }", e_sw16, 0},
   {"S4", "swap bytes of four 32-bit numbers inside 'if'", "{ uint a = (uint)x, b = (uint)y, c = a + b, d = a ^ b; if (y & 1) { a = " SWAP_OF("a") "; b = " SWAP_OF("b") "; c = " SWAP_OF("c") "; d = " SWAP_OF("d") "; } R[i] = ((ulong)a << 32 | b) + ((ulong)c << 32 | d); }", e_sw4, 0},
   {"S-control", "same byte swap without 'if'", "{ uint v = (uint)x; v = " SWAP32 "; R[i] = v; }", e_swc, 0},
   {"R1", "rotate right by y, written rotate(x, 32 - y)", "(ulong)rotate((uint)x, 32u - (uint)y)", e_ror, 0},
   {"R2", "rotate right by y, written rotate(x, -y)", "(ulong)rotate((uint)x, -(uint)y)", e_ror2, 0},
   {"R3", "rotate a negated number", "(ulong)rotate(-(uint)x, 7u)", e_rolneg, 0},
   {"R4", "rotate an absolute value", "(ulong)rotate(abs((int)x), 7u)", e_rolabs, 0},
   {"R5", "rotate a negated 64-bit number", "rotate(-x, 7ul)", e_rolneg64, 0},
   {"R-control", "plain rotate, no minus", "(ulong)rotate((uint)x, (uint)y)", e_rol, 0},
   {"B1", "x ^ (x of first lane), 64 bit", "x ^ sub_group_broadcast(x, 0u)", e_xor, 1},
   {"B2", "x & (mask of first lane), 64 bit", "x & (ulong)sub_group_broadcast((uint)y, 0u)", e_and, 1},
   {"B-control", "x + (x of first lane), 64 bit", "x + sub_group_broadcast(x, 0u)", e_add, 1},
   {"M1", "minus of a 16-bit number, used in two places inside 'if'", "{ int v = ((global const int *)X)[i * 2]; if (y & 1) { short q = (short)v; v = -q; R[i + 1024] = (ulong)(uint)(1 - q); } R[i] = (ulong)(uint)v; }", e_min, 0},
   {"M2", "same, 16-bit number is subtracted from another", "{ int v = ((global const int *)X)[i * 2]; if (y & 1) { short q = (short)v; v = (int)y - q; R[i + 1024] = (ulong)(uint)(100 - q); } R[i] = (ulong)(uint)v; }", e_msub, 0},
   {"M-control", "same as M1 without 'if'", "{ int v = (int)(y & 1 ? x : -(x & 0)); short q = (short)x; v = -q; R[i] = (ulong)(uint)(y & 1 ? v : (int)x); }", e_min, 0},
   {"C1", "xor over pairs of lanes, only some lanes enter the 'if'", "{ uint v = (uint)x; if (y & 1) v = sub_group_clustered_reduce_xor(v, 2u); R[i] = v; }", e_clu, 1},
   {"C-control", "same without 'if'", "{ uint v = (uint)x; v = sub_group_clustered_reduce_xor(v, 2u); R[i] = v; }", e_cluc, 1},
   {"P1", "swap red and blue of a pixel inside 'if'", "{ uint v = ((global const uint *)X)[i * 2]; if (y & 1) { v = as_uint(as_uchar4(v).zyxw); R[i + 1024] = y; } R[i] = v; }", e_rb, 0},
   {"P-control", "same without 'if'", "{ uint v = (uint)x, w = as_uint(as_uchar4(v).zyxw); R[i] = y & 1 ? w : v; }", e_rb, 0},
   {"H1", "swap halves of a 64-bit number and xor, inside 'if'", "{ ulong v = x; if (y & 1) { v = as_ulong(as_uint2(v).yx ^ as_uint2(y)); R[i + 1024] = y; } R[i] = v; }", e_hx, 0},
   {"H2", "shift in 32 bits, in a loop", "{ ulong v = x; for (uint n = 0; n < (uint)(y & 3); n++) v = (v << 32) | (uint)(y >> (n + 2)); R[i] = v; }", e_refill, 0},
   {"H-control", "same as H1 without 'if'", "{ ulong v = as_ulong(as_uint2(x).yx ^ as_uint2(y)); R[i] = y & 1 ? v : x; }", e_hx, 0},
   {"K1", "8-bit signed number times 3, then divided by 4", "{ char q = ((global const char *)X)[i * 8] * 3; R[i] = (ulong)(uint)(int)(char)(q / 4); }", e_b3d4, 0},
   {"K2", "is an 8-bit product zero?", "{ uchar p = (uchar)x * (uchar)(y & 0xf0); R[i] = (p == 0 ? 256 : 512) + p; }", e_bzero, 0},
   {"K-control", "same as K1 with 16-bit numbers", "{ short q = (short)x * 3; R[i] = (ulong)(uint)(int)(short)(q / 4); }", e_s3d4, 0},
   {"D1", "dot product of signed bytes, second input is a 16-bit number", "{ ushort h = ((global const ushort *)Y)[i * 4]; R[i] = (ulong)(uint)dot_4x8packed_ss_int((uint)x, (uint)h); }", e_dot, 0},
   {"D-control", "same, 16-bit number is cut out of a 32-bit one", "{ R[i] = (ulong)(uint)dot_4x8packed_ss_int((uint)x, (uint)y & 0xffffu); }", e_dot, 0},
   {"L1", "one byte of the number of lane 4", "{ uint v = ((global const uint *)X)[i * 2]; R[i] = (ulong)((sub_group_broadcast(v, 4u) >> 8) & 0xffu); }", e_lbyte, 1},
   {"L2", "64-bit number minus the number of lane 0", "y - sub_group_broadcast(x, 0u)", e_lsub, 1},
   {"L3", "4 bytes of lane 4 times 4 own bytes, added up (as in 8-bit AI matrices)", "{ int v = ((global const int *)X)[i * 2], w = ((global const int *)Y)[i * 2]; R[i] = (ulong)(uint)(as_char4(sub_group_broadcast(v, 4u)).s0 * as_char4(w).s0 + as_char4(sub_group_broadcast(v, 4u)).s1 * as_char4(w).s1 + as_char4(sub_group_broadcast(v, 4u)).s2 * as_char4(w).s2 + as_char4(sub_group_broadcast(v, 4u)).s3 * as_char4(w).s3); }", e_ldot, 1},
   {"L-control", "same as L1, but compiler cannot know lane number", "{ uint v = ((global const uint *)X)[i * 2]; R[i] = (ulong)((sub_group_broadcast(v, 4u + (uint)get_global_offset(0)) >> 8) & 0xffu); }", e_lbyte, 1},
   {"Q1", "4 numbers of 32 bits looked at as 2 of 64 bits, only the upper one is used", "{ uint4 v = ((global const uint4 *)X)[i & 511]; R[i] = as_ulong2(v.xzyw).s1 + 1; }", e_pair, 0},
   {"Q2", "64-bit number stored in .z and .w of a picture element", "{ uint4 p = read_imageui(P, (int2)((int)i, 0)); ulong v = ((ulong)p.z << 32) | p.w; R[i] = v + x; }", e_pic, 2},
   {"Q-control", "same as Q1, lower one is used", "{ uint4 v = ((global const uint4 *)X)[i & 511]; R[i] = as_ulong2(v.xzyw).s0 + 1; }", e_pairc, 0},
   {"A1", "add with limit, a number to itself", "(ulong)add_sat((long)x, (long)x)", e_asat, 0},
};
static char *info(cl_device_id d, cl_device_info k) { static char b[4][8192]; static int n; char *p = b[n++ & 3]; p[0] = 0; clGetDeviceInfo(d, k, 8192, p, NULL); return p; }
int main(void)
{
   static u64 X[N], Y[N], R[2 * N]; u64 s = 88172645463325252ull; for (int i = 0; i < N; i++) { s ^= s << 13; s ^= s >> 7; s ^= s << 17; X[i] = s; s ^= s << 13; s ^= s >> 7; s ^= s << 17; Y[i] = s; }
   cl_uint np = 0; cl_platform_id pl[16]; clGetPlatformIDs(16, pl, &np); int wrong = 0, ran = 0; cl_int e;
   for (cl_uint p = 0; p < np; p++) { cl_uint nd = 0; cl_device_id dv[16]; if (clGetDeviceIDs(pl[p], CL_DEVICE_TYPE_ALL, 16, dv, &nd)) continue;
      for (cl_uint k = 0; k < nd; k++) {
         cl_device_id d = dv[k]; printf("\n=== DEVICE  %s\n    version %s\n    driver  %s\n", info(d, CL_DEVICE_NAME), info(d, CL_DEVICE_VERSION), info(d, CL_DRIVER_VERSION));
         size_t sizes[16], ns = 0; int sub = strstr(info(d, CL_DEVICE_EXTENSIONS), "cl_intel_required_subgroup_size") != NULL; if (sub) { clGetDeviceInfo(d, 0x4108 /* CL_DEVICE_SUB_GROUP_SIZES_INTEL */, sizeof sizes, sizes, &ns); ns /= sizeof *sizes; }
         cl_context c = clCreateContext(NULL, 1, &d, NULL, NULL, &e); cl_command_queue q = clCreateCommandQueue(c, d, 0, &e); cl_mem mx = clCreateBuffer(c, CL_MEM_READ_ONLY | CL_MEM_COPY_HOST_PTR, sizeof X, X, &e), my = clCreateBuffer(c, CL_MEM_READ_ONLY | CL_MEM_COPY_HOST_PTR, sizeof Y, Y, &e), mr = clCreateBuffer(c, CL_MEM_READ_WRITE, sizeof R, NULL, &e), mp = NULL;
         cl_bool pic = CL_FALSE; clGetDeviceInfo(d, CL_DEVICE_IMAGE_SUPPORT, sizeof pic, &pic, NULL);
         if (pic) { static u32 P[N][4]; for (int i = 0; i < N; i++) { P[i][0] = (u32)X[i]; P[i][1] = X[i] >> 32; P[i][2] = Y[i] >> 32; P[i][3] = (u32)Y[i]; }
            cl_image_format pf = {CL_RGBA, CL_UNSIGNED_INT32}; cl_image_desc pd; memset(&pd, 0, sizeof pd); pd.image_type = CL_MEM_OBJECT_IMAGE2D; pd.image_width = N; pd.image_height = 1;
            mp = clCreateImage(c, CL_MEM_READ_ONLY | CL_MEM_COPY_HOST_PTR, &pf, &pd, P, &e); if (e) mp = NULL; }
         printf("    %-10s %-6s %-26s %s\n", "test", "lanes", "result", "what is tested");
         for (unsigned t = 0; t < sizeof T / sizeof *T; t++) for (size_t z = 0; z < (ns ? ns : 1); z++) {
            int w = ns ? (int)sizes[z] : 0; if (w && w != 8 && w != 16 && w != 32) continue; if (T[t].sg == 2 && !mp) { printf("    %-10s %-6s %s\n", T[t].name, "-", "skipped, device has no pictures"); break; }
            if (T[t].sg == 1 && !w) { printf("    %-10s %-6s %s\n", T[t].name, "-", "skipped, device cannot fix number of lanes"); continue; }
            char src[2000], a[100] = "", ln[16] = "-"; if (w) { snprintf(a, sizeof a, "__attribute__((intel_reqd_sub_group_size(%d)))", w); snprintf(ln, sizeof ln, "%d", w); }
            snprintf(src, sizeof src, "#pragma OPENCL EXTENSION cl_intel_subgroups : enable\n__attribute__((reqd_work_group_size(64, 1, 1))) %s kernel void k(global const ulong *X, global const ulong *Y, global ulong *R%s) { size_t i = get_global_id(0); ulong x = X[i], y = Y[i]; %s%s%s }", a, T[t].sg == 2 ? ", read_only image2d_t P" : "", T[t].expr[0] == '{' ? "" : "R[i] = ", T[t].expr, T[t].expr[0] == '{' ? "" : ";");
            const char *sp = src; cl_program pr = clCreateProgramWithSource(c, 1, &sp, NULL, &e); if (clBuildProgram(pr, 1, &d, "", NULL, NULL)) { static char log[4000]; clGetProgramBuildInfo(pr, d, CL_PROGRAM_BUILD_LOG, sizeof log, log, NULL); printf("    %-10s %-6s could not be compiled: %.150s\n", T[t].name, ln, log); continue; }
            cl_kernel kn = clCreateKernel(pr, "k", &e); clSetKernelArg(kn, 0, sizeof mx, &mx); clSetKernelArg(kn, 1, sizeof my, &my); clSetKernelArg(kn, 2, sizeof mr, &mr); if (T[t].sg == 2) clSetKernelArg(kn, 3, sizeof mp, &mp); size_t gs = N, ls = 64;
            memset(R, 0xee, sizeof R); e = clEnqueueWriteBuffer(q, mr, CL_TRUE, 0, sizeof R, R, 0, NULL, NULL); e |= clEnqueueNDRangeKernel(q, kn, 1, NULL, &gs, &ls, 0, NULL, NULL); e |= clEnqueueReadBuffer(q, mr, CL_TRUE, 0, sizeof R, R, 0, NULL, NULL); if (e) { printf("    %-10s %-6s could not run (%d)\n", T[t].name, ln, e); continue; }
            int bad = 0, f = -1; for (int i = 0; i < N; i++) { u64 v = T[t].f(X, Y, i, w ? i / w * w : 0); if (R[i] != v) { if (!bad++) f = i; } }
            char res[64]; if (bad) snprintf(res, sizeof res, "WRONG %d of %d numbers", bad, N); else snprintf(res, sizeof res, "right"); printf("    %-10s %-6s %-26s %s\n", T[t].name, ln, res, T[t].what); ran++;
            if (bad) { wrong++; printf("               first at item %d: x 0x%016llx y 0x%016llx, right 0x%016llx, chip says 0x%016llx\n", f, (unsigned long long)X[f], (unsigned long long)Y[f], (unsigned long long)T[t].f(X, Y, f, w ? f / w * w : 0), (unsigned long long)R[f]); }
            clReleaseKernel(kn); clReleaseProgram(pr);
         }
      } }
   printf("\nSUMMARY  %d tests ran, %d gave wrong answers\n", ran, wrong); return ran ? wrong > 0 : 2;
}
