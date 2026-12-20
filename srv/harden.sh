#!/usr/bin/env bash
# TIMPRINT server himoyasi (2.16.0, 20.12.2026):
#   1) avtomatik xavfsizlik yangilanishlari (unattended-upgrades);
#   2) fail2ban — SSH'ga parol terib ko'rgan IP'larni bloklaydi;
#   3) ufw — faqat SSH, 80 va 443 portlar ochiq (boshqa ochiq port topilsa ufw yoqilmaydi).
# Ishga tushirish (serverda, root):  curl -fsSL https://timaten88.github.io/timprint-hisob/srv/harden.sh | bash
# Qayta ishga tushirish xavfsiz.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "root bo'lib ishga tushiring"; exit 1; }
command -v apt-get >/dev/null || { echo "Bu skript faqat Debian/Ubuntu uchun"; exit 1; }
export DEBIAN_FRONTEND=noninteractive

echo "→ 1/3 Paketlar o'rnatilmoqda…"
apt-get update -qq
apt-get install -y -qq unattended-upgrades fail2ban ufw >/dev/null
apt-get install -y -qq python3-systemd >/dev/null 2>&1 || true

cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
systemctl enable --now unattended-upgrades >/dev/null 2>&1 || true
echo "  ✓ avtomatik xavfsizlik yangilanishlari yoqildi"

echo "→ 2/3 fail2ban (SSH himoyasi)…"
SSHP="$( { sshd -T 2>/dev/null || true; } | awk '$1=="port"{print $2; exit}' || true)"
if [ -z "$SSHP" ]; then SSHP="$(grep -hiE '^[[:space:]]*Port[[:space:]]+[0-9]+' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null | awk '{print $2; exit}' || true)"; fi
SSHP="${SSHP:-22}"
{
  echo "[sshd]"
  echo "enabled = true"
  echo "port = $SSHP"
  echo "maxretry = 6"
  echo "findtime = 10m"
  echo "bantime = 1h"
  echo "bantime.increment = true"
  echo "bantime.maxtime = 1w"
  if [ ! -f /var/log/auth.log ]; then echo "backend = systemd"; fi
} > /etc/fail2ban/jail.d/timprint.local
systemctl enable fail2ban >/dev/null 2>&1 || true
systemctl restart fail2ban || true
sleep 3
if fail2ban-client status sshd >/dev/null 2>&1; then
  echo "  ✓ fail2ban ishlayapti (SSH porti $SSHP)"
else
  echo "  ⚠️ fail2ban ishga tushmadi — tekshiring: journalctl -u fail2ban -n 30"
fi

echo "→ 3/3 Tarmoq to'sig'i (ufw)…"
OTHER="$( { ss -H -ltn 2>/dev/null || true; } | awk '{print $4}' | grep -vE '^(127\.|\[::1\]|::1)' | sed -E 's/.*:([0-9]+)$/\1/' | sort -un | grep -vxE "${SSHP}|80|443" || true)"
if ! command -v ss >/dev/null; then
  echo "  ⚠️ ufw YOQILMADI: «ss» buyrug'i yo'q (ochiq portlarni tekshirib bo'lmadi)"
elif [ -n "$OTHER" ]; then
  echo "  ⚠️ ufw YOQILMADI: tashqariga ochiq boshqa portlar bor: $(echo "$OTHER" | tr '\n' ' ')"
  echo "     Bu natijani Claude'ga yuboring."
else
  ufw allow "${SSHP}/tcp" >/dev/null
  ufw allow 80/tcp >/dev/null
  ufw allow 443/tcp >/dev/null
  ufw allow 443/udp >/dev/null
  ufw --force enable >/dev/null
  echo "  ✓ ufw yoqildi: ochiq portlar — $SSHP (SSH), 80, 443"
fi

echo
echo "TAYYOR. Holat:"
ufw status 2>/dev/null | head -12 || true
fail2ban-client status sshd 2>/dev/null | grep -E "Currently banned|Total banned" || true
systemctl is-active timprint-crm >/dev/null && echo "timprint-crm: ishlayapti ✓" || echo "timprint-crm: ⚠️ ishlamayapti"
