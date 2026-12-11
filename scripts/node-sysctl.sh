#!/usr/bin/env bash
# node-sysctl.sh — inotify limitlerini artirarak Alloy'un "too many open files" hatasini onler
# Kullanim: sudo bash scripts/node-sysctl.sh

set -euo pipefail

CONF="/etc/sysctl.d/99-homelab.conf"

SYSCTL_SETTINGS=(
  "fs.inotify.max_user_watches=524288"
  "fs.inotify.max_user_instances=1024"
)

if [[ $EUID -ne 0 ]]; then
  echo "Bu script root yetkisi gerektirir. 'sudo' ile calistirin."
  exit 1
fi

echo "inotify limitleri ayarlaniyor..."

# Calisma aninda uygula
for setting in "${SYSCTL_SETTINGS[@]}"; do
  sysctl -w "$setting"
done

# Make it persistent
printf '%s\n' "# Homelab inotify limitleri (Alloy log streaming)" \
  "${SYSCTL_SETTINGS[@]}" > "$CONF"

echo "Ayarlar $CONF dosyasina yazildi ve aninda uyguland."
echo "Dogrulama:"
sysctl fs.inotify.max_user_watches fs.inotify.max_user_instances
