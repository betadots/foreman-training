# Foreman Training KVM Basis

## Preparation

### Install required software

#### Linux

```command
sudo apt install libvirt-clients libvirt-daemon virt-install virt-viewer virt-manager cloud-utils
```

1. check that kvm driver is loaded `sudo lsmod | grep kvm`.
   either `kvm_intel` or `kvm_amd` must be loaded
1. check that user is member of `kvm` group `grep kvm /etc/group | grep $USER`

#### MacOS

```command
brew install cdrtools qemu libvirt socket_vmnet
wget -O cloud-localds https://github.com/canonical/cloud-utils/raw/main/bin/cloud-localds
sudo sed 's/genisoimage/mkisofs/g' cloud-localds > /usr/local/bin/cloud-localds
sudo chmod 755 /usr/local/bin/cloud-localds
sudo brew services start libvirt
```

### prepare bridges

```command
sudo virsh net-start default
sudo virsh net-autostart default
sudo virsh net-define foreman-lab.xml
sudo virsh net-autostart foreman-lab
sudo virsh net-start foreman-lab
```

### import almalinux image

```command
pushd /var/lib/libvirt/images
sudo curl -LO https://repo.almalinux.org/almalinux/9/cloud/x86_64/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2
popd

sudo qemu-img create -f qcow2 -F qcow2 \
  -b /var/lib/libvirt/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2 \
  /var/lib/libvirt/images/foreman-train.qcow2 80G
```

### create image with cloud-init

```command
pushd kvm/foreman-cloud-init
sudo cloud-localds -N network-config /var/lib/libvirt/images/foreman-seed.iso user-data meta-data
popd
```

## Start Foreman image

```command
sudo virt-install \
  --name foreman-train \
  --memory 16384 \
  --vcpus 4 \
  --os-variant almalinux9 \
  --import \
  --disk path=/var/lib/libvirt/images/foreman-train.qcow2,format=qcow2,bus=virtio \
  --disk path=/var/lib/libvirt/images/foreman-seed.iso,device=cdrom \
  --network network=default,model=virtio \
  --network network=foreman-lab,model=virtio \
  --graphics none \
  --noautoconsole
```

### get Foreman IP Address

```command
sudo virsh domifaddr foreman-train
```

Example output:

```text
 Name       MAC address          Protocol     Address
-------------------------------------------------------------------------------
 vnet2      52:54:00:44:86:22    ipv4         192.168.122.235/24
```

```command
export FOREMAN_IP=$(sudo virsh domifaddr foreman-train | grep ipv4 | awk '{ print $4 }' | cut -d '/' -f1)
```

### Cloud init cleanup

```command
sudo virsh change-media foreman-train sda --eject --config 2>/dev/null || \
sudo virsh detach-disk foreman-train /var/lib/libvirt/images/foreman-seed.iso --config
```

### Prepare Setup

```command
scp kvm/bootstrap_foreman.sh user@$FOREMAN_IP:
scp -r kvm/foreman_config user@$FOREMAN_IP:
```

### Run Setup

```command
ssh user@$FOREMAN_IP
sudo -i
bash /home/user/bootstrap_foreman.sh
```

## Do the training course

Continue with training course

## Second VM

### Alma Linux

```command
sudo virt-install \
  --name foreman-client-alma \
  --memory 2048 \
  --vcpus 2 \
  --os-variant almalinux9 \
  --disk path=/var/lib/libvirt/images/foreman-client-alma.qcow2,size=20,format=qcow2 \
  --network network=foreman-lab,model=virtio,mac=52:54:00:10:00:11 \
  --pxe \
  --boot network,hd \
  --graphics vnc,listen=127.0.0.1 \
  --noautoconsole
```

### Debian

```command
sudo virt-install \
  --name foreman-client-debian \
  --memory 2048 \
  --vcpus 2 \
  --os-variant debian12 \
  --disk path=/var/lib/libvirt/images/foreman-client-debian.qcow2,size=20,format=qcow2 \
  --network network=foreman-lab,model=virtio,mac=52:54:00:10:00:12 \
  --pxe \
  --boot network,hd \
  --graphics vnc,listen=127.0.0.1 \
  --noautoconsole
```

## Cleanup

### Remove VMs

```command
sudo virsh destroy foreman-train
sudo virsh destroy foreman-client-alma
sudo virsh destroy foreman-client-debian
sudo virsh undefine foreman-train
sudo virsh undefine foreman-client-alma
sudo virsh undefine foreman-client-debian
```

### Remove adopted images

```command
sudo virsh vol-list --pool images
```

Beispiel Ausgabe:

```text
$ sudo virsh vol-list --pool images
 Name                                           Path
----------------------------------------------------------------------------------------------------------------------
 AlmaLinux-9-GenericCloud-latest.x86_64.qcow2   /var/lib/libvirt/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2
 foreman-seed.iso                               /var/lib/libvirt/images/foreman-seed.iso
 foreman-train.qcow2                            /var/lib/libvirt/images/foreman-train.qcow2
```

```command
sudo virsh vol-delete --pool images foreman-seed.iso
sudo virsh vol-delete --pool images foreman-train.qcow2
sudo virsh vol-delete --pool images foreman-client-debian.qcow2
sudo virsh vol-delete --pool images foreman-client-alma.qcow2
```
