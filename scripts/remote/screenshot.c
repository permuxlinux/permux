/* Saves what the display controller really shows, whatever drew it: login screen, boot logo, console. As root:
 *   gcc -O2 -I/usr/include/libdrm -o screenshot screenshot.c -ldrm
 *   ./screenshot out.ppm                   one picture
 *   ./screenshot film-%03d.ppm 60 250      60 pictures at a quarter of the size, one every 250 ms, for example during a start
 * Only plain (not compressed) 32-bit pictures. */
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <linux/dma-buf.h>
#include <xf86drm.h>
#include <xf86drmMode.h>
#include <drm_fourcc.h>

static int save(const char *name, int step, int quiet) {
    for (int card = 0; card < 4; card++) {
        char path[32]; snprintf(path, sizeof path, "/dev/dri/card%d", card);
        int fd = open(path, O_RDWR | O_CLOEXEC), done = 0;
        if (fd < 0) continue;
        drmDropMaster(fd);
        drmSetClientCap(fd, DRM_CLIENT_CAP_UNIVERSAL_PLANES, 1);
        drmModePlaneRes *planes = drmModeGetPlaneResources(fd);
        for (uint32_t i = 0; planes && !done && i < planes->count_planes; i++) {
            drmModePlane *p = drmModeGetPlane(fd, planes->planes[i]);
            if (!p || !p->fb_id || !p->crtc_id) continue;
            drmModeFB2 *fb = drmModeGetFB2(fd, p->fb_id);
            if (!fb) continue;
            if (!quiet) printf("plane %u: %ux%u format %.4s modifier %llx\n", p->plane_id, fb->width, fb->height, (char *)&fb->pixel_format, (unsigned long long)fb->modifier);
            if (fb->width < 800 || !name) continue;
            int buf; size_t size = (size_t)fb->pitches[0] * fb->height;
            if (drmPrimeHandleToFD(fd, fb->handles[0], O_RDONLY, &buf)) { perror("export"); continue; }
            uint8_t *m = mmap(0, size, PROT_READ, MAP_SHARED, buf, fb->offsets[0]);
            if (m == MAP_FAILED) { perror("mmap"); close(buf); continue; }
            struct dma_buf_sync s = {.flags = DMA_BUF_SYNC_START | DMA_BUF_SYNC_READ}; ioctl(buf, DMA_BUF_IOCTL_SYNC, &s);
            FILE *out = fopen(name, "wb"); fprintf(out, "P6 %u %u 255\n", fb->width / step, fb->height / step);
            int bgr = fb->pixel_format == DRM_FORMAT_XRGB8888 || fb->pixel_format == DRM_FORMAT_ARGB8888;
            for (uint32_t y = 0; y < fb->height / step; y++) for (uint32_t x = 0; x < fb->width / step; x++) {
                uint8_t *q = m + y * step * (size_t)fb->pitches[0] + 4 * x * step, c[3] = {q[bgr ? 2 : 0], q[1], q[bgr ? 0 : 2]};
                fwrite(c, 1, 3, out);
            }
            fclose(out); munmap(m, size); close(buf); done = 1;
        }
        close(fd);      /* also releases the handles */
        if (done) return 1;
    }
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 4) return !save(argc > 1 ? argv[1] : 0, 1, 0);
    int count = atoi(argv[2]), wait = atoi(argv[3]);
    for (int i = 0; i < count; i++) {
        struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
        char name[256]; snprintf(name, sizeof name, argv[1], i);
        int ok = save(name, 4, 1);
        printf("%03d %ld.%02ld s%s\n", i, (long)t.tv_sec, t.tv_nsec / 10000000, ok ? "" : " nothing"); fflush(stdout);
        usleep(wait * 1000);
    }
    return 0;
}