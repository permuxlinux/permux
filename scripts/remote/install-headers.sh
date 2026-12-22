
# Installs the kernel headers sent by send-packages.sh, then proves that they work: builds a module, and loads it when
# the kernel they belong to is the running one.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
cd /var/tmp/permux-debs || exit 1
newest() { ls "${1}"_*.deb | sort -V | tail -1; }
meta=$(newest linux-headers-permux); p=$(dpkg-deb -f "$meta" Depends | grep -oE 'linux-headers-[^ ,]+' | head -1); k=${p#linux-headers-}
echo "### headers of $k, running $(uname -r)"
systemd-run --quiet --wait --pipe --unit=permux-headers --setenv=DEBIAN_FRONTEND=noninteractive --setenv=LC_ALL=C --working-directory="$PWD" \
  sh -c "apt-get -q update; apt-get -q -y --no-install-recommends --reinstall install './$meta' './$(newest "$p")'" > /var/log/permux-headers.log 2>&1; r=$?
grep -E '^(Setting up (linux|gcc|make|libc6-dev)|E:|Need to get|After this)|rror' /var/log/permux-headers.log
[ $r = 0 ] || { tail -15 /var/log/permux-headers.log; exit 1; }
[ -z "$(dpkg --audit)" ] && echo "packages ok"; du -sh "/usr/src/$p" | cut -f1; gcc --version | head -1

t=$(mktemp -d); cd "$t" || exit 1
cat > permux_hello.c <<'EOF'
#include <linux/module.h>
#include <linux/platform_device.h>
#include <linux/usb.h>
#include <linux/i2c.h>
#include <net/cfg80211.h>
static int __init hello(void) { pr_info("permux_hello: loaded, %d HZ\n", HZ); return 0; }
static void __exit bye(void) { pr_info("permux_hello: removed\n"); }
module_init(hello); module_exit(bye);
MODULE_DESCRIPTION("Permux headers test"); MODULE_LICENSE("GPL");
EOF
echo 'obj-m := permux_hello.o' > Makefile
echo "### build"; make -C "/lib/modules/$k/build" M="$PWD" modules 2>&1 | tail -25
[ -f permux_hello.ko ] || { echo "FAIL no module"; rm -rf "$t"; exit 1; }
v=$(modinfo -F vermagic permux_hello.ko); o=$(modinfo -k "$k" -F vermagic "$(find "/lib/modules/$k/kernel" -name '*.ko*' | head -1)")
echo "built:  $v"; echo "kernel: $o"; [ "$v" = "$o" ] && echo "PASS same kernel" || echo "FAIL other kernel"
if [ "$(uname -r)" = "$k" ]; then
  insmod permux_hello.ko && rmmod permux_hello && journalctl -k -b --no-pager -o cat | grep permux_hello | tail -2 && echo "PASS loads and unloads"
else
  echo "not loaded: $k is not the running kernel"
fi
cd /; rm -rf "$t"
