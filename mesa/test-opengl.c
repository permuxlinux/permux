/* Checks OpenGL on the real GPU with exact results: what mesa/0003-opengl.patch adds, and what Blender is made of.
 * Needs no window, so it works over SSH. Compiled and run by scripts/test-opengl.sh
 */
#define _GNU_SOURCE
#define EGL_EGLEXT_PROTOTYPES
#define GL_GLEXT_PROTOTYPES
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GL/gl.h>
#include <GL/glext.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { CELLS = 8, W = 64, H = 16 };
static EGLDisplay dpy;
static int failed;

static void result(int ok, const char *what) { printf("%s %s\n", ok ? "PASS" : "FAIL", what); fflush(stdout); failed |= !ok; }
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }

static const char *context(int major, int minor) { /* the version it gets, or NULL */
    EGLint a[] = {EGL_CONTEXT_MAJOR_VERSION, major, EGL_CONTEXT_MINOR_VERSION, minor,
                  EGL_CONTEXT_OPENGL_PROFILE_MASK, EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT, EGL_NONE};
    EGLContext c = eglCreateContext(dpy, EGL_NO_CONFIG_KHR, EGL_NO_CONTEXT, a);
    if (!c || !eglMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, c)) return NULL;
    return (const char *)glGetString(GL_VERSION);
}

static GLuint program(const char *vertex, const char *fragment, const char *compute) {
    const char *text[] = {vertex, fragment, compute};
    const GLenum kind[] = {GL_VERTEX_SHADER, GL_FRAGMENT_SHADER, GL_COMPUTE_SHADER};
    GLuint p = glCreateProgram();
    char log[2000];
    GLint ok;
    for (int i = 0; i < 3; i++) {
        if (!text[i]) continue;
        GLuint s = glCreateShader(kind[i]);
        glShaderSource(s, 1, &text[i], NULL);
        glCompileShader(s);
        glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
        if (!ok) { glGetShaderInfoLog(s, sizeof log, NULL, log); printf("FAIL shader %d: %s\n", i, log); exit(1); }
        glAttachShader(p, s);
    }
    glLinkProgram(p);
    glGetProgramiv(p, GL_LINK_STATUS, &ok);
    if (!ok) { glGetProgramInfoLog(p, sizeof log, NULL, log); printf("FAIL link: %s\n", log); exit(1); }
    return p;
}

static GLuint buffer(GLenum target, const void *data, size_t size) {
    GLuint b;
    glGenBuffers(1, &b);
    glBindBuffer(target, b);
    glBufferData(target, size, data, GL_DYNAMIC_DRAW);
    return b;
}

static GLuint target(GLenum format, int w, int h, int samples) { /* a texture to draw into, and its framebuffer, bound */
    GLuint t, f;
    GLenum kind = samples ? GL_TEXTURE_2D_MULTISAMPLE : GL_TEXTURE_2D;
    glGenTextures(1, &t);
    glBindTexture(kind, t);
    if (samples) glTexStorage2DMultisample(kind, samples, format, w, h, GL_TRUE);
    else glTexStorage2D(kind, 1, format, w, h);
    glGenFramebuffers(1, &f);
    glBindFramebuffer(GL_FRAMEBUFFER, f);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, kind, t, 0);
    glViewport(0, 0, w, h);
    return f;
}

/* One quad per cell, eight of them side by side. The colour tells where each value came from */
static const char *cell_vertex =
    "#version 430\n#extension GL_ARB_shader_draw_parameters : require\n"
    "layout(binding = 10, std430) readonly buffer Cells { uint from_buffer[]; };\n"
    "layout(location = 0) in uint from_attribute;\n"
    "flat out uvec4 colour;\n"
    "void main() {\n"
    "  uint cell = uint(gl_BaseInstanceARB + gl_InstanceID);\n"
    "  vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1 & 1);\n"
    "  gl_Position = vec4((float(cell) + corner.x) / 4.0 - 1.0, corner.y * 2.0 - 1.0, 0.5, 1);\n"
    "  colour = uvec4(from_buffer[cell], from_attribute, gl_InstanceID, gl_DrawIDARB + 1);\n"
    "}\n";
static const char *cell_fragment = "#version 430\nflat in uvec4 colour; layout(location = 0) out uvec4 o; void main() { o = colour; }\n";

static int cells_are(const GLubyte want[CELLS][4]) { /* every pixel of every cell */
    GLubyte got[H][W][4];
    glReadPixels(0, 0, W, H, GL_RGBA_INTEGER, GL_UNSIGNED_BYTE, got);
    for (int y = 0; y < H; y++)
        for (int x = 0; x < W; x++)
            if (memcmp(got[y][x], want[x / (W / CELLS)], 4)) {
                const GLubyte *g = got[y][x], *w = want[x / (W / CELLS)];
                printf("  pixel %d,%d is %d %d %d %d instead of %d %d %d %d\n", x, y, g[0], g[1], g[2], g[3], w[0], w[1], w[2], w[3]);
                return 0;
            }
    return 1;
}

int main(void) {
    const char *v;
    setenv("PAN_MESA_DEBUG", "gl3", 0); /* as in the session: /etc/X11/Xsession.d/90permux-opengl */
    dpy = eglGetPlatformDisplay(EGL_PLATFORM_SURFACELESS_MESA, EGL_DEFAULT_DISPLAY, NULL);
    if (!eglInitialize(dpy, NULL, NULL) || !eglBindAPI(EGL_OPENGL_API)) { printf("FAIL no EGL\n"); return 1; }

    v = context(3, 3);
    result(v && !strncmp(v, "3.3", 3), "a program that asks for 3.3 gets 3.3");
    if (v) printf("  %s, %s\n", (const char *)glGetString(GL_RENDERER), v);
    result(!context(4, 6), "one that asks for 4.6 does not");
    v = context(4, 3);
    result(v && !strncmp(v, "4.3", 3), "one that asks for 4.3 gets 4.3");
    if (!v) return 1;

    GLint most[3], bindings;
    glGetIntegerv(GL_MAX_VERTEX_SHADER_STORAGE_BLOCKS, &most[0]);
    glGetIntegerv(GL_MAX_FRAGMENT_SHADER_STORAGE_BLOCKS, &most[1]);
    glGetIntegerv(GL_MAX_COMPUTE_SHADER_STORAGE_BLOCKS, &most[2]);
    glGetIntegerv(GL_MAX_SHADER_STORAGE_BUFFER_BINDINGS, &bindings);
    printf("  storage buffers: %d %d %d, %d places\n", most[0], most[1], most[2], bindings);
    result(most[0] >= 12 && most[1] >= 12 && most[2] >= 12 && bindings >= 16, "enough storage buffers for Blender");
    glGetError();
    result(!glCreateShader(GL_GEOMETRY_SHADER) && glGetError() == GL_INVALID_ENUM, "a geometry shader is refused, not a crash");

    GLuint vao, from_buffer[CELLS], from_attribute[CELLS];
    for (int i = 0; i < CELLS; i++) { from_buffer[i] = 10 + i; from_attribute[i] = 100 + i; }
    glGenVertexArrays(1, &vao);
    glBindVertexArray(vao);
    glBindBufferBase(GL_SHADER_STORAGE_BUFFER, 10, buffer(GL_SHADER_STORAGE_BUFFER, from_buffer, sizeof from_buffer));
    buffer(GL_ARRAY_BUFFER, from_attribute, sizeof from_attribute);
    glVertexAttribIPointer(0, 1, GL_UNSIGNED_INT, 0, NULL);
    glVertexAttribDivisor(0, 1);
    glEnableVertexAttribArray(0);
    GLuint cells = program(cell_vertex, cell_fragment, NULL);
    target(GL_RGBA8UI, W, H, 0);
    const GLuint none[4] = {0};

    /* Vertices from a storage buffer, base instance: 5 instances from cell 3 */
    glUseProgram(cells);
    glClearBufferuiv(GL_COLOR, 0, none);
    glDrawArraysInstancedBaseInstance(GL_TRIANGLE_STRIP, 0, 4, 5, 3);
    GLubyte want[CELLS][4] = {{0}};
    for (int i = 3; i < CELLS; i++) memcpy(want[i], (GLubyte[4]){10 + i, 100 + i, i - 3, 1}, 4);
    result(cells_are(want), "storage buffer in a vertex shader, base instance, instanced attribute");
    glDrawArraysInstancedBaseInstance(GL_TRIANGLE_STRIP, 0, 4, 1, 0);
    memcpy(want[0], (GLubyte[4]){10, 100, 0, 1}, 4);
    result(cells_are(want), "the base instance goes back to zero");

    /* Draws that a compute shader decides, as the draw manager of Blender does */
    const char *decide =
        "#version 430\nlayout(local_size_x = 1) in;\n"
        "struct Draw { uint count, instances, first; int base_vertex; uint base_instance; };\n"
        "layout(binding = 3, std430) writeonly buffer Draws { Draw draws[]; };\n"
        "layout(binding = 11, std430) readonly buffer Order { uint order[]; };\n"
        "void main() { uint n = gl_GlobalInvocationID.x; draws[n] = Draw(4u, order[n] == 5u ? 0u : 1u, 0u, 4, order[n]); }\n";
    GLuint compute = program(NULL, NULL, decide), order[4] = {6, 1, 5, 2};
    const GLushort indices[4] = {0, 1, 2, 3};
    GLuint draws = buffer(GL_DRAW_INDIRECT_BUFFER, NULL, 4 * 20);
    buffer(GL_ELEMENT_ARRAY_BUFFER, indices, sizeof indices);
    glBindBufferBase(GL_SHADER_STORAGE_BUFFER, 3, draws);
    glBindBufferBase(GL_SHADER_STORAGE_BUFFER, 11, buffer(GL_SHADER_STORAGE_BUFFER, order, sizeof order));
    glClearBufferuiv(GL_COLOR, 0, none);
    glUseProgram(compute);
    glDispatchCompute(4, 1, 1);
    glMemoryBarrier(GL_COMMAND_BARRIER_BIT);
    glUseProgram(cells);
    glMultiDrawElementsIndirect(GL_TRIANGLE_STRIP, GL_UNSIGNED_SHORT, NULL, 4, 0);
    memset(want, 0, sizeof want);
    for (int i = 0; i < 4; i++) if (order[i] != 5) memcpy(want[order[i]], (GLubyte[4]){10 + order[i], 100 + order[i], 0, i + 1}, 4);
    result(cells_are(want), "indirect draws written by a compute shader");

    /* The same many times in one frame, each round adding to what is already drawn */
    const char *add_fragment = "#version 430\nflat in uvec4 colour; layout(location = 0) out vec4 o; void main() { o = vec4(1.0 / 255.0, float(colour.y) * 0.0, 0, 0); }\n";
    GLuint add = program(cell_vertex, add_fragment, NULL);
    target(GL_RGBA8, W, H, 0);
    glClearColor(0, 0, 0, 0);
    glClear(GL_COLOR_BUFFER_BIT);
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE);
    for (int i = 0; i < 100; i++) {
        glUseProgram(compute);
        glDispatchCompute(4, 1, 1);
        glMemoryBarrier(GL_COMMAND_BARRIER_BIT | GL_SHADER_STORAGE_BARRIER_BIT);
        glUseProgram(add);
        glMultiDrawElementsIndirect(GL_TRIANGLE_STRIP, GL_UNSIGNED_SHORT, NULL, 4, 0);
    }
    GLubyte line[W][4];
    int right = 1;
    glReadPixels(0, H / 2, W, 1, GL_RGBA, GL_UNSIGNED_BYTE, line);
    for (int x = 0; x < W; x++) { int c = x / 8; right &= line[x][0] == (c == 6 || c == 1 || c == 2 ? 100 : 0); }
    result(right, "100 rounds of compute and drawing in one frame");
    glDisable(GL_BLEND);

    /* Both cores of the GPU have to be counted */
    GLuint query, seen = 0;
    glGenQueries(1, &query);
    target(GL_RGBA8UI, 1920, 1200, 0);
    glUseProgram(cells);
    glBeginQuery(GL_SAMPLES_PASSED, query);
    glDrawArraysInstancedBaseInstance(GL_TRIANGLE_STRIP, 0, 4, 8, 0);
    glEndQuery(GL_SAMPLES_PASSED);
    glGetQueryObjectuiv(query, GL_QUERY_RESULT, &seen);
    result(seen == 1920 * 1200, "occlusion query");

    /* Sixteen storage buffers at once, shared memory and barriers */
    char many[4000] = "#version 430\nlayout(local_size_x = 64) in;\nshared uint seen[64];\n", add_line[200];
    for (int i = 0; i < 16; i++) { snprintf(add_line, sizeof add_line, "layout(binding = %d, std430) buffer B%d { uint v%d[]; };\n", i, i, i); strcat(many, add_line); }
    strcat(many, "void main() { uint i = gl_LocalInvocationIndex, g = gl_WorkGroupID.x, sum = 0u; seen[i] = g * 1000u + i; barrier();\n"
                 "for (uint n = 0u; n < 64u; n++) sum += seen[n]; v0[g * 64u + i] = sum");
    for (int i = 1; i < 16; i++) { snprintf(add_line, sizeof add_line, " + v%d[%d]", i, i); strcat(many, add_line); }
    strcat(many, "; }\n");
    GLuint sixteen = program(NULL, NULL, many), out = 0, wanted = 0;
    for (int i = 0; i < 16; i++) {
        GLuint data[1024] = {0};
        data[i] = 1u << i;
        if (i) wanted += 1u << i;
        GLuint b = buffer(GL_SHADER_STORAGE_BUFFER, data, sizeof data);
        glBindBufferBase(GL_SHADER_STORAGE_BUFFER, i, b);
        if (!i) out = b;
    }
    glUseProgram(sixteen);
    glDispatchCompute(16, 1, 1);
    glMemoryBarrier(GL_BUFFER_UPDATE_BARRIER_BIT);
    GLuint got[1024];
    glBindBuffer(GL_SHADER_STORAGE_BUFFER, out);
    glGetBufferSubData(GL_SHADER_STORAGE_BUFFER, 0, sizeof got, got);
    right = 1;
    for (GLuint i = 0; i < 1024; i++) right &= got[i] == 64 * (i / 64) * 1000 + 2016 + wanted;
    result(right, "16 storage buffers, shared memory and barriers");

    /* Image written by a compute shader, read by a fragment shader through a view of another format */
    GLuint image, view;
    glGenTextures(1, &image);
    glBindTexture(GL_TEXTURE_2D, image);
    glTexStorage2D(GL_TEXTURE_2D, 1, GL_RGBA8, W, H);
    glUseProgram(program(NULL, NULL, "#version 430\nlayout(local_size_x = 8, local_size_y = 8) in; layout(binding = 0, rgba8) writeonly uniform image2D i;\n"
                                     "void main() { ivec2 p = ivec2(gl_GlobalInvocationID.xy); imageStore(i, p, vec4(p, p.x ^ p.y, 255) / 255.0); }\n"));
    glBindImageTexture(0, image, 0, GL_FALSE, 0, GL_WRITE_ONLY, GL_RGBA8);
    glDispatchCompute(W / 8, H / 8, 1);
    glMemoryBarrier(GL_TEXTURE_FETCH_BARRIER_BIT);
    glGenTextures(1, &view);
    glTextureView(view, GL_TEXTURE_2D, image, GL_RGBA8UI, 0, 1, 0, 1);
    target(GL_RGBA8UI, W, H, 0);
    glBindTexture(GL_TEXTURE_2D, view);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    const char *full = "#version 430\nvoid main() { gl_Position = vec4(vec2(gl_VertexID & 1, gl_VertexID >> 1) * 4.0 - 1.0, 0, 1); }\n";
    glUseProgram(program(full, "#version 430\nlayout(binding = 0) uniform usampler2D t; layout(location = 0) out uvec4 o; void main() { o = texelFetch(t, ivec2(gl_FragCoord.xy), 0); }\n", NULL));
    glDrawArrays(GL_TRIANGLES, 0, 3);
    GLubyte pixels[H][W][4];
    glReadPixels(0, 0, W, H, GL_RGBA_INTEGER, GL_UNSIGNED_BYTE, pixels);
    right = 1;
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) right &= !memcmp(pixels[y][x], (GLubyte[4]){x, y, x ^ y, 255}, 4);
    result(right, "image written by a compute shader, texture view");
    result(glGetError() == GL_NO_ERROR, "no OpenGL error");

    /* What a flush costs: at the size of the screen, a compute shader between two draws */
    GLuint big = target(GL_RGBA8UI, 1920, 1200, 0);
    (void)big;
    glBindBufferBase(GL_SHADER_STORAGE_BUFFER, 10, buffer(GL_SHADER_STORAGE_BUFFER, from_buffer, sizeof from_buffer));
    glBindBufferBase(GL_SHADER_STORAGE_BUFFER, 3, draws);
    glBindBufferBase(GL_SHADER_STORAGE_BUFFER, 11, buffer(GL_SHADER_STORAGE_BUFFER, order, sizeof order));
    glBindBuffer(GL_DRAW_INDIRECT_BUFFER, draws);
    double start = now();
    for (int i = 0; i < 60; i++) {
        glUseProgram(compute);
        glDispatchCompute(4, 1, 1);
        glMemoryBarrier(GL_COMMAND_BARRIER_BIT);
        glUseProgram(cells);
        glMultiDrawElementsIndirect(GL_TRIANGLE_STRIP, GL_UNSIGNED_SHORT, NULL, 4, 0);
    }
    glFinish();
    printf("TIME %.2f ms for each compute shader followed by an indirect draw, at 1920x1200\n", (now() - start) * 1000 / 60);
    return failed;
}
