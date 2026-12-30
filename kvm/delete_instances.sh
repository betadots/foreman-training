#!/bin/bash
# check for argument
if [ -z "$1" ]; then
  echo 'Usage: create_instance.sh [all, foreman, debian, alma]'
  exit 1
fi

# check for argument value
target=$1
allowed_list=('all' 'foreman' 'debian' 'alma')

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
  "all")
    target_list=('foreman' 'debian' 'alma')
    ;;
  *)
    target_list=("$target")
    ;;
esac

# check for script start locatoin
if [ $(dirname $0) != '.' ]; then
  echo "You MUST run the script from the kvm folder directly"
  exit
fi

for line in ${target_list[@]}; do
  echo "Deleting $line"
  sudo virsh destroy $line
  sudo virsh undefine $line
  sudo virsh vol-delete --pool images $line.qcow2
  sudo virsh vol-delete --pool images $line-seed.iso
  sudo rm -fr /var/lib/libvirt/iames/$line.qcow2
  sudo rm -fr /var/lib/libvirt/iames/$line-seed.iso
done
# sudo virsh vol-delete --pool images AlmaLinux-9-GenericCloud-latest.x86_64.qcow2

if [ $target == 'all' ]; then
   sudo virsh net-destroy foreman-lab
   sudo virsh net-destroy default
   sudo virsh net-undefine foreman-lab
   sudo virsh net-undefine default
fi
