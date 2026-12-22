/* Checks on the real GPU what mesa/0002-permux.patch changes, with exact results:
 *   occlusion queries (both GPU cores must be counted), compute workgroups with shared memory and barriers.
 *
 *   glslangValidator -V --vn vert -S vert -o vert.h full.vert   (see scripts/test-vulkan.sh)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vulkan/vulkan.h>
#include "vert.h"
#include "frag.h"
#include "comp.h"

#define CHECK(call) do { VkResult r_ = (call); if (r_) { printf("FAIL line %d: %s = %d\n", __LINE__, #call, r_); exit(1); } } while (0)
#define COUNT(a) (sizeof(a) / sizeof((a)[0]))

static VkPhysicalDevice gpu;
static VkDevice dev;
static VkQueue queue;
static VkCommandPool pool;
static int failed;

static void result(int ok, const char *what) { printf("%s %s\n", ok ? "PASS" : "FAIL", what); failed |= !ok; }

static uint32_t memory_type(uint32_t bits, VkMemoryPropertyFlags want) {
    VkPhysicalDeviceMemoryProperties p;
    vkGetPhysicalDeviceMemoryProperties(gpu, &p);
    for (uint32_t i = 0; i < p.memoryTypeCount; i++)
        if ((bits >> i & 1) && (p.memoryTypes[i].propertyFlags & want) == want) return i;
    printf("FAIL no memory type\n"); exit(1);
}

static VkBuffer buffer(VkDeviceSize size, VkBufferUsageFlags usage, void **map) {
    VkBuffer b; VkDeviceMemory m; VkMemoryRequirements r;
    CHECK(vkCreateBuffer(dev, &(VkBufferCreateInfo){.sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = size, .usage = usage}, 0, &b));
    vkGetBufferMemoryRequirements(dev, b, &r);
    CHECK(vkAllocateMemory(dev, &(VkMemoryAllocateInfo){.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = r.size,
        .memoryTypeIndex = memory_type(r.memoryTypeBits, VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT)}, 0, &m));
    CHECK(vkBindBufferMemory(dev, b, m, 0));
    CHECK(vkMapMemory(dev, m, 0, VK_WHOLE_SIZE, 0, map));
    memset(*map, 0xee, size);
    return b;
}

static VkShaderModule shader(const uint32_t *code, size_t size) {
    VkShaderModule m;
    CHECK(vkCreateShaderModule(dev, &(VkShaderModuleCreateInfo){.sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO, .codeSize = size, .pCode = code}, 0, &m));
    return m;
}

static VkCommandBuffer begin(void) {
    VkCommandBuffer c;
    CHECK(vkAllocateCommandBuffers(dev, &(VkCommandBufferAllocateInfo){.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO,
        .commandPool = pool, .commandBufferCount = 1}, &c));
    CHECK(vkBeginCommandBuffer(c, &(VkCommandBufferBeginInfo){.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO}));
    return c;
}

static void run(VkCommandBuffer c) {
    VkFence f;
    vkCmdPipelineBarrier(c, VK_PIPELINE_STAGE_ALL_COMMANDS_BIT, VK_PIPELINE_STAGE_HOST_BIT, 0, 1, &(VkMemoryBarrier){
        .sType = VK_STRUCTURE_TYPE_MEMORY_BARRIER, .srcAccessMask = VK_ACCESS_MEMORY_WRITE_BIT, .dstAccessMask = VK_ACCESS_HOST_READ_BIT}, 0, 0, 0, 0);
    CHECK(vkEndCommandBuffer(c));
    CHECK(vkCreateFence(dev, &(VkFenceCreateInfo){.sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO}, 0, &f));
    CHECK(vkQueueSubmit(queue, 1, &(VkSubmitInfo){.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO, .commandBufferCount = 1, .pCommandBuffers = &c}, f));
    CHECK(vkWaitForFences(dev, 1, &f, 1, 10000000000ull));
}

/* Full-screen triangles drawn into scissors of known sizes: the number of samples is known exactly */
static void occlusion(uint32_t size) {
    enum { QUERIES = 6 };
    const uint32_t draws[QUERIES] = {1, 3, 0, 1, 7, 1};
    VkImage img; VkDeviceMemory mem; VkImageView view; VkMemoryRequirements req; VkPipelineLayout layout; VkPipeline pipe; VkQueryPool q;
    const VkFormat format = VK_FORMAT_R8G8B8A8_UNORM;
    CHECK(vkCreateImage(dev, &(VkImageCreateInfo){.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO, .imageType = VK_IMAGE_TYPE_2D, .format = format,
        .extent = {size, size, 1}, .mipLevels = 1, .arrayLayers = 1, .samples = 1, .tiling = VK_IMAGE_TILING_OPTIMAL,
        .usage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT | VK_IMAGE_USAGE_TRANSFER_SRC_BIT}, 0, &img));
    vkGetImageMemoryRequirements(dev, img, &req);
    CHECK(vkAllocateMemory(dev, &(VkMemoryAllocateInfo){.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = req.size,
        .memoryTypeIndex = memory_type(req.memoryTypeBits, 0)}, 0, &mem));
    CHECK(vkBindImageMemory(dev, img, mem, 0));
    CHECK(vkCreateImageView(dev, &(VkImageViewCreateInfo){.sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO, .image = img,
        .viewType = VK_IMAGE_VIEW_TYPE_2D, .format = format, .subresourceRange = {VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1}}, 0, &view));
    CHECK(vkCreatePipelineLayout(dev, &(VkPipelineLayoutCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO}, 0, &layout));
    const VkDynamicState dynamic[] = {VK_DYNAMIC_STATE_SCISSOR};
    CHECK(vkCreateGraphicsPipelines(dev, 0, 1, &(VkGraphicsPipelineCreateInfo){.sType = VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO,
        .pNext = &(VkPipelineRenderingCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_RENDERING_CREATE_INFO, .colorAttachmentCount = 1, .pColorAttachmentFormats = &format},
        .stageCount = 2, .pStages = (VkPipelineShaderStageCreateInfo[]){
            {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_VERTEX_BIT, .module = shader(vert, sizeof vert), .pName = "main"},
            {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_FRAGMENT_BIT, .module = shader(frag, sizeof frag), .pName = "main"}},
        .pVertexInputState = &(VkPipelineVertexInputStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO},
        .pInputAssemblyState = &(VkPipelineInputAssemblyStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO, .topology = VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST},
        .pViewportState = &(VkPipelineViewportStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO,
            .viewportCount = 1, .pViewports = &(VkViewport){0, 0, size, size, 0, 1}, .scissorCount = 1},
        .pRasterizationState = &(VkPipelineRasterizationStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO, .lineWidth = 1},
        .pMultisampleState = &(VkPipelineMultisampleStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO, .rasterizationSamples = 1},
        .pColorBlendState = &(VkPipelineColorBlendStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO,
            .attachmentCount = 1, .pAttachments = &(VkPipelineColorBlendAttachmentState){.blendEnable = 1, .srcColorBlendFactor = VK_BLEND_FACTOR_ONE,
                .dstColorBlendFactor = VK_BLEND_FACTOR_ONE, .srcAlphaBlendFactor = VK_BLEND_FACTOR_ONE, .dstAlphaBlendFactor = VK_BLEND_FACTOR_ONE, .colorWriteMask = 15}},
        .pDynamicState = &(VkPipelineDynamicStateCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_DYNAMIC_STATE_CREATE_INFO, .dynamicStateCount = 1, .pDynamicStates = dynamic},
        .layout = layout}, 0, &pipe));
    CHECK(vkCreateQueryPool(dev, &(VkQueryPoolCreateInfo){.sType = VK_STRUCTURE_TYPE_QUERY_POOL_CREATE_INFO, .queryType = VK_QUERY_TYPE_OCCLUSION, .queryCount = QUERIES}, 0, &q));

    uint64_t *copied; uint8_t *pixels;
    VkBuffer copy = buffer(QUERIES * 16, VK_BUFFER_USAGE_TRANSFER_DST_BIT, (void **)&copied);
    VkBuffer out = buffer((VkDeviceSize)size * size * 4, VK_BUFFER_USAGE_TRANSFER_DST_BIT, (void **)&pixels);
    VkCommandBuffer c = begin();
    vkCmdResetQueryPool(c, q, 0, QUERIES);
    VkImageMemoryBarrier b = {.sType = VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER, .dstAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT,
        .newLayout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL, .image = img, .subresourceRange = {VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1}};
    vkCmdPipelineBarrier(c, VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT, VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT, 0, 0, 0, 0, 0, 1, &b);
    vkCmdBeginRendering(c, &(VkRenderingInfo){.sType = VK_STRUCTURE_TYPE_RENDERING_INFO, .renderArea = {{0, 0}, {size, size}}, .layerCount = 1,
        .colorAttachmentCount = 1, .pColorAttachments = &(VkRenderingAttachmentInfo){.sType = VK_STRUCTURE_TYPE_RENDERING_ATTACHMENT_INFO, .imageView = view,
            .imageLayout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL, .loadOp = VK_ATTACHMENT_LOAD_OP_CLEAR, .storeOp = VK_ATTACHMENT_STORE_OP_STORE}});
    vkCmdBindPipeline(c, VK_PIPELINE_BIND_POINT_GRAPHICS, pipe);
    uint64_t want[QUERIES];
    for (uint32_t i = 0; i < QUERIES; i++) {
        /* the last ones are smaller, one of them a single pixel */
        VkRect2D s = {{0, 0}, {size, size}};
        if (i == 3) s = (VkRect2D){{size / 2 - 3, 5}, {size / 2, 17}};
        if (i == 5) s = (VkRect2D){{size - 1, size - 1}, {1, 1}};
        vkCmdSetScissor(c, 0, 1, &s);
        vkCmdBeginQuery(c, q, i, VK_QUERY_CONTROL_PRECISE_BIT);
        if (draws[i]) vkCmdDraw(c, 3 * draws[i], 1, 0, 0);
        vkCmdEndQuery(c, q, i);
        want[i] = (uint64_t)draws[i] * s.extent.width * s.extent.height;
    }
    vkCmdEndRendering(c);
    vkCmdCopyQueryPoolResults(c, q, 0, QUERIES, copy, 0, 16, VK_QUERY_RESULT_64_BIT | VK_QUERY_RESULT_WAIT_BIT | VK_QUERY_RESULT_WITH_AVAILABILITY_BIT);
    b.srcAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT; b.dstAccessMask = VK_ACCESS_TRANSFER_READ_BIT;
    b.oldLayout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL; b.newLayout = VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL;
    vkCmdPipelineBarrier(c, VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT, VK_PIPELINE_STAGE_TRANSFER_BIT, 0, 0, 0, 0, 0, 1, &b);
    vkCmdCopyImageToBuffer(c, img, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, out, 1, &(VkBufferImageCopy){.imageSubresource = {VK_IMAGE_ASPECT_COLOR_BIT, 0, 0, 1}, .imageExtent = {size, size, 1}});
    run(c);

    uint64_t got[QUERIES]; int ok = 1, ok_copy = 1, ok_pixels = 1;
    CHECK(vkGetQueryPoolResults(dev, q, 0, QUERIES, sizeof got, got, 8, VK_QUERY_RESULT_64_BIT | VK_QUERY_RESULT_WAIT_BIT));
    for (int i = 0; i < QUERIES; i++) {
        ok &= got[i] == want[i]; ok_copy &= copied[2 * i] == want[i] && copied[2 * i + 1];
        if (got[i] != want[i] || copied[2 * i] != want[i])
            printf("     query %d: wanted %llu, got %llu, copied %llu\n", i, (unsigned long long)want[i], (unsigned long long)got[i], (unsigned long long)copied[2 * i]);
    }
    /* Each triangle adds 10 to red: 1 + 3 + 7 on every pixel, more where the small ones are */
    for (uint32_t y = 0; y < size; y++) for (uint32_t x = 0; x < size; x++) {
        int extra = (x >= size / 2 - 3 && x < size / 2 - 3 + size / 2 && y >= 5 && y < 22) + (x == size - 1 && y == size - 1);
        const uint8_t *p = pixels + 4 * (y * (size_t)size + x);
        ok_pixels &= p[0] == 10 * (11 + extra) && p[1] == 0 && p[2] == 0;
    }
    char text[100];
    snprintf(text, sizeof text, "occlusion queries, %u x %u", size, size); result(ok, text);
    snprintf(text, sizeof text, "occlusion queries copied by the GPU, %u x %u", size, size); result(ok_copy, text);
    snprintf(text, sizeof text, "every pixel of the picture, %u x %u", size, size); result(ok_pixels, text);
}

