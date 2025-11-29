#!/bin/bash
# Automatische Samba-Konfiguration für Paperless-NGX
# Freigabe: kompletter Ordner /opt/paperless_data
# Erstellt von ChatGPT

DATA_PATH="/opt/paperless_data"
SAMBA_CONF="/etc/samba/smb.conf"
BACKUP="/etc/samba/smb.conf.backup.paperless"

echo "=== Paperless-NGX Samba Auto-Konfiguration ==="

# Prüfen ob root
if [[ $EUID -ne 0 ]]; then
    echo "Bitte als root ausführen!"
    exit 1
fi

# Samba installieren falls nicht vorhanden
echo "==> Prüfe Samba Installation..."
if ! command -v smbd &> /dev/null; then
    echo "==> Samba wird installiert..."
    apt update && apt install -y samba
else
    echo "==> Samba ist bereits installiert."
fi

# Ordner prüfen
if [ ! -d "$DATA_PATH" ]; then
    echo "!! Fehler: $DATA_PATH existiert nicht!"
    exit 1
fi

# Backup anlegen
echo "==> Backup der smb.conf wird erstellt: $BACKUP"
cp "$SAMBA_CONF" "$BACKUP"

echo "==> Entferne alte Paperless-Freigaben..."
sed -i '/\[paperless-consume\]/,/^\s*$/d' $SAMBA_CONF
sed -i '/\[paperless-data\]/,/^\s*$/d' $SAMBA_CONF

echo "==> Ergänze Gast-Einstellungen in [global] falls notwendig..."

if ! grep -q "map to guest" $SAMBA_CONF; then
    sed -i '/\[global\]/a \   map to guest = Bad User' $SAMBA_CONF
fi

if ! grep -q "guest account" $SAMBA_CONF; then
    sed -i '/map to guest/a \   guest account = nobody' $SAMBA_CONF
fi

echo "==> Erstelle neue Freigabe: [paperless-data]"

cat <<EOF >> $SAMBA_CONF

[paperless-data]
   path = $DATA_PATH
   browseable = yes
   writable = yes
   guest ok = yes
   force user = root
   force group = root
   create mask = 0777
   directory mask = 0777

EOF

echo "==> Setze Berechtigungen auf dem Ordner..."
chown -R root:root "$DATA_PATH"
chmod -R 777 "$DATA_PATH"

echo "==> Starte Samba neu..."
systemctl restart smbd

IP=$(hostname -I | awk '{print $1}')

echo ""
echo "=============================================="
echo "Samba-Konfiguration abgeschlossen!"
echo ""
echo "Share ist verfügbar unter:"
echo "   \\\\$IP\\paperless-data"
echo ""
echo "Windows-Hinweis (optional): Gastzugriff aktivieren:"
echo "PowerShell als Admin:"
echo "  Set-ItemProperty -Path \"HKLM:\\SYSTEM\\CurrentControlSet\\Services\\LanmanWorkstation\\Parameters\" -Name AllowInsecureGuestAuth -Value 1 -Type DWord"
echo "=============================================="
