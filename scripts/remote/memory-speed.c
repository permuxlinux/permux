/* Speed of the memory, to know whether it runs at its full clock: memory-speed [threads]
 * Build: aarch64-linux-gnu-gcc -O3 -static -pthread -o memory-speed memory-speed.c */
#define _GNU_SOURCE
#include <arm_neon.h>
#include <pthread.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define SIZE (96UL << 20)
static int kind, count, cpus[8];
static double speed[8];
static pthread_barrier_t gate;

static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }

static void *run(void *arg)
{
	long n = (long)arg;
	cpu_set_t set; CPU_ZERO(&set); CPU_SET(cpus[n], &set); sched_setaffinity(0, sizeof set, &set);
	unsigned char *a = aligned_alloc(4096, SIZE), *b = aligned_alloc(4096, SIZE);
	memset(a, 1, SIZE); memset(b, 2, SIZE);
	uint8x16_t sum = vdupq_n_u8(0);
	pthread_barrier_wait(&gate);
	double start = now(), end; unsigned long done = 0;
	do {
		if (kind == 0) for (unsigned long i = 0; i < SIZE; i += 64) sum = veorq_u8(sum, veorq_u8(veorq_u8(vld1q_u8(a + i), vld1q_u8(a + i + 16)), veorq_u8(vld1q_u8(a + i + 32), vld1q_u8(a + i + 48))));
		else if (kind == 1) memset(a, done, SIZE);
		else { memcpy(b, a, SIZE); __asm__ volatile("" : : "r"(b) : "memory"); }
		done += SIZE;
	} while ((end = now()) - start < 1.5);
	volatile unsigned char keep = vgetq_lane_u8(sum, 0); (void)keep;
	speed[n] = done / (end - start) / 1e9;
	free(a); free(b);
	return NULL;
}

int main(int argc, char **argv)
{
	static const char *names[] = { "read", "write", "copy" };
	static const struct { const char *name; int n, cpu[8]; } sets[] = {
		{ "one big core", 1, { 6 } }, { "one small core", 1, { 0 } }, { "all cores", 8, { 6, 7, 0, 1, 2, 3, 4, 5 } } };
	for (unsigned s = 0; s < 3; s++) for (kind = 0; kind < 3; kind++) {
		pthread_t t[8]; double total = 0;
		count = sets[s].n; memcpy(cpus, sets[s].cpu, sizeof cpus); pthread_barrier_init(&gate, NULL, count);
		for (long i = 0; i < count; i++) pthread_create(&t[i], NULL, run, (void *)i);
		for (int i = 0; i < count; i++) { pthread_join(t[i], NULL); total += speed[i]; }
		printf("%-15s %-6s %.1f GB/s\n", sets[s].name, names[kind], total);
	}
}
