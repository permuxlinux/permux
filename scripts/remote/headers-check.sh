#!/bin/bash
# Builds a tiny module with the installed headers, loads it and removes it: what DKMS and others need. As root on the Chromebook.
export LC_ALL=C; set -e; d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; cd "$d"
for t in make gcc; do command -v $t > /dev/null || { echo "$t is missing: apt install build-essential"; exit 1; }; done
cat > permux_hello.c <<'E'
#include <linux/module.h>
static int __init hello(void) { pr_info("permux_hello: loaded\n"); return 0; }
static void __exit bye(void) { pr_info("permux_hello: removed\n"); }
module_init(hello); module_exit(bye);
MODULE_LICENSE("GPL");
E
echo 'obj-m := permux_hello.o' > Makefile
make -C "/lib/modules/$(uname -r)/build" M="$d" modules 2>&1 | tail -6
insmod permux_hello.ko; rmmod permux_hello; dmesg | tail -4 | grep permux_hello
modinfo -F vermagic permux_hello.ko
echo "PASS the headers of $(uname -r) work"