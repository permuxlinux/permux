/* A steady load, the same work whatever the processor does with it, to compare settings with measure-power.py:
 *   gcc -O2 -pthread -o duty duty.c && ./duty THREADS WORK PERIOD_US
 * Each thread does WORK thousand steps every PERIOD_US, like an application that draws pictures. Says how many were late. */
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

static long work, period;
static volatile int stop;
static _Atomic long done, late;

static void *thread(void *arg) {
    static __thread uint32_t data[1 << 15];     /* 128 KB: beyond the first cache */
    uint32_t x = (uint32_t)(uintptr_t)arg + 1;
    struct timespec next; clock_gettime(CLOCK_MONOTONIC, &next);
    usleep((uintptr_t)arg * 700 % period);
    clock_gettime(CLOCK_MONOTONIC, &next);
    while (!stop) {
        for (long i = 0; i < work * 1000; i++) { x ^= x << 13; x ^= x >> 17; x ^= x << 5; data[x & 32767] += x; }
        next.tv_nsec += period * 1000; while (next.tv_nsec >= 1000000000) { next.tv_nsec -= 1000000000; next.tv_sec++; }
        struct timespec now; clock_gettime(CLOCK_MONOTONIC, &now);
        done++;
        if (now.tv_sec > next.tv_sec || (now.tv_sec == next.tv_sec && now.tv_nsec > next.tv_nsec)) { late++; next = now; }
        else clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &next, 0);
    }
    return (void *)(uintptr_t)data[x & 32767];
}

static void end(int s) { (void)s; stop = 1; }

int main(int argc, char **argv) {
    if (argc != 4) return 2;
    int n = atoi(argv[1]); work = atol(argv[2]); period = atol(argv[3]);
    signal(SIGTERM, end); signal(SIGINT, end);
    struct timespec a, b; clock_gettime(CLOCK_MONOTONIC, &a);
    pthread_t t[64]; for (int i = 0; i < n && i < 64; i++) pthread_create(&t[i], 0, thread, (void *)(uintptr_t)i);
    for (int i = 0; i < n && i < 64; i++) pthread_join(t[i], 0);
    clock_gettime(CLOCK_MONOTONIC, &b);
    double s = b.tv_sec - a.tv_sec + (b.tv_nsec - a.tv_nsec) / 1e9;
    printf("%ld done, %ld late, %.1f million steps a second\n", (long)done, (long)late, done * work / 1000.0 / s);
}