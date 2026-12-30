#!/bin/bash
list=$(sudo virsh list | grep running | awk '{ print $2 }')
echo $list
for line in $list; do
  IP=$(sudo virsh domifaddr $line | grep ipv4 | awk '{ print $4 }' | cut -d '/' -f1)
  echo "System: $line -- IP: $IP"
done
