#!/bin/bash
# After a macOS update wipes CoreTypes.bundle/Contents/Library/PhxGPU: restore it, re-enable WindowServer on the GPU. Run as root, then reboot.
set -e; L=/System/Library/CoreServices/CoreTypes.bundle/Contents/Library
[ -e $L/PhxGPU/NVMTLDriver.bundle ] && echo "PhxGPU present" || { tar -C $L -xzf /Users/Shared/gpu/backup/PhxGPU.tgz; echo "PhxGPU restored"; }
touch /Users/Shared/gpu/phxboot-m2; rm -f /Users/Shared/gpu/phxboot-off
nvram phxfb-boot=1; nvram IONVRAM-FORCESYNCNOW-PROPERTY=phxfb; echo "M2 re-armed; reboot now"
