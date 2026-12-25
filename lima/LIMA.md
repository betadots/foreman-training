# LIMA VM based setup

## Prerequisites

1. check that kvm driver is loaded `sudo lsmod | grep kvm`.
   either `kvm_intel` or `kvm_amd` must be loaded
1. check that user is member of `kvm` group `grep kvm /etc/group | grep $USER`

## Installation

```command
sudo apt install qemu-system qemu-system-gui qemu-user

VERSION=$(curl -fsSL https://api.github.com/repos/lima-vm/lima/releases/latest | jq -r .tag_name)
curl -fsSL "https://github.com/lima-vm/lima/releases/download/${VERSION}/lima-${VERSION:1}-$(uname -s)-$(uname -m).tar.gz" | sudo tar Cxzvm /usr/local

curl -fsSL "https://github.com/lima-vm/lima/releases/download/${VERSION}/lima-additional-guestagents-${VERSION:1}-$(uname -s)-$(uname -m).tar.gz" | sudo tar Cxzvm /usr/local

sudo chown -R root:root /usr/local
```

## Configuration

### Sudoers and privileges

```command
limactl sudoers | sudo tee /etc/sudoers.d/lima
sudo chown root:root "$HELPER"
sudo chmod u+s /usr/lib/qemu/qemu-bridge-helper
```

### QEMU Networking

Get the name of the lima bridge: `ip link show type bridge`
Defaults to `lima-shared` on Debian

```comand
sudo mkdir /etc/qemu
cat <<EOF | sudo tee /etc/qemu/bridge.conf >/dev/null
allow lima-shared
EOF
```

## Foreman VM

### Foreman Install prepration

```command
limactl network create foreman --gateway 10.100.10.1
limactl list 
# limactl stop foreman
# limactl delete delete 
limactl validate lima/foreman.yaml 
cat lima/foreman.yaml 
limactl  start --name foreman lima/foreman.yaml 
limactl  shell foreman -- ip -br a
limactl  shell foreman -- curl -I https://heise.de
limactl copy lima/bootstrap_foreman.sh foreman:
limactl shell foreman
sudo bash ./bootstrap_foreman.sh
```

- Set hostname to `foreman.betadots.training`
- Configure host and IP in /etc/hosts

### Puppet Config for Foreman instance

```command
limactl copy lima/foreman_config foreman:
limactl shell foreman
sudo puppet apply foreman_config/foreman_config.pp
```

## Host Netboot VM

```command
qemu-img create -f raw lima/empty-disk.raw 100G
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

```
