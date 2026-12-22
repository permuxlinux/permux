export LC_ALL=C DEBIAN_FRONTEND=noninteractive
apt-get -q -y --no-install-recommends install vulkan-tools 2>&1 | tail -1
u() { sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 "$@"; }
echo "### default"; u vulkaninfo --summary 2>&1 | grep -vE '^(VK_|$)' | tail -25
echo "### panvk only"; u VK_DRIVER_FILES=/usr/share/vulkan/icd.d/panfrost_icd.json vulkaninfo --summary 2>&1 | tail -12
echo "### panvk forced"; u VK_DRIVER_FILES=/usr/share/vulkan/icd.d/panfrost_icd.json PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1 vulkaninfo --summary 2>&1 | tail -22
apt-cache policy mesa-vulkan-drivers | head -8
