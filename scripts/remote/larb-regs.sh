# Read-only: per-port IOMMU enable (bit 0) of the two display larbs.
export LC_ALL=C
for b in 0x1401c000 0x1401d000; do printf "larb $b:"; for p in 0 1 2 3 4 5 6 7 8; do printf " P$p=%s" $(busybox devmem $(printf '0x%x' $((b + 0x380 + 4*p))) 32); done; echo; done
b=$(ls -d /proc/device-tree/soc/ovl@14002000); xxd -p $b/iommus | fold -w 16; ls -l /sys/bus/platform/devices/14002000.ovl/iommu_group/devices | tail -3
dmesg | grep -iE 'iommu.*fault|fault.*larb' | tail -5
