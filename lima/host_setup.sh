BRIDGE_NAME="lima-shared"

sudo mkdir -p /etc/qemu
cat <<EOF | sudo tee /etc/qemu/bridge.conf >/dev/null
allow ${BRIDGE_NAME}
EOF

sudo chown root:root /etc/qemu/bridge.conf
sudo chmod 0644 /etc/qemu/bridge.conf

HELPER=$(find /usr/lib /usr/libexec -name qemu-bridge-helper 2>/dev/null | head -n1)
echo "Helper: $HELPER"

sudo chown root:root "$HELPER"
sudo chmod u+s "$HELPER"

