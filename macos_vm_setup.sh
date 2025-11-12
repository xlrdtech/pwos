#!/bin/bash
# macOS Sequoia VM with GPU Passthrough on Mac Pro 5,1 Arch Linux

# Configuration
VM_NAME="macOS-Sequoia"
MEMORY="16G"
CORES="8"
DISK="/var/lib/libvirt/images/macos-sequoia.qcow2"
OVMF_CODE="/usr/share/OVMF/OVMF_CODE.fd"
OVMF_VARS="/var/lib/libvirt/images/macos-sequoia-vars.fd"
OSK="ourhardworkbythesewordsguardedpleasedontsteal(c)AppleComputerInc"

# GPU Passthrough (adjust PCI IDs for your GPU)
GPU_VIDEO="01:00.0"
GPU_AUDIO="01:00.1"

# Network bridge for Kasm access
BRIDGE="br0"

# Create OVMF vars if not exists
if [ ! -f "$OVMF_VARS" ]; then
    cp /usr/share/OVMF/OVMF_VARS.fd "$OVMF_VARS"
fi

# Unbind GPU from host (if needed)
echo "Unbinding GPU from host..."
echo "$GPU_VIDEO" > /sys/bus/pci/drivers/amdgpu/unbind 2>/dev/null || true
echo "$GPU_AUDIO" > /sys/bus/pci/drivers/snd_hda_intel/unbind 2>/dev/null || true

# Bind to vfio-pci
echo "vfio-pci" > /sys/bus/pci/devices/0000:$GPU_VIDEO/driver_override
echo "vfio-pci" > /sys/bus/pci/devices/0000:$GPU_AUDIO/driver_override
echo "$GPU_VIDEO" > /sys/bus/pci/drivers/vfio-pci/bind
echo "$GPU_AUDIO" > /sys/bus/pci/drivers/vfio-pci/bind

echo "Starting macOS Sequoia VM with passthrough..."

qemu-system-x86_64 \
    -enable-kvm \
    -m "$MEMORY" \
    -cpu Penryn,kvm=on,vendor=GenuineIntel,+invtsc,vmware-cpuid-freq=on,+ssse3,+sse4.2,+popcnt,+avx,+aes,+xsave,+xsaveopt,check \
    -smp cores=$CORES,threads=2,sockets=1 \
    -machine q35,accel=kvm \
    -device isa-applesmc,osk="$OSK" \
    -smbios type=2 \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
    -drive if=pflash,format=raw,file="$OVMF_VARS" \
    -device ich9-intel-hda -device hda-duplex \
    -device ich9-ahci,id=sata \
    -drive id=MacHDD,if=none,format=qcow2,file="$DISK" \
    -device ide-hd,bus=sata.2,drive=MacHDD \
    -netdev bridge,id=net0,br=$BRIDGE \
    -device vmxnet3,netdev=net0,id=net0,mac=52:54:00:c9:18:27 \
    -device vfio-pci,host=$GPU_VIDEO,multifunction=on \
    -device vfio-pci,host=$GPU_AUDIO \
    -device usb-ehci,id=ehci \
    -device usb-kbd,bus=ehci.0 \
    -device usb-tablet,bus=ehci.0 \
    -vnc :0 \
    -monitor stdio

echo "VM stopped. Rebinding GPU to host..."
echo "$GPU_VIDEO" > /sys/bus/pci/drivers/vfio-pci/unbind
echo "$GPU_AUDIO" > /sys/bus/pci/drivers/vfio-pci/unbind
echo "amdgpu" > /sys/bus/pci/devices/0000:$GPU_VIDEO/driver_override
echo "snd_hda_intel" > /sys/bus/pci/devices/0000:$GPU_AUDIO/driver_override
echo "$GPU_VIDEO" > /sys/bus/pci/drivers/amdgpu/bind
echo "$GPU_AUDIO" > /sys/bus/pci/drivers/snd_hda_intel/bind
