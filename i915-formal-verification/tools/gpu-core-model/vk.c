/* vk.c: build a compute pipeline from a SPIR-V file with whatever Vulkan driver
 * is selected (VK_DRIVER_FILES), optionally run it (-r) and print the output.
 * Bindings 0 (input) and 1 (output) of set 0 are storage buffers. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <vulkan/vulkan.h>
#define CK(x) do { VkResult r_ = (x); if (r_) { printf("%s failed: %d\n", #x, r_); exit(1); } } while (0)
int main(int argc, char **argv)
{
   int run = 0, sg = 0, a = 1; if (a < argc && !strcmp(argv[a], "-r")) { run = 1; a++; } if (a < argc && !strcmp(argv[a], "-w")) { sg = atoi(argv[a + 1]); a += 2; }
   FILE *f = fopen(argv[a], "rb"); if (!f) { perror(argv[a]); return 1; } static uint32_t spv[1 << 18]; size_t n = fread(spv, 1, sizeof spv, f); fclose(f);
   VkApplicationInfo ai = {.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO, .apiVersion = VK_API_VERSION_1_3};
   VkInstanceCreateInfo ici = {.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &ai}; VkInstance in; CK(vkCreateInstance(&ici, NULL, &in));
   uint32_t c = 1; VkPhysicalDevice pd; VkResult r = vkEnumeratePhysicalDevices(in, &c, &pd); if (!c || r < 0) { printf("no device\n"); return 1; }
   VkPhysicalDeviceProperties pp; vkGetPhysicalDeviceProperties(pd, &pp); printf("device: %s\n", pp.deviceName);
   VkPhysicalDeviceVulkan13Features f13 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES}; VkPhysicalDeviceVulkan12Features f12 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES, .pNext = &f13}; VkPhysicalDeviceVulkan11Features f11 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES, .pNext = &f12};
   VkPhysicalDeviceFeatures2 f2 = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2, .pNext = &f11}; vkGetPhysicalDeviceFeatures2(pd, &f2);
   float pr = 1; VkDeviceQueueCreateInfo qi = {.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueFamilyIndex = 0, .queueCount = 1, .pQueuePriorities = &pr};
   VkDeviceCreateInfo di = {.sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO, .pNext = &f2, .queueCreateInfoCount = 1, .pQueueCreateInfos = &qi}; VkDevice d; CK(vkCreateDevice(pd, &di, NULL, &d));
   VkShaderModuleCreateInfo mi = {.sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO, .codeSize = n, .pCode = spv}; VkShaderModule m; CK(vkCreateShaderModule(d, &mi, NULL, &m));
   VkDescriptorSetLayoutBinding b[4]; for (int i = 0; i < 4; i++) b[i] = (VkDescriptorSetLayoutBinding){.binding = i, .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, .descriptorCount = i ? 1 : 4, .stageFlags = VK_SHADER_STAGE_COMPUTE_BIT};
   VkDescriptorSetLayoutCreateInfo li = {.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = 4, .pBindings = b}; VkDescriptorSetLayout dsl; CK(vkCreateDescriptorSetLayout(d, &li, NULL, &dsl));
   VkPushConstantRange pc = {VK_SHADER_STAGE_COMPUTE_BIT, 0, 128}; VkPipelineLayoutCreateInfo pli = {.sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1, .pSetLayouts = &dsl, .pushConstantRangeCount = 1, .pPushConstantRanges = &pc}; VkPipelineLayout pl; CK(vkCreatePipelineLayout(d, &pli, NULL, &pl));
   VkPipelineShaderStageRequiredSubgroupSizeCreateInfo rs = {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_REQUIRED_SUBGROUP_SIZE_CREATE_INFO, .requiredSubgroupSize = sg};
   VkComputePipelineCreateInfo cp = {.sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO, .stage = {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .pNext = sg ? &rs : NULL, .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = m, .pName = "main"}, .layout = pl}; VkPipeline p; fflush(stdout);
   CK(vkCreateComputePipelines(d, NULL, 1, &cp, NULL, &p)); printf("pipeline ok\n");
   if (!run) return 0;
   VkBuffer bu[2]; VkDeviceMemory me[2]; void *mp[2]; VkPhysicalDeviceMemoryProperties mt; vkGetPhysicalDeviceMemoryProperties(pd, &mt); uint32_t ty = 0; for (uint32_t i = 0; i < mt.memoryTypeCount; i++) if ((mt.memoryTypes[i].propertyFlags & 6) == 6) { ty = i; break; }
   for (int i = 0; i < 2; i++) { VkBufferCreateInfo bi = {.sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = 1 << 20, .usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT}; CK(vkCreateBuffer(d, &bi, NULL, &bu[i])); VkMemoryAllocateInfo ma = {.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = 1 << 20, .memoryTypeIndex = ty}; CK(vkAllocateMemory(d, &ma, NULL, &me[i])); CK(vkBindBufferMemory(d, bu[i], me[i], 0)); CK(vkMapMemory(d, me[i], 0, VK_WHOLE_SIZE, 0, &mp[i])); }
   for (int i = 0; i < 1 << 18; i++) { ((uint32_t *)mp[0])[i] = i; ((uint32_t *)mp[1])[i] = 0xeeeeeeee; }
   VkDescriptorPoolSize ps = {VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 4}; VkDescriptorPoolCreateInfo dpi = {.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO, .maxSets = 1, .poolSizeCount = 1, .pPoolSizes = &ps}; VkDescriptorPool dp; CK(vkCreateDescriptorPool(d, &dpi, NULL, &dp));
   VkDescriptorSetAllocateInfo dai = {.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO, .descriptorPool = dp, .descriptorSetCount = 1, .pSetLayouts = &dsl}; VkDescriptorSet ds; CK(vkAllocateDescriptorSets(d, &dai, &ds));
   for (int i = 0; i < 4; i++) { VkDescriptorBufferInfo bi = {bu[i & 1], 0, VK_WHOLE_SIZE}; VkWriteDescriptorSet w = {.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = ds, .dstBinding = i, .descriptorCount = 1, .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, .pBufferInfo = &bi}; vkUpdateDescriptorSets(d, 1, &w, 0, NULL); }
   VkCommandPoolCreateInfo cpi = {.sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO}; VkCommandPool cpo; CK(vkCreateCommandPool(d, &cpi, NULL, &cpo)); VkCommandBufferAllocateInfo ca = {.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO, .commandPool = cpo, .commandBufferCount = 1}; VkCommandBuffer cb; CK(vkAllocateCommandBuffers(d, &ca, &cb));
   VkCommandBufferBeginInfo bg = {.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO}; vkBeginCommandBuffer(cb, &bg); vkCmdBindPipeline(cb, VK_PIPELINE_BIND_POINT_COMPUTE, p); vkCmdBindDescriptorSets(cb, VK_PIPELINE_BIND_POINT_COMPUTE, pl, 0, 1, &ds, 0, NULL); vkCmdDispatch(cb, 1, 1, 1); vkEndCommandBuffer(cb);
   VkQueue q; vkGetDeviceQueue(d, 0, 0, &q); VkSubmitInfo si = {.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO, .commandBufferCount = 1, .pCommandBuffers = &cb}; CK(vkQueueSubmit(q, 1, &si, NULL)); vkQueueWaitIdle(q);
   for (int i = 0; i < 32; i++) printf("%s%08x", i % 8 ? " " : i ? "\n   " : "   ", ((uint32_t *)mp[1])[i]); printf("\n"); return 0;
}
