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
curl -fsSL "$BASE/timprint-crm-linux-$ARCH?v=$(date +%s)" -o "$TMP/bin"
curl -fsSL "$BASE/SHA256SUMS?v=$(date +%s)" -o "$TMP/sums"
WANT="$(grep " timprint-crm-linux-$ARCH\$" "$TMP/sums" | awk '{print $1}')"
GOT="$(sha256sum "$TMP/bin" | awk '{print $1}')"
[ -n "$WANT" ] && [ "$WANT" = "$GOT" ] || { echo "Fayl tekshiruvi mos kelmadi (sha256). To'xtatildi."; exit 1; }
chmod 0755 "$TMP/bin"
"$TMP/bin" -version >/dev/null

id timprint >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin timprint
mkdir -p /opt/timprint-crm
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

systemctl daemon-reload
systemctl enable timprint-crm >/dev/null 2>&1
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

for i in $(seq 1 20); do
  if curl -fsS http://127.0.0.1:8080/healthz >/dev/null 2>&1; then break; fi
  sleep 1
done
echo
echo "✅ TAYYOR"
curl -fsS http://127.0.0.1:8080/healthz || { echo "Server javob bermadi: journalctl -u timprint-crm -n 30"; exit 1; }
echo
