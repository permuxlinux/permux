# Shared by the commands of /usr/lib/permux/commands. Sourced, never run.
export LC_ALL=C.UTF-8

die() { echo "$*" >&2; exit 1; }

# The help of a command is the comment at its top
help() { sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; }

# Starts the command again as root, asking for the password when needed
as_root() { [ "$(id -u)" = 0 ] || exec sudo -- "$0" "$@"; }

# The person using the desktop, also when the command was started with sudo
desktop_user() { [ "$(id -u)" != 0 ] && id -un || { [ -n "${SUDO_USER:-}" ] && echo "$SUDO_USER" || loginctl list-sessions --no-legend | awk '$4=="seat0" && $3!="sddm" && $3!="lightdm"{print $3; exit}'; }; }

# Runs something in the desktop session of that person
in_session() {
  local u uid; u=$(desktop_user); [ -n "$u" ] || die "Nobody is using the desktop."
  uid=$(id -u "$u")
  local e=(XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus")
  if [ "$(id -u)" = 0 ]; then sudo -u "$u" -- env "${e[@]}" "$@"; else env "${e[@]}" "$@"; fi
}

# First line of a file, nothing when it does not exist
get() { local v=; { IFS= read -r v < "$1"; } 2>/dev/null || true; echo "$v"; }

# Not the one of a gamepad or a mouse
battery() { local b; for b in /sys/class/power_supply/*; do [ "$(get "$b/type")" = Battery ] && [ "$(get "$b/scope")" != Device ] && { echo "$b"; return; }; done; return 1; }
