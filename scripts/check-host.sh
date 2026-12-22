#!/bin/bash
# Lists the build host's resources and which required tools are missing.
id -un
. /etc/os-release; echo "$PRETTY_NAME"
nproc
free -g | sed -n 2p
df -h / | tail -1
sudo -n true 2>/dev/null && echo "sudo: passwordless" || echo "sudo: password required"
for t in gcc clang aarch64-linux-gnu-gcc flex bison bc dtc mkimage dumpimage futility cgpt lz4 zstd unzip \
         debootstrap qemu-aarch64-static debugfs btrfs git python3; do
  command -v "$t" >/dev/null && echo "OK $t" || echo "MISSING $t"
done
