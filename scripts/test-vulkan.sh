#!/bin/bash
# Compiles mesa/test-vulkan.c in the chroot of build-vulkan.sh and runs it on this GPU. As root with WORK set, on the Chromebook
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); c=${WORK:?set WORK}/vulkan-chroot t=$WORK/vulkan-chroot/test
rm -rf "$t"; mkdir "$t"; cp "$here/mesa/test-vulkan.c" "$t/"
cat > "$t/full.vert" <<'EOF'
#version 450
void main() { gl_Position = vec4(vec2(gl_VertexIndex % 3 & 1, gl_VertexIndex % 3 >> 1) * 4 - 1, 0, 1); }
EOF
cat > "$t/full.frag" <<'EOF'
#version 450
layout(location = 0) out vec4 colour;
void main() { colour = vec4(10.0 / 255, 0, 0, 1); }
EOF
cat > "$t/full.comp" <<'EOF'
#version 450
layout(local_size_x = 64) in;
layout(binding = 0) buffer Out { uint result[]; };
shared uint seen[64];
void main() {
  uint i = gl_LocalInvocationIndex, g = gl_WorkGroupID.x;
  seen[i] = g * 1000 + i;
  barrier();
  uint sum = 0;
  for (uint n = 0; n < 64; n++) sum += seen[n];
  result[g * 64 + i] = sum + seen[(i + 1) % 64];
}
EOF
cat > "$t/build.sh" <<'EOF'
cd /test
for s in vert frag comp; do glslangValidator -V --target-env vulkan1.3 --vn $s -o $s.h full.$s > /dev/null; done
[ -f /usr/include/vulkan/vulkan.h ] || apt-get -qq -y --no-install-recommends install libvulkan-dev > /dev/null
gcc -O1 -Wall -Wno-unused-result -o test-vulkan test-vulkan.c -lvulkan
EOF
unshare --mount bash -c 'mount -t proc proc "$0/proc"; mount --rbind /dev "$0/dev"; exec chroot "$0" /usr/bin/env -i PATH=/usr/sbin:/usr/bin HOME=/tmp LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive bash -e /test/build.sh' "$c"
before=$(dmesg | wc -l)
r=0; "$t/test-vulkan" || r=$?
dmesg | tail -n +$((before + 1)) | grep -iE 'panfrost|gpu|fault' && { echo "FAIL the kernel saw GPU errors"; r=1; } || echo "PASS no GPU error in the kernel log"
exit $r