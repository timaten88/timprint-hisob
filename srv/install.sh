#!/usr/bin/env bash
# TIMPRINT CRM — o'rnatish / yangilash.
#   curl -fsSL https://timaten88.github.io/timprint-hisob/srv/install.sh | sudo bash
#   curl -fsSL .../install.sh | sudo bash -s -- timprint.uz     (domen bilan: HTTPS yoqiladi)
set -euo pipefail

BASE="${TP_BASE:-https://timaten88.github.io/timprint-hisob/srv}"
DOMAIN="${1:-}"
BIN=/opt/timprint-crm/timprint-crm

[ "$(id -u)" -eq 0 ] || { echo "root bo'lib ishga tushiring (sudo)"; exit 1; }
case "$(uname -m)" in x86_64|amd64) ARCH=amd64;; aarch64|arm64) ARCH=arm64;; *) echo "arxitektura qo'llanmaydi"; exit 1;; esac

echo "→ Yuklanmoqda…"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
# 2.19.2: avval SHA256SUMS, keyin fayl; yuklash davomida yangi versiya chiqsa — qayta tekshiradi;
# github.io sekin yoki xato bersa — raw.githubusercontent.com dan yuklaydi.
ALT="https://raw.githubusercontent.com/timaten88/timprint-hisob/main/srv"
sumof() { { grep " timprint-crm-linux-$ARCH\$" "$1" || true; } | awk '{print $1}'; }
ok=""
for SRC in "$BASE" "$ALT" "$BASE"; do
  curl -fsSL --retry 2 --connect-timeout 20 "$SRC/SHA256SUMS?v=$(date +%s)" -o "$TMP/sums" || continue
  WANT="$(sumof "$TMP/sums")"
  [ -n "$WANT" ] || continue
  echo "  manba: $SRC"
  GOT=""
  # 2.19.5: avval siqilgan (.xz, ~3 marta kichik) fayl; bo'lmasa — oddiy fayl
  if command -v xz >/dev/null 2>&1 && curl -fSL --retry 2 --connect-timeout 20 --max-time 2700 --speed-limit 3000 --speed-time 90 -w '  tezlik: %{speed_download} bayt/s, vaqt: %{time_total} s (siqilgan)\n' "$SRC/timprint-crm-linux-$ARCH.xz?v=$(date +%s)" -o "$TMP/bin.xz" -s && xz -dc "$TMP/bin.xz" > "$TMP/bin" 2>/dev/null; then
    GOT="$(sha256sum "$TMP/bin" | awk '{print $1}')"
  fi
  if [ "$GOT" != "$WANT" ]; then
    curl -fSL --retry 2 --connect-timeout 20 --max-time 2700 --speed-limit 3000 --speed-time 90 -w '  tezlik: %{speed_download} bayt/s, vaqt: %{time_total} s\n' "$SRC/timprint-crm-linux-$ARCH?v=$(date +%s)" -o "$TMP/bin" -s || { echo "  yuklab bo'lmadi, boshqa manba…"; continue; }
    GOT="$(sha256sum "$TMP/bin" | awk '{print $1}')"
  fi
  if [ "$GOT" = "$WANT" ]; then ok=1; break; fi
  # yuklash davomida yangi versiya chiqqan bo'lishi mumkin — SHA256SUMS ni qayta olamiz
  curl -fsSL --retry 2 "$SRC/SHA256SUMS?v=$(date +%s)" -o "$TMP/sums2" && [ "$GOT" = "$(sumof "$TMP/sums2")" ] && { ok=1; break; }
  echo "  sha256 mos kelmadi, qayta urinilmoqda…"
done
[ -n "$ok" ] || { echo "Fayl tekshiruvi mos kelmadi (sha256). To'xtatildi."; exit 1; }
chmod 0755 "$TMP/bin"
"$TMP/bin" -version >/dev/null

id timprint >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin timprint
mkdir -p /opt/timprint-crm
# 2.36.0: eski versiya saqlanadi — yangisi ishga tushmasa, o'zi orqaga qaytadi
[ -f "$BIN" ] && cp -pf "$BIN" "$BIN.prev" || true
install -m 0755 "$TMP/bin" "$BIN.new"
mv -f "$BIN.new" "$BIN"

cat > /etc/systemd/system/timprint-crm.service <<'UNIT'
[Unit]
Description=TIMPRINT CRM (veb server)
After=network-online.target
Wants=network-online.target

[Service]
User=timprint
Group=timprint
ExecStart=/opt/timprint-crm/timprint-crm -listen 127.0.0.1:8080 -data /var/lib/timprint-crm
Restart=always
RestartSec=3
StateDirectory=timprint-crm
StateDirectoryMode=0700
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
PrivateDevices=true
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectControlGroups=true
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
RestrictNamespaces=true
LockPersonality=true
MemoryMax=500M
LimitNOFILE=8192

[Install]
WantedBy=multi-user.target
UNIT

# Bir bosishda yangilash (CRM ichidagi «🔄 Yangilash» tugmasi, 16.12.2026):
# CRM faqat /var/lib/timprint-crm/upd.req faylini yozadi → systemd shu skriptni root sifatida
# ishga tushiradi (terminaldagi buyruq bilan aynan bir xil). Natija: /var/lib/timprint-crm/upd.log
cat > /opt/timprint-crm/upd.sh.new <<'UPD'
#!/usr/bin/env bash
set -o pipefail
D=/var/lib/timprint-crm
rm -f "$D/upd.req"
L="$D/upd.log"
{
  echo "BOSHLANDI $(date '+%F %T')"
  curl -fsSL "https://timaten88.github.io/timprint-hisob/srv/install.sh?v=$(date +%s)" | bash
  echo "NATIJA=$?"
  echo "TUGADI $(date '+%F %T')"
} > "$L.tmp" 2>&1
mv -f "$L.tmp" "$L"
chown timprint:timprint "$L" 2>/dev/null || true
chmod 0640 "$L"
UPD
chmod 0755 /opt/timprint-crm/upd.sh.new
mv -f /opt/timprint-crm/upd.sh.new /opt/timprint-crm/upd.sh  # ishlayotgan nusxaga tegmaydi (yangi fayl)

cat > /etc/systemd/system/timprint-upd.service <<'UNIT'
[Unit]
Description=TIMPRINT CRM - bir bosishda yangilash

[Service]
Type=oneshot
ExecStart=/bin/bash /opt/timprint-crm/upd.sh
UNIT

cat > /etc/systemd/system/timprint-upd.path <<'UNIT'
[Unit]
Description=TIMPRINT CRM - yangilash so'rovini kutish

[Path]
PathExists=/var/lib/timprint-crm/upd.req
Unit=timprint-upd.service

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable timprint-crm >/dev/null 2>&1
systemctl enable timprint-upd.path >/dev/null 2>&1
systemctl start timprint-upd.path >/dev/null 2>&1 || true
systemctl restart timprint-crm

if [ -n "$DOMAIN" ]; then
  echo "→ Caddy (HTTPS) sozlanmoqda: $DOMAIN"
  cat > /etc/caddy/Caddyfile <<CADDY
$DOMAIN {
	encode zstd gzip
	header {
		Strict-Transport-Security "max-age=31536000"
		-Server
	}
	reverse_proxy 127.0.0.1:8080
}
CADDY
  caddy validate --config /etc/caddy/Caddyfile >/dev/null
  systemctl reload caddy
fi

tirikmi() { for i in $(seq 1 40); do curl -fsS -m 5 http://127.0.0.1:8080/healthz >/dev/null 2>&1 && { sleep 3; curl -fsS -m 5 http://127.0.0.1:8080/healthz >/dev/null 2>&1 && return 0; }; sleep 1; done; return 1; }
if ! tirikmi && [ -f "$BIN.prev" ]; then
  echo "⚠️ Yangi versiya ishga tushmadi — eski versiya qaytarilmoqda"
  journalctl -u timprint-crm -n 15 --no-pager 2>/dev/null || true
  cp -pf "$BIN.prev" "$BIN.new" && mv -f "$BIN.new" "$BIN"
  systemctl restart timprint-crm
  tirikmi && echo "Eski versiya ishlayapti. Hech narsa yo'qolmadi." || echo "Server javob bermadi: journalctl -u timprint-crm -n 30"
  exit 1
fi
echo
echo "✅ TAYYOR"
curl -fsS http://127.0.0.1:8080/healthz || { echo "Server javob bermadi: journalctl -u timprint-crm -n 30"; exit 1; }
echo
