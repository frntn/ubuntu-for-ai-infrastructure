#!/bin/bash

# ISO Validation Script for AI Server Ubuntu ISO
# Validates the custom ISO and provides testing recommendations

set -e

ISO_FILE="ubuntu-24.04.2-server-ai-amd64.iso"
MOUNT_POINT="/tmp/iso-validation"

echo "🔍 Validating AI Server Custom Ubuntu ISO"
echo "========================================"

# Check if ISO exists
check_iso_exists() {
    if [ ! -f "$ISO_FILE" ]; then
        echo "❌ ISO file not found: $ISO_FILE"
        echo "Please run build-ai-iso.sh first to create the ISO"
        exit 1
    fi
    echo "✅ ISO file found: $ISO_FILE"
}

# Validate ISO integrity
validate_iso_integrity() {
    echo "🔍 Checking ISO integrity..."
    
    # Check if it's a valid ISO
    if file "$ISO_FILE" | grep -q "ISO 9660"; then
        echo "✅ Valid ISO 9660 format"
    else
        echo "❌ Invalid ISO format"
        return 1
    fi
    
    # Get ISO size
    local size=$(du -h "$ISO_FILE" | cut -f1)
    echo "📏 ISO size: $size"
    
    # Check if ISO is bootable
    if xorriso -indev "$ISO_FILE" -report_el_torito as_mkisofs 2>/dev/null | grep -q "El Torito"; then
        echo "✅ ISO is bootable (El Torito)"
    else
        echo "⚠️  Could not verify El Torito boot capability"
    fi
}

# Mount and inspect ISO contents
inspect_iso_contents() {
    echo "📦 Inspecting ISO contents..."
    
    # Create mount point
    sudo mkdir -p "$MOUNT_POINT"
    
    # Mount ISO
    sudo mount -o loop "$ISO_FILE" "$MOUNT_POINT"
    
    # Check for our custom files
    echo "🔍 Checking for custom components..."
    
    if [ -f "$MOUNT_POINT/preseed/preseed.cfg" ]; then
        echo "✅ Preseed configuration found"
    else
        echo "❌ Preseed configuration missing"
    fi
    
    if [ -d "$MOUNT_POINT/ai-setup" ]; then
        echo "✅ AI setup directory found"
        echo "   Contents:"
        ls -la "$MOUNT_POINT/ai-setup/" | head -10
    else
        echo "❌ AI setup directory missing"
    fi
    
    # Check for custom boot menu
    if grep -q "AI Server - Automated Install" "$MOUNT_POINT/boot/grub/grub.cfg" 2>/dev/null || \
       grep -q "AI Server - Automated Install" "$MOUNT_POINT/isolinux/txt.cfg" 2>/dev/null; then
        echo "✅ Custom boot menu entry found"
    else
        echo "⚠️  Custom boot menu entry not found"
    fi
    
    # Check AI configuration files
    local ai_files=(
        "ai-setup/docker-compose.yml"
        "ai-setup/setup.sh"
        "ai-setup/manage.sh"
        "ai-setup/install-models.sh"
        "ai-setup/README.md"
    )
    
    echo "🤖 Checking AI configuration files..."
    for file in "${ai_files[@]}"; do
        if [ -f "$MOUNT_POINT/$file" ]; then
            echo "✅ $file"
        else
            echo "❌ $file missing"
        fi
    done
    
    # Unmount ISO
    sudo umount "$MOUNT_POINT"
    sudo rmdir "$MOUNT_POINT"
}

# Test recommendations
provide_test_recommendations() {
    echo ""
    echo "🧪 Testing Recommendations"
    echo "========================="
    echo ""
    echo "1. **Virtual Machine Testing**:"
    echo "   - Create a VM with 16GB+ RAM and 100GB+ disk"
    echo "   - Enable VT-x/AMD-V for nested virtualization"
    echo "   - Test both automated and manual installation"
    echo ""
    echo "2. **Physical Hardware Testing**:"
    echo "   - Test on target hardware (Ryzen 9 + RTX 3090)"
    echo "   - Verify GPU detection and driver installation"
    echo "   - Test all AI services startup"
    echo ""
    echo "3. **Network Testing**:"
    echo "   - Verify internet connectivity during installation"
    echo "   - Test package downloads and Docker image pulls"
    echo "   - Validate firewall rules"
    echo ""
    echo "4. **Service Validation**:"
    echo "   - Run ./test-system.sh after installation"
    echo "   - Verify all Docker containers start correctly"
    echo "   - Test AI model loading and inference"
    echo ""
    echo "5. **Security Testing**:"
    echo "   - Change default passwords immediately"
    echo "   - Verify firewall configuration"
    echo "   - Test SSH key-based authentication"
}

# Create VM configuration template
create_vm_config() {
    cat > "VM-Test-Config.md" << 'EOF'
# Virtual Machine Testing Configuration

## Recommended VM Settings for Testing

### VMware/VirtualBox Configuration
- **Memory**: 16GB minimum (32GB recommended)
- **CPU**: 8+ cores with VT-x/AMD-V enabled
- **Disk**: 100GB+ (thin provisioned acceptable for testing)
- **Network**: Bridged or NAT with internet access
- **Boot**: CD/DVD set to ISO file
- **Graphics**: Enable 3D acceleration if available

### QEMU/KVM Configuration
```bash
qemu-system-x86_64 \
    -m 16384 \
    -smp 8 \
    -cpu host \
    -enable-kvm \
    -drive file=test-disk.qcow2,format=qcow2,size=100G \
    -cdrom ubuntu-24.04.2-server-ai-amd64.iso \
    -boot d \
    -netdev user,id=net0 \
    -device virtio-net,netdev=net0 \
    -display gtk
```

### Testing Checklist
- [ ] ISO boots correctly
- [ ] Automated installation option available
- [ ] Installation completes without errors
- [ ] System boots after installation
- [ ] Network connectivity works
- [ ] Docker is installed and running
- [ ] AI services can be started
- [ ] Default user can sudo
- [ ] SSH access works
- [ ] Firewall is configured
- [ ] System performance is acceptable

### Post-Installation Tests
1. Login with default credentials (aiserver/changeme123)
2. Change password immediately
3. Verify Docker: `docker --version`
4. Check GPU support: `nvidia-smi` (if GPU present)
5. Start AI services: `cd ~/srv-AI-01 && ./setup.sh && ./manage.sh start`
6. Run system tests: `./test-system.sh`
7. Access web interfaces (ports 3000, 5678, etc.)
EOF

    echo "✅ VM test configuration created: VM-Test-Config.md"
}

# Generate checksums
generate_checksums() {
    echo "🔐 Generating checksums..."
    
    md5sum "$ISO_FILE" > "${ISO_FILE}.md5"
    sha256sum "$ISO_FILE" > "${ISO_FILE}.sha256"
    
    echo "✅ Checksums generated:"
    echo "   MD5: ${ISO_FILE}.md5"
    echo "   SHA256: ${ISO_FILE}.sha256"
}

# Main validation function
main() {
    check_iso_exists
    validate_iso_integrity
    inspect_iso_contents
    generate_checksums
    create_vm_config
    provide_test_recommendations
    
    echo ""
    echo "🎉 ISO Validation Complete!"
    echo ""
    echo "📁 Files created:"
    echo "   - VM-Test-Config.md (VM testing guide)"
    echo "   - ${ISO_FILE}.md5 (MD5 checksum)"
    echo "   - ${ISO_FILE}.sha256 (SHA256 checksum)"
    echo ""
    echo "✅ The ISO appears to be properly built and ready for testing"
    echo "🚀 Proceed with VM or hardware testing using the recommendations above"
}

# Check for required tools
if ! command -v xorriso &> /dev/null; then
    echo "❌ xorriso not found. Please install: sudo apt install xorriso"
    exit 1
fi

# Run validation
main "$@"