#!/bin/bash
# Read-only: what in the current kernel config costs speed, size or boot time.
here=$(cd "$(dirname "$0")/.." && pwd)
cd "$HOME/cm1406"; c=build/.config
echo "y=$(grep -c '=y' $c) m=$(grep -c '=m' $c)"; ls -l build/arch/arm64/boot/Image; du -sh modroot/lib/modules/* 2>/dev/null
grep -E '^CONFIG_(ARCH_[A-Z0-9]+|CC_VERSION_TEXT|HZ_?[0-9]*|PREEMPT.*|NR_CPUS|LTO_.*|CC_OPTIMIZE.*|DEBUG_.*|KASAN.*|UBSAN.*|PROVE_.*|LOCKDEP|FTRACE|FUNCTION_TRACER|KPROBES|SCHED_DEBUG|SLUB_.*|INIT_ON_.*|INIT_STACK.*|ZRAM.*|ZSWAP.*|LRU_GEN.*|TCP_CONG.*|DEFAULT_TCP.*|CPU_FREQ_DEFAULT.*|CPU_FREQ_GOV.*|CPU_IDLE.*|ENERGY_MODEL|SCHED_MC|SCHED_CLUSTER|UCLAMP.*|TRANSPARENT_HUGEPAGE.*|RCU_.*|NO_HZ.*|CFI.*|SHADOW_CALL.*|STACKPROTECTOR.*|RANDOMIZE.*|ARM64_[A-Z0-9_]+|KERNEL_.*|MODULE_COMPRESS.*|IOSCHED.*|MQ_IOSCHED.*|BFQ.*|WQ_POWER.*|DRM_[A-Z]+|IKCONFIG.*|KSM|PSI.*|HARDENED.*|FORTIFY.*|BTRFS_FS|USB_STORAGE|USB_UAS|MEMCG|NUMA.*|KEXEC.*|CRYPTO_(ZSTD|LZ4|SHA256.*ARM.*|AES_ARM.*))=[ym0-9"]' $c | paste -s -d' ' | fold -sw 220
echo; echo "### ours"; cat "$here/scripts/build-mainline.sh"
which clang ld.lld; nproc; free -g | sed -n 2p
echo "### panfrost close path"; cd linux-next; git status --short | head -20; git log --oneline -3
grep -n 'panfrost_job_close' -A32 drivers/gpu/drm/panfrost/panfrost_job.c | head -60
sed -n '/static irqreturn_t panfrost_mmu_irq_handler_thread/,/^}/p' drivers/gpu/drm/panfrost/panfrost_mmu.c
