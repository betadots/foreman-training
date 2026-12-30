#!/bin/bash
# check runnning as root
if [ "$EUID" -ne 0 ]
  then echo "Please run as root"
  exit
fi

# sanity check
which virt-install || { echo 'No virt-install'; exit 1; }
which virsh || { echo 'No virsh'; exit 1; }
which qemu-img || { echo 'No qemu-img'; exit 1; }
which cloud-localds || { echo 'No cloud-localds'; exit 1; }

# check for argument
if [ -z "$1" ]; then
  echo 'Usage: create_instance.sh [foreman, debian, alma]'
  exit 1
fi

# check for networks
for name in 'default' 'foreman-lab'; do
  echo "Managing $name network"
  result=$(sudo virsh net-list --all |grep $name)
  if [ $(echo -n $result | wc -l) -gt 0 ]; then
    echo " - Network $name already present"
  else
    case $name in
      'foreman-lab')
        sudo virsh net-define $name.xml
        ;;
      'default')
        sudo virsh net-define /usr/share/libvirt/networks/default.xml
        ;;
    esac
    sudo virsh net-start $name
    sudo virsh net-autostart $name
  fi
done

# check for argument value
target=$1
allowed_list=('foreman' 'alma' 'debian')

found=false
for item in "${allowed_list[@]}"; do
    if [[ "$item" == "$target" ]]; then
        found=true
        break
    fi
done

if [[ "$found" == true ]]; then
    echo "Match found: $target"
else
    echo "Not in list"
fi

case "$target" in
  *)
    target_list=("$target")
    ;;
esac

# check for script start locatoin
if [ $(dirname $0) != '.' ]; then
  echo "You MUST run the script from the kvm folder directly"
  exit
fi

echo 'check and download alma genric image'
if [ ! -f /var/lib/libvirt/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2 ]; then
  pushd /var/lib/libvirt/images
  curl -LO https://repo.almalinux.org/almalinux/9/cloud/x86_64/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2
  popd
else
  echo 'Generic alma image:'
  echo '  - /var/lib/libvirt/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2 already exists.'
  echo '  - To remove and re-download run: sudo virsh vol-delete --pool images AlmaLinux-9-GenericCloud-latest.x86_64.qcow2'
fi

for line in "${target_list[@]}"; do
  echo "Creating $line"

  case $line in
    'foreman')
      echo "$line: create node specific base - one time only"
      if [ ! -f /var/lib/libvirt/images/$line.qcow2 ]; then
        qemu-img create -f qcow2 -F qcow2 \
          -b /var/lib/libvirt/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2 \
          /var/lib/libvirt/images/$line.qcow2 80G
        virsh pool-refresh images
      else
        echo "$line: base image:"
        echo "  - /var/lib/libvirt/images/$line.qcow2 already exists."
        echo "  - To remove and re-download run: sudo virsh vol-delete --pool images $line.qcow2"
      fi
      echo "$line: generate node specific cloud-init disk - one time only"
      if [ ! -f /var/lib/libvirt/images/$line-seed.iso ]; then
        pushd $line-cloud-init
        cloud-localds -N network-config /var/lib/libvirt/images/$line-seed.iso user-data meta-data
        virsh pool-refresh images
        popd
      else
        echo "$line: cloud-init image"
        echo "  - /var/lib/libvirt/images/$line-seed.qcow2 already exists."
        echo "  - To remove and re-download run: sudo virsh vol-delete --pool images $line-seed.qcow2"
      fi
      echo "$line: start vm"
      virt-install \
        --name $line \
        --memory 16384 \
        --vcpus 4 \
        --os-variant almalinux9 \
        --import \
        --disk path=/var/lib/libvirt/images/$line.qcow2,format=qcow2,bus=virtio \
        --disk path=/var/lib/libvirt/images/$line-seed.iso,device=cdrom \
        --network network=default,model=virtio \
        --network network=foreman-lab,model=virtio \
        --graphics none \
        --noautoconsole
      echo 'Waiting for VM to complete boot'
      IP='unknown'
      while true; do
        if [[ $IP != 'unknown' ]]; then
          break
        fi
        sleep 1
        while read result; do
          if [[ $result ]]; then
            IP=$result
            break
          fi
        done < <(sudo virsh domifaddr $line | grep ipv4 | awk '{ print $4 }' | cut -d '/' -f1)
      done
      echo "System $line is up with IP: $IP"
      ;;
    'alma')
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
      ;;
    'debian')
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
      ;;
  esac
done
