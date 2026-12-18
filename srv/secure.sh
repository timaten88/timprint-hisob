#!/usr/bin/env bash
# TIMPRINT server — xavfsizlikni tekshirish va mustahkamlash (Ubuntu 22.04 / 24.04).
#
#   curl -fsSL https://timaten88.github.io/timprint-hisob/srv/secure.sh | bash
#
# Nima QILMAYDI (xavfsiz): SSH portini o'zgartirmaydi, parol bilan kirishni o'chirmaydi,
# saytni to'xtatmaydi, ma'lumotlarga tegmaydi, parol yoki kalitlarni ekranga chiqarmaydi.
#
# Qo'shimcha rejimlar (faqat keyin, alohida):
#   ... | bash -s -- keyonly   — faqat kalit bilan kirish (parol bilan kirish o'chadi)
#   ... | bash -s -- parol     — parol bilan kirishni qaytarish
set -uo pipefail
main() {
MODE="${1:-}"
[ "$(id -u)" -eq 0 ] || { echo "root bo'lib ishga tushiring"; exit 1; }
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
W=0
ok()   { printf '  ✅ %s\n' "$*"; }
warn() { printf '  ⚠️  %s\n' "$*"; W=$((W+1)); }
info() { printf '     %s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
has()  { command -v "$1" >/dev/null 2>&1; }
sshd_reload() { systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || systemctl restart ssh 2>/dev/null || true; }
sshv() { sshd -T 2>/dev/null | awk -v k="$1" '$1==k{print $2; exit}'; }
KEYS=0
for f in /root/.ssh/authorized_keys /root/.ssh/authorized_keys2; do
  if [ -s "$f" ]; then n="$(grep -cE '^(ssh-|ecdsa-|sk-)' "$f" 2>/dev/null)"; KEYS=$((KEYS + ${n:-0})); fi
done
KO=/etc/ssh/sshd_config.d/05-timprint-keyonly.conf

# ---------- qo'shimcha rejimlar ----------
if [ "$MODE" = "keyonly" ]; then
  step "Faqat kalit bilan kirish"
  if [ "$KEYS" -lt 1 ]; then
    echo "  ❌ root uchun SSH kalit o'rnatilmagan. Avval kalitni qo'shing — aks holda serverga kira olmay qolasiz. Hech narsa o'zgartirilmadi."
    exit 1
  fi
  printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin prohibit-password\nPubkeyAuthentication yes\n' > "$KO"
  if sshd -t 2>/dev/null && [ "$(sshv passwordauthentication)" = "no" ]; then
    sshd_reload
    ok "Parol bilan kirish o'chirildi (kalitlar soni: $KEYS)"
    echo
    echo "  ❗ BU OYNANI YOPMANG. Yangi Terminal oynasida kirib ko'ring:  ssh root@SERVER"
    echo "     Kira olsangiz — tayyor. Kira olmasangiz, SHU oynada qaytaring:"
    echo "     curl -fsSL https://timaten88.github.io/timprint-hisob/srv/secure.sh | bash -s -- parol"
  else
    rm -f "$KO"; echo "  ❌ SSH sozlamasi kuchga kirmadi yoki tekshiruvdan o'tmadi — o'zgarish bekor qilindi, parol bilan kirish avvalgidek."; exit 1
  fi
  exit 0
fi
if [ "$MODE" = "parol" ]; then
  step "Parol bilan kirishni qaytarish"
  rm -f "$KO"
  if sshd -t 2>/dev/null; then sshd_reload; ok "Parol bilan kirish qaytarildi"; else echo "  ❌ SSH sozlamasida xato bor: sshd -t"; exit 1; fi
  exit 0
fi

echo "TIMPRINT server — xavfsizlik tekshiruvi  ($(date '+%F %T'))"

# ---------- 1. tizim ----------
step "1. Tizim"
. /etc/os-release 2>/dev/null || true
info "${PRETTY_NAME:-noma‘lum} · yadro $(uname -r) · ishlayapti: $(uptime -p 2>/dev/null | sed 's/^up //')"
info "Disk: $(df -h / 2>/dev/null | awk 'NR==2{print $3" band / "$2" ("$5")"}') · Xotira: $(free -m 2>/dev/null | awk '/^Mem:/{print $3" / "$2" MB"}')"
DU=$(df / 2>/dev/null | awk 'NR==2{gsub("%","",$5); print $5}')
[ "${DU:-0}" -ge 85 ] && warn "Disk ${DU}% to'lgan — joy kam qolmoqda"

# ---------- 2. dasturlar va avtomatik yangilanish ----------
step "2. Xavfsizlik yangilanishlari"
apt-get update -qq >/dev/null 2>&1 || warn "apt-get update ishlamadi (keyinroq qayta urinib ko'ring)"
NEED=""
for p in unattended-upgrades fail2ban ufw; do dpkg -s "$p" >/dev/null 2>&1 || NEED="$NEED $p"; done
if [ -n "$NEED" ]; then
  apt-get install -y -qq $NEED >/dev/null 2>&1 && ok "O'rnatildi:$NEED" || warn "O'rnatib bo'lmadi:$NEED"
fi
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
cat > /etc/apt/apt.conf.d/52timprint-unattended <<'EOF'
// TIMPRINT: xavfsizlik yangilanishlari o'zi o'rnatiladi; qayta yuklash kerak bo'lsa — tunda, hech kim ishlamayotganda.
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:30";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
EOF
systemctl enable --now unattended-upgrades >/dev/null 2>&1 || true
ok "Avtomatik xavfsizlik yangilanishi yoqilgan (qayta yuklash kerak bo'lsa — tungi 04:30 da)"
SEC=$(apt-get -s upgrade 2>/dev/null | grep -ci '^Inst .*security' || true)
ALL=$(apt-get -s upgrade 2>/dev/null | grep -c '^Inst ' || true)
info "Kutayotgan yangilanishlar: jami ${ALL:-0}, shundan xavfsizlik ${SEC:-0}"
if [ "${SEC:-0}" -gt 0 ] && has unattended-upgrade; then
  info "Xavfsizlik yangilanishlari o'rnatilmoqda (bir necha daqiqa)…"
  if timeout 900 unattended-upgrade >/dev/null 2>&1; then ok "Xavfsizlik yangilanishlari o'rnatildi"; else warn "Yangilanishlar to'liq o'rnatilmadi — tunda o'zi qayta urinadi"; fi
fi
[ -f /var/run/reboot-required ] && warn "Yangilanish serverni qayta yuklashni talab qiladi — tungi 04:30 da o'zi qayta yuklanadi (sayt ~1 daqiqa to'xtaydi)"

# ---------- 3. tarmoq devori ----------
step "3. Tarmoq devori (ufw)"
SSHP="$(sshv port)"; SSHP="${SSHP:-22}"
if has ufw; then
  ufw allow "${SSHP}/tcp" >/dev/null 2>&1
  ufw allow 80/tcp >/dev/null 2>&1
  ufw allow 443/tcp >/dev/null 2>&1
  ufw default deny incoming >/dev/null 2>&1
  ufw default allow outgoing >/dev/null 2>&1
  ufw --force enable >/dev/null 2>&1
  if ufw status 2>/dev/null | grep -q '^Status: active'; then ok "Yoqilgan: faqat SSH (${SSHP}), 80 va 443 ochiq"; else warn "ufw yoqilmadi"; fi
  EXTRA=$(ufw status 2>/dev/null | awk 'NR>4 && $2=="ALLOW"{print $1}' | grep -vE "^(${SSHP}(/tcp)?|80(/tcp)?|443(/tcp|/udp)?|OpenSSH)$" | sort -u | tr '\n' ' ')
  [ -n "$EXTRA" ] && warn "Qo'shimcha ochiq portlar bor: $EXTRA (kerak bo'lmasa yopish kerak)"
else
  warn "ufw topilmadi"
fi
OPEN=$(ss -tlnH 2>/dev/null | awk '{print $4}' | grep -vE '^(127\.|\[::1\]|localhost)' | sed -E 's/.*:([0-9]+)$/\1/' | sort -un | tr '\n' ' ')
info "Tashqariga quloq solayotgan portlar: ${OPEN:-yo‘q}"
for p in $OPEN; do
  case "$p" in "$SSHP"|80|443) ;; *) warn "Port $p tashqariga ochiq tinglayapti (devor uni to'sadi, lekin dasturni tekshirish kerak)";; esac
done

# ---------- 4. SSH ----------
step "4. SSH (serverga kirish)"
mkdir -p /etc/ssh/sshd_config.d
HF=/etc/ssh/sshd_config.d/10-timprint-hardening.conf
cat > "$HF" <<'EOF'
# TIMPRINT: xavfsiz sozlamalar (kirish usulini o'zgartirmaydi)
LoginGraceTime 60
PermitEmptyPasswords no
X11Forwarding no
AllowAgentForwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
MaxSessions 6
EOF
if sshd -t 2>/dev/null; then sshd_reload; ok "SSH mustahkamlandi (bo'sh parol taqiqlangan, osilib qolgan ulanishlar uziladi)"; else rm -f "$HF"; warn "SSH sozlamasi tekshiruvdan o'tmadi — o'zgarish bekor qilindi"; fi
PA="$(sshv passwordauthentication)"; PR="$(sshv permitrootlogin)"
info "Port: ${SSHP} · parol bilan kirish: ${PA:-?} · root kirishi: ${PR:-?} · root kalitlari: ${KEYS} ta"
if [ "${PA:-yes}" = "yes" ]; then
  warn "Parol bilan kirish YOQIQ — eng zaif joy shu. Tavsiya: kalit bilan kirishga o'tish (Claude bilan birga, alohida qadam)"
else
  ok "Parol bilan kirish o'chirilgan — faqat kalit"
fi
USERS=$(awk -F: '($3==0 || $3>=1000) && $7 !~ /(nologin|false)$/ {print $1}' /etc/passwd | tr '\n' ' ')
info "Kirishi mumkin bo'lgan foydalanuvchilar: ${USERS}"
PWU=""
for u in $USERS; do [ "$(passwd -S "$u" 2>/dev/null | awk '{print $2}')" = "P" ] && PWU="$PWU $u"; done
info "Paroli bor foydalanuvchilar:${PWU:- yo‘q}"
EMPTY=$(awk -F: '($2=="") {print $1}' /etc/shadow 2>/dev/null | tr '\n' ' ')
[ -n "$EMPTY" ] && warn "Parolsiz foydalanuvchi bor: $EMPTY"

# ---------- 5. fail2ban ----------
step "5. Parol taxmin qiluvchilardan himoya (fail2ban)"
if has fail2ban-client; then
  JF=/etc/fail2ban/jail.d/timprint.local
  cat > "$JF" <<EOF
[DEFAULT]
bantime = 1h
findtime = 10m
maxretry = 5
bantime.increment = true
bantime.maxtime = 1d

[sshd]
enabled = true
port = ${SSHP}
EOF
  if fail2ban-client -t >/dev/null 2>&1; then
    systemctl enable fail2ban >/dev/null 2>&1; systemctl restart fail2ban >/dev/null 2>&1; sleep 2
    if systemctl is-active --quiet fail2ban; then
      ok "Ishlayapti: 10 daqiqada 5 marta xato parol — 1 soatga blok (takrorlansa uzayadi)"
      ST="$(fail2ban-client status sshd 2>/dev/null)"
      info "Hozir bloklangan: $(printf '%s' "$ST" | awk -F: '/Currently banned/{gsub(/[ \t]/,"",$2);print $2}') · jami xato urinishlar: $(printf '%s' "$ST" | awk -F: '/Total failed/{gsub(/[ \t]/,"",$2);print $2}')"
    else warn "fail2ban ishga tushmadi: journalctl -u fail2ban -n 20"; fi
  else
    rm -f "$JF"; systemctl restart fail2ban >/dev/null 2>&1; warn "fail2ban sozlamasi o'tmadi — eski holatda qoldirildi"
  fi
else
  warn "fail2ban topilmadi"
fi
BAD=$(journalctl -u ssh -u sshd --since "24 hours ago" 2>/dev/null | grep -ciE 'Failed password|Invalid user' || true)
info "Oxirgi 24 soatda begona kirish urinishlari: ${BAD:-0} ta"

# ---------- 6. yadro tarmoq sozlamalari ----------
step "6. Tarmoq himoyasi (sysctl)"
cat > /etc/sysctl.d/60-timprint.conf <<'EOF'
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv4.icmp_echo_ignore_broadcasts = 1
kernel.dmesg_restrict = 1
kernel.kptr_restrict = 2
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
EOF
sysctl --system >/dev/null 2>&1 && ok "Qo'llandi" || warn "sysctl qo'llanmadi"

# ---------- 7. CRM fayllari ----------
step "7. CRM fayllari va ruxsatlar"
D=/var/lib/timprint-crm
if [ -d "$D" ]; then
  chmod o-rwx "$D" 2>/dev/null
  DO="$(stat -c '%U' "$D" 2>/dev/null)"
  if [ "$DO" = "timprint" ]; then ok "Ma'lumotlar papkasi begonalarga yopiq (egasi: timprint, ruxsat: $(stat -c '%a' "$D" 2>/dev/null)) · hajmi $(du -sh "$D" 2>/dev/null | awk '{print $1}')"; else warn "Ma'lumotlar papkasi egasi «${DO:-?}» — «timprint» bo'lishi kerak"; fi
else
  warn "$D topilmadi"
fi
if [ -d /opt/timprint-crm ]; then
  chown root:root /opt/timprint-crm /opt/timprint-crm/timprint-crm 2>/dev/null; chmod 755 /opt/timprint-crm /opt/timprint-crm/timprint-crm 2>/dev/null
  [ -f /opt/timprint-crm/upd.sh ] && { chown root:root /opt/timprint-crm/upd.sh; chmod 755 /opt/timprint-crm/upd.sh; }
  ok "Dastur fayllari root egaligida (CRM o'zini o'zgartira olmaydi)"
fi
RU="$(systemctl show timprint-crm -p User --value 2>/dev/null)"
[ "$RU" = "timprint" ] && ok "CRM root emas, alohida «timprint» foydalanuvchisi ostida ishlaydi" || warn "CRM «${RU:-root}» ostida ishlayapti — «timprint» bo'lishi kerak"
COPIES=$(find /root /home /tmp /srv -maxdepth 3 \( -iname '*timprint-crm*' -o -iname 'phjournal*' \) -not -path '/root/.cache/*' -not -path '/tmp/systemd-private-*' 2>/dev/null | head -8 | tr '\n' ' ')
[ -n "$COPIES" ] && warn "Ma'lumot nusxalari boshqa joyda ham bor: $COPIES (kerak bo'lmasa o'chirish kerak)"
find /root -maxdepth 1 -type f \( -name '*.pem' -o -name '*.key' -o -name 'id_*' \) 2>/dev/null | grep -q . && warn "/root ichida kalit fayllar bor — keraksizlarini o'chiring"
chmod 700 /root 2>/dev/null; [ -d /root/.ssh ] && chmod 700 /root/.ssh && chmod 600 /root/.ssh/authorized_keys 2>/dev/null

# ---------- 8. xizmatlar ----------
step "8. Xizmatlar"
for s in timprint-crm caddy fail2ban timprint-upd.path; do
  if systemctl is-active --quiet "$s"; then ok "$s — ishlayapti"; else warn "$s — ISHLAMAYAPTI"; fi
done
systemctl is-enabled --quiet timprint-crm 2>/dev/null || warn "timprint-crm avtomatik ishga tushishga qo'yilmagan (server qayta yuklansa turmaydi)"
systemctl is-enabled --quiet caddy 2>/dev/null || warn "caddy avtomatik ishga tushishga qo'yilmagan"
if [ -f /etc/caddy/Caddyfile ]; then
  info "Caddy saytlari: $(grep -E '^[^[:space:]#}][^{]*\{' /etc/caddy/Caddyfile | sed 's/ *{.*//' | tr '\n' ' ')"
fi
H="$(curl -fsS -m 5 http://127.0.0.1:8080/healthz 2>/dev/null)"
HV="$(printf '%s' "$H" | sed -n 's/.*"version":"\([^"]*\)".*/\1/p')"
[ -n "$H" ] && ok "CRM javob beryapti (versiya ${HV:-?})" || warn "CRM 127.0.0.1:8080 da javob bermadi"
timedatectl show -p NTPSynchronized --value 2>/dev/null | grep -q yes && ok "Soat sinxron ($(timedatectl show -p Timezone --value 2>/dev/null))" || warn "Soat sinxronlanmagan"

# ---------- yakun ----------
echo
echo "=================================================="
if [ "$W" -eq 0 ]; then echo "✅ TAYYOR — ogohlantirish yo'q"; else echo "TAYYOR — ⚠️  ogohlantirishlar: $W ta (yuqorida)"; fi
echo "Shu yozuvlarning hammasini nusxalab Claude'ga yuboring."
echo "=================================================="
}
main "$@" </dev/null
