BR_IF="lima-shared" # ggf. mit `ip link show type bridge` prüfen
MAC2="52:54:00:12:34:56"

sudo qemu-system-x86_64 \
  -enable-kvm \
  -m 2048 \
  -smp 2 \
  -drive file="lima/empty-disk.raw",format=raw,if=virtio \
  -netdev bridge,id=net0,br="$BR_IF" \
  -device virtio-net-pci,netdev=net0,mac="$MAC2",bootindex=1 \
  -boot order=n,menu=on # \
  # -nographic
