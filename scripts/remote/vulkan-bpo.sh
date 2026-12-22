# Tries the Vulkan driver of trixie-backports from a temporary directory; installs nothing.
export LC_ALL=C
t=/var/tmp/vkbpo; rm -rf $t; mkdir -p $t; cd $t; chmod 777 $t
apt-get -q download -t trixie-backports mesa-vulkan-drivers 2>&1 | tail -1
dpkg-deb -f mesa-vulkan-drivers*.deb Version Depends; dpkg-deb -x mesa-vulkan-drivers*.deb x
so=$(find x -name 'libvulkan_panfrost.so'); ldd $so | grep 'not found'
printf '{"ICD":{"api_version":"1.4.0","library_path":"%s"},"file_format_version":"1.0.0"}' "$t/$so" > icd.json
for e in A=1 PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1; do echo "### $e"
sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 VK_DRIVER_FILES=$t/icd.json $e vulkaninfo --summary 2>&1 | sed -n '/WARN\|ERROR\|Devices/,$p' | head -24; done
cd /; rm -rf $t