/* Each workgroup fills shared memory, waits, then every invocation reads what the others wrote */
static void compute(void) {
    enum { GROUPS = 4096, SIZE = 64 };
    uint32_t *data;
    VkBuffer buf = buffer(GROUPS * SIZE * 4, VK_BUFFER_USAGE_STORAGE_BUFFER_BIT, (void **)&data);
    VkDescriptorSetLayout set_layout; VkPipelineLayout layout; VkPipeline pipe; VkDescriptorPool dp; VkDescriptorSet set;
    CHECK(vkCreateDescriptorSetLayout(dev, &(VkDescriptorSetLayoutCreateInfo){.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = 1,
        .pBindings = &(VkDescriptorSetLayoutBinding){0, VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 1, VK_SHADER_STAGE_COMPUTE_BIT}}, 0, &set_layout));
    CHECK(vkCreatePipelineLayout(dev, &(VkPipelineLayoutCreateInfo){.sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1, .pSetLayouts = &set_layout}, 0, &layout));
    CHECK(vkCreateComputePipelines(dev, 0, 1, &(VkComputePipelineCreateInfo){.sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO, .layout = layout,
        .stage = {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = shader(comp, sizeof comp), .pName = "main"}}, 0, &pipe));
    CHECK(vkCreateDescriptorPool(dev, &(VkDescriptorPoolCreateInfo){.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO, .maxSets = 1, .poolSizeCount = 1,
        .pPoolSizes = &(VkDescriptorPoolSize){VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 1}}, 0, &dp));
    CHECK(vkAllocateDescriptorSets(dev, &(VkDescriptorSetAllocateInfo){.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO, .descriptorPool = dp, .descriptorSetCount = 1, .pSetLayouts = &set_layout}, &set));
    vkUpdateDescriptorSets(dev, 1, &(VkWriteDescriptorSet){.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = set, .descriptorCount = 1,
        .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, .pBufferInfo = &(VkDescriptorBufferInfo){buf, 0, VK_WHOLE_SIZE}}, 0, 0);
    int ok = 1;
    for (int round = 0; round < 20; round++) {
        memset(data, 0xee, GROUPS * SIZE * 4);
        VkCommandBuffer c = begin();
        vkCmdBindPipeline(c, VK_PIPELINE_BIND_POINT_COMPUTE, pipe);
        vkCmdBindDescriptorSets(c, VK_PIPELINE_BIND_POINT_COMPUTE, layout, 0, 1, &set, 0, 0);
        vkCmdDispatch(c, GROUPS, 1, 1);
        run(c);
        for (uint32_t g = 0; g < GROUPS; g++) for (uint32_t i = 0; i < SIZE; i++) {
            /* sum of (g * 1000 + n) for n in 0..63, plus what the neighbour wrote */
            uint32_t want = 64 * g * 1000 + 63 * 32 + (g * 1000 + (i + 1) % SIZE);
            if (data[g * SIZE + i] != want && ok) { printf("     group %u invocation %u: wanted %u, got %u\n", g, i, want, data[g * SIZE + i]); ok = 0; }
        }
    }
    result(ok, "compute with shared memory and barriers, 20 x 262144 invocations");
}

int main(void) {
    VkInstance inst; uint32_t n = 8; VkPhysicalDevice all[8]; VkPhysicalDeviceProperties p;
    CHECK(vkCreateInstance(&(VkInstanceCreateInfo){.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO,
        .pApplicationInfo = &(VkApplicationInfo){.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO, .apiVersion = VK_API_VERSION_1_3}}, 0, &inst));
    vkEnumeratePhysicalDevices(inst, &n, all);
    for (uint32_t i = 0; i < n && !gpu; i++) { vkGetPhysicalDeviceProperties(all[i], &p); if (p.deviceType != VK_PHYSICAL_DEVICE_TYPE_CPU) gpu = all[i]; }
    if (!gpu) { printf("FAIL no Vulkan GPU\n"); return 1; }
    printf("%s, Vulkan %u.%u\n", p.deviceName, VK_API_VERSION_MAJOR(p.apiVersion), VK_API_VERSION_MINOR(p.apiVersion));
    VkPhysicalDeviceFeatures f; vkGetPhysicalDeviceFeatures(gpu, &f);
    result(f.occlusionQueryPrecise, "precise occlusion queries are offered");
    CHECK(vkCreateDevice(gpu, &(VkDeviceCreateInfo){.sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO,
        .pNext = &(VkPhysicalDeviceVulkan13Features){.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES, .dynamicRendering = 1},
        .queueCreateInfoCount = 1, .pQueueCreateInfos = &(VkDeviceQueueCreateInfo){.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueCount = 1, .pQueuePriorities = &(float){1}},
        .pEnabledFeatures = &(VkPhysicalDeviceFeatures){.occlusionQueryPrecise = f.occlusionQueryPrecise}}, 0, &dev));
    vkGetDeviceQueue(dev, 0, 0, &queue);
    CHECK(vkCreateCommandPool(dev, &(VkCommandPoolCreateInfo){.sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO}, 0, &pool));
    occlusion(64); occlusion(256); occlusion(1920);
    compute();
    return failed;
}