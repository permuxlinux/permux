cat > /usr/local/bin/blender <<'EOF'
#!/bin/bash
# Blender needs OpenGL 4.3; Panfrost only has 3.1 on the Mali-G57 (and no Vulkan), so the CPU draws it.
exec env LIBGL_ALWAYS_SOFTWARE=1 /usr/bin/blender "$@"
EOF
chmod 755 /usr/local/bin/blender; grep -h ^Exec /usr/share/applications/*blender*.desktop; sudo -iu linux sh -c 'command -v blender'
