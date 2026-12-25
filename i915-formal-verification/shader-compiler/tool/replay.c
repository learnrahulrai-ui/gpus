/* replay.c <recipe> <out dir>: create compute pipelines, write the machine code
 * listing (VK_KHR_pipeline_executable_properties) of each to <out dir>/<hash>.asm */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <unistd.h>
#include <sys/wait.h>
#include <vulkan/vulkan.h>
#define CK(x) do { VkResult r_ = (x); if (r_ < 0) { fprintf(stderr, "%s failed: %d\n", #x, r_); exit(1); } } while (0)
static VkInstance in; static VkPhysicalDevice pd; static VkDevice d;
static PFN_vkGetPipelineExecutablePropertiesKHR gp; static PFN_vkGetPipelineExecutableInternalRepresentationsKHR gi;
static void init(void)
{
   VkApplicationInfo ai = {.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO, .apiVersion = VK_API_VERSION_1_3};
   VkInstanceCreateInfo ici = {.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &ai}; CK(vkCreateInstance(&ici, NULL, &in));
   uint32_t c = 1; vkEnumeratePhysicalDevices(in, &c, &pd); if (!c) { fprintf(stderr, "no device\n"); exit(1); }
   VkPhysicalDevicePipelineExecutablePropertiesFeaturesKHR pe = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PIPELINE_EXECUTABLE_PROPERTIES_FEATURES_KHR, .pipelineExecutableInfo = 1};
   VkPhysicalDeviceVulkan13Features f13 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES, .pNext = &pe}; VkPhysicalDeviceVulkan12Features f12 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES, .pNext = &f13}; VkPhysicalDeviceVulkan11Features f11 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES, .pNext = &f12};
   VkPhysicalDeviceFeatures2 f2 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2, .pNext = &f11}; vkGetPhysicalDeviceFeatures2(pd, &f2);
   float pr = 1; VkDeviceQueueCreateInfo qi = {.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueCount = 1, .pQueuePriorities = &pr};
   const char *ext[] = {"VK_KHR_pipeline_executable_properties"};
   VkDeviceCreateInfo di = {.sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO, .pNext = &f2, .queueCreateInfoCount = 1, .pQueueCreateInfos = &qi, .enabledExtensionCount = 1, .ppEnabledExtensionNames = ext}; CK(vkCreateDevice(pd, &di, NULL, &d));
   gp = (void *)vkGetDeviceProcAddr(d, "vkGetPipelineExecutablePropertiesKHR"); gi = (void *)vkGetDeviceProcAddr(d, "vkGetPipelineExecutableInternalRepresentationsKHR");
}
static char name[64], spvf[1024], entry[256]; static unsigned req, sflags, nset, nb[32], push, nm; static VkDescriptorSetLayoutBinding b[32][256]; static uint8_t data[65536]; static size_t nd; static VkSpecializationMapEntry me[4096];
static int go(const char *out)
{
   FILE *f = fopen(spvf, "rb"); if (!f) { perror(spvf); return 1; } static uint32_t spv[1 << 20]; size_t n = fread(spv, 1, sizeof spv, f); fclose(f);
   VkShaderModuleCreateInfo mi = {.sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO, .codeSize = n, .pCode = spv}; VkShaderModule m; CK(vkCreateShaderModule(d, &mi, NULL, &m));
   VkDescriptorSetLayout sl[32]; for (unsigned i = 0; i < nset; i++) { VkDescriptorSetLayoutCreateInfo li = {.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = nb[i], .pBindings = b[i]}; CK(vkCreateDescriptorSetLayout(d, &li, NULL, &sl[i])); }
   VkPushConstantRange pc = {VK_SHADER_STAGE_COMPUTE_BIT, 0, push}; VkPipelineLayoutCreateInfo pli = {.sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = nset, .pSetLayouts = sl, .pushConstantRangeCount = push ? 1 : 0, .pPushConstantRanges = &pc}; VkPipelineLayout pl; CK(vkCreatePipelineLayout(d, &pli, NULL, &pl));
   VkSpecializationInfo si = {nm, me, nd, data}; VkPipelineShaderStageRequiredSubgroupSizeCreateInfo rs = {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_REQUIRED_SUBGROUP_SIZE_CREATE_INFO, .requiredSubgroupSize = req};
   VkComputePipelineCreateInfo cp = {.sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO, .flags = VK_PIPELINE_CREATE_CAPTURE_INTERNAL_REPRESENTATIONS_BIT_KHR, .stage = {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .pNext = req ? &rs : NULL, .flags = sflags, .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = m, .pName = entry, .pSpecializationInfo = nm ? &si : NULL}, .layout = pl};
   VkPipeline p; VkResult r = vkCreateComputePipelines(d, NULL, 1, &cp, NULL, &p); if (r) { fprintf(stderr, "%s: pipeline failed %d\n", name, r); return 1; }
   VkPipelineInfoKHR pi = {.sType = VK_STRUCTURE_TYPE_PIPELINE_INFO_KHR, .pipeline = p}; uint32_t ne = 8; VkPipelineExecutablePropertiesKHR pp[8]; for (int i = 0; i < 8; i++) pp[i] = (VkPipelineExecutablePropertiesKHR){.sType = VK_STRUCTURE_TYPE_PIPELINE_EXECUTABLE_PROPERTIES_KHR}; CK(gp(d, &pi, &ne, pp));
   for (uint32_t e = 0; e < ne; e++) { VkPipelineExecutableInfoKHR ei = {.sType = VK_STRUCTURE_TYPE_PIPELINE_EXECUTABLE_INFO_KHR, .pipeline = p, .executableIndex = e}; uint32_t nr = 0; gi(d, &ei, &nr, NULL); VkPipelineExecutableInternalRepresentationKHR *R = calloc(nr, sizeof *R); for (uint32_t i = 0; i < nr; i++) R[i].sType = VK_STRUCTURE_TYPE_PIPELINE_EXECUTABLE_INTERNAL_REPRESENTATION_KHR; gi(d, &ei, &nr, R); for (uint32_t i = 0; i < nr; i++) R[i].pData = malloc(R[i].dataSize + 1); gi(d, &ei, &nr, R);
      for (uint32_t i = 0; i < nr; i++) if (strstr(R[i].name, "ssembly") || strstr(R[i].name, "isassembly")) { char fn[2048]; snprintf(fn, sizeof fn, "%s/%s.%u.asm", out, name, e); FILE *o = fopen(fn, "w"); fprintf(o, "; %s simd%u %s\n", pp[e].name, pp[e].subgroupSize, spvf); fwrite(R[i].pData, 1, strlen(R[i].pData), o); fclose(o); } }
   vkDestroyPipeline(d, p, NULL); vkDestroyShaderModule(d, m, NULL); return 0;
}
int main(int argc, char **argv)
{
   FILE *f = fopen(argv[1], "r"); int w = argc > 3 ? atoi(argv[3]) : 0, W = argc > 4 ? atoi(argv[4]) : 1, k = 0, ok = 0, bad = 0; static char l[1 << 18]; init();
   while (fgets(l, sizeof l, f)) switch (l[0]) {
   case 'P': sscanf(l + 2, "%63s %1023s %255s %u %u", name, spvf, entry, &req, &sflags); nset = push = nm = nd = 0; memset(nb, 0, sizeof nb); break;
   case 'L': nset = atoi(l + 2) + 1; break;
   case 'S': { unsigned s, a, t, c; sscanf(l + 2, "%u %u %u %u", &s, &a, &t, &c); b[s][nb[s]++] = (VkDescriptorSetLayoutBinding){.binding = a, .descriptorType = t, .descriptorCount = c, .stageFlags = VK_SHADER_STAGE_COMPUTE_BIT}; break; }
   case 'C': push = atoi(l + 2); break;
   case 'D': for (char *q = l + 2; q[0] > ' ' && q[1] > ' '; q += 2) { unsigned x; sscanf(q, "%2x", &x); data[nd++] = x; } break;
   case 'M': { unsigned a, o, s; sscanf(l + 2, "%u %u %u", &a, &o, &s); me[nm++] = (VkSpecializationMapEntry){a, o, s}; break; }
   case 'E': if (k++ % W != w) break; { pid_t c = fork(); if (!c) { alarm(60); _exit(go(argv[2])); } int st; waitpid(c, &st, 0); if (WIFEXITED(st) && !WEXITSTATUS(st)) ok++; else { bad++; fprintf(stderr, "%s %s: failed, status %x\n", name, spvf, st); } } break;
   }
   printf("pipelines ok %d failed %d\n", ok, bad); return 0;
}
