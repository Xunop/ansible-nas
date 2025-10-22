#!/bin/bash

# ansible-nas Vagrant testing script
# This script helps you set up and manage a Vagrant test environment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variables
BUILD_DIR="build"
STORAGE_DISK_1="$BUILD_DIR/storage-disk-1.qcow2"
STORAGE_DISK_2="$BUILD_DIR/storage-disk-2.qcow2"
UEFI_VARS_FILE="$BUILD_DIR/nas-vm_VARS.fd"

# Functions
print_header() {
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================${NC}"
}

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_dependencies() {
    local missing_deps=()

    if ! command -v vagrant &> /dev/null; then
        missing_deps+=("vagrant")
    fi

    if ! command -v qemu-img &> /dev/null; then
        missing_deps+=("qemu-img")
    fi

    if [ ${#missing_deps[@]} -ne 0 ]; then
        print_error "Missing required dependencies: ${missing_deps[*]}"
        print_info "Please install the missing packages:"
        echo "  Ubuntu/Debian: sudo apt install vagrant qemu-system-x86"
        echo "  Arch Linux:     sudo pacman -S vagrant qemu"
        echo "  CentOS/RHEL:    sudo yum install vagrant qemu-kvm"
        exit 1
    fi

    if ! vagrant plugin list | grep -q "vagrant-qemu"; then
        print_warning "vagrant-qemu plugin not found"
        print_info "Installing vagrant-qemu plugin..."
        vagrant plugin install vagrant-qemu
    fi
}

setup_test_environment() {
    print_header "Setting Up Vagrant Test Environment"

    # Create build directory
    mkdir -p "$BUILD_DIR"

    # Create storage disks
    print_info "Creating storage disks..."

    if [ ! -f "$STORAGE_DISK_1" ]; then
        qemu-img create -f qcow2 "$STORAGE_DISK_1" 10G
        print_info "Created: $STORAGE_DISK_1"
    else
        print_info "Disk already exists: $STORAGE_DISK_1"
    fi

    if [ ! -f "$STORAGE_DISK_2" ]; then
        qemu-img create -f qcow2 "$STORAGE_DISK_2" 10G
        print_info "Created: $STORAGE_DISK_2"
    else
        print_info "Disk already exists: $STORAGE_DISK_2"
    fi

    # Create UEFI variables file
    if [ ! -f "$UEFI_VARS_FILE" ]; then
        if [ -f "/usr/share/ovmf/x64/OVMF_VARS.4m.fd" ]; then
            cp "/usr/share/ovmf/x64/OVMF_VARS.4m.fd" "$UEFI_VARS_FILE"
            print_info "Created: $UEFI_VARS_FILE"
        else
            print_warning "UEFI variables template not found"
            print_info "Looked for: /usr/share/ovmf/x64/OVMF_VARS.4m.fd"
            print_info "You may need to create this file manually"
        fi
    else
        print_info "UEFI variables file already exists: $UEFI_VARS_FILE"
    fi

    print_info "Test environment setup complete!"
}

start_test_vm() {
    print_header "Starting Test VM"

    if vagrant status | grep -q "nas-test.*running"; then
        print_info "Test VM is already running"
        return 0
    fi

    print_info "Starting nas-test VM..."
    vagrant up nas-test

    print_info "Test VM started successfully!"
    print_info "SSH command: vagrant ssh nas-test"
}

stop_test_vm() {
    print_header "Stopping Test VM"

    if ! vagrant status | grep -q "nas-test.*running"; then
        print_info "Test VM is not running"
        return 0
    fi

    print_info "Stopping nas-test VM..."
    vagrant halt nas-test

    print_info "Test VM stopped!"
}

destroy_test_vm() {
    print_header "Destroying Test VM"

    print_info "Destroying nas-test VM and related resources..."
    vagrant destroy nas-test -f

    print_info "Test VM destroyed!"
}

setup_test_config() {
    print_header "Setting Up Test Configuration"

    local NAS_CONFIG="inventory/nas/group_vars/nas.yml"
    local VAULT_CONFIG="inventory/nas/group_vars/all/vault.yml"

    # Backup existing configs
    if [ -f "$NAS_CONFIG" ]; then
        cp "$NAS_CONFIG" "${NAS_CONFIG}.backup.$(date +%Y%m%d_%H%M%S)"
        print_info "Backed up existing nas.yml"
    fi

    if [ -f "$VAULT_CONFIG" ]; then
        cp "$VAULT_CONFIG" "${VAULT_CONFIG}.backup.$(date +%Y%m%d_%H%M%S)"
        print_info "Backed up existing vault.yml"
    fi

    # Copy minimal configuration
    if [ -f "examples/minimal.yml" ]; then
        cp examples/minimal.yml "$NAS_CONFIG"
        print_info "Copied minimal configuration"

        # Update disk paths for Vagrant
        sed -i 's|- "/dev/sda"|- "/dev/vdb"|' "$NAS_CONFIG"
        sed -i 's|- "/dev/sdb"|- "/dev/vdc"|' "$NAS_CONFIG"
        print_info "Updated disk paths for Vagrant environment"
    else
        print_error "Minimal configuration example not found"
        return 1
    fi

    # Create test vault
    if [ -f "inventory/nas/group_vars/all/vault.yml.example" ]; then
        cp inventory/nas/group_vars/all/vault.yml.example "$VAULT_CONFIG"
        print_info "Copied vault configuration example"

        print_info "You should edit the vault file with test values:"
        print_info "  ansible-vault edit $VAULT_CONFIG"
    else
        print_error "Vault example not found"
        return 1
    fi

    print_info "Test configuration setup complete!"
}

run_ansible_test() {
    print_header "Running Ansible Test"

    print_info "Testing Ansible connectivity..."
    if vagrant ssh nas-test -c "echo 'SSH connection successful'" &>/dev/null; then
        print_info "SSH connectivity test passed"
    else
        print_error "SSH connectivity test failed"
        return 1
    fi

    print_info "Running Ansible playbook..."
    vagrant provision nas-test

    print_info "Ansible test completed!"
}

show_status() {
    print_header "Vagrant Status"

    vagrant status
}

build_iso() {
    print_header "Building Custom Arch Linux ISO"

    if ! command -v ansible-playbook &> /dev/null; then
        print_error "ansible-playbook not found. Please install Ansible."
        return 1
    fi

    print_info "Building custom Arch Linux ISO for NAS installation..."
    print_info "This will create build/archlinux-nas-installer.iso"

    # Check if we're on Arch Linux
    if [ ! -f "/etc/arch-release" ]; then
        print_warning "ISO building requires Arch Linux host system"
        print_info "This script uses archiso tools which are only available on Arch Linux"
        read -p "Do you want to continue anyway? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_info "ISO build cancelled"
            return 0
        fi
    fi

    # Build the ISO
    if ansible-playbook playbooks/prepare_nas_iso.yml; then
        print_info "ISO built successfully!"
        print_info "ISO location: build/archlinux-nas-installer.iso"

        if [ -f "build/archlinux-nas-installer.iso" ]; then
            local iso_size=$(du -h "build/archlinux-nas-installer.iso" | cut -f1)
            print_info "ISO size: $iso_size"
        fi

        print_info "You can now use this ISO for installation or Vagrant box creation"
    else
        print_error "ISO build failed"
        return 1
    fi
}

build_box() {
    print_header "Building Custom Vagrant Box"

    # Check if ISO exists
    if [ ! -f "build/archlinux-nas-installer.iso" ]; then
        print_warning "Custom ISO not found"
        print_info "You can build it with: $0 build-iso"
        read -p "Do you want to build the ISO first? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            build_iso || return 1
        else
            print_info "Using existing Vagrant setup"
        fi
    fi

    # Create installer disk
    print_info "Creating installer disk..."
    mkdir -p build
    qemu-img create -f qcow2 build/installer-disk.qcow2 20G

    # Create UEFI variables file
    if [ ! -f "build/nas-vm_VARS.fd" ] && [ -f "/usr/share/ovmf/x64/OVMF_VARS.4m.fd" ]; then
        cp "/usr/share/ovmf/x64/OVMF_VARS.4m.fd" build/nas-vm_VARS.fd
        print_info "Created UEFI variables file"
    fi

    # Start installer VM
    print_info "Starting installer VM..."
    if vagrant up installer --provider=qemu; then
        print_info "Installer VM started successfully"
    else
        print_error "Failed to start installer VM"
        return 1
    fi

    # Package the box
    print_info "Packaging the box..."
    if vagrant package --base installer --output build/arch-nas.box; then
        print_info "Box packaged successfully"
    else
        print_error "Failed to package box"
        return 1
    fi

    # Add box to Vagrant
    print_info "Adding box to Vagrant..."
    if vagrant box add --name arch-nas-box build/arch-nas.box --force; then
        print_info "Box added to Vagrant"
    else
        print_error "Failed to add box to Vagrant"
        return 1
    fi

    # Clean up installer VM
    print_info "Cleaning up installer VM..."
    vagrant destroy installer -f
    rm -f build/installer-disk.qcow2

    print_info "Custom box build complete!"
    print_info "You can now update Vagrantfile to use this box:"
    print_info "  Change line 81: nas_test_config.vm.box = \"arch-nas-box\""
}

show_help() {
    echo "ansible-nas Vagrant testing script"
    echo
    echo "Usage: $0 [COMMAND]"
    echo
    echo "Commands:"
    echo "  setup      Set up the Vagrant test environment"
    echo "  start      Start the test VM"
    echo "  stop       Stop the test VM"
    echo "  destroy    Destroy the test VM"
    echo "  config     Set up test configuration files"
    echo "  test       Run Ansible test on the VM"
    echo "  status     Show Vagrant status"
    echo "  build-iso  Build custom Arch Linux ISO"
    echo "  build-box  Build custom Vagrant box"
    echo "  clean      Clean up all generated files"
    echo "  help       Show this help message"
    echo
    echo "Quick start:"
    echo "  $0 setup       # Set up environment"
    echo "  $0 config      # Set up test configuration"
    echo "  $0 start       # Start VM"
    echo "  $0 test        # Run Ansible test"
    echo "  $0 destroy     # Clean up when done"
    echo
    echo "Advanced usage:"
    echo "  $0 build-iso   # Build custom Arch Linux ISO"
    echo "  $0 build-box   # Build custom Vagrant box from ISO"
}

clean_all() {
    print_header "Cleaning Up All Files"

    print_warning "This will remove all generated files and destroy the VM"
    read -p "Are you sure? (y/N): " -n 1 -r
    echo

    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # Destroy VM
        vagrant destroy nas-test -f 2>/dev/null || true

        # Remove build directory
        if [ -d "$BUILD_DIR" ]; then
            rm -rf "$BUILD_DIR"
            print_info "Removed build directory"
        fi

        # Remove Vagrant artifacts
        rm -f .vagrant/

        print_info "Cleanup complete!"
    else
        print_info "Cleanup cancelled"
    fi
}

# Main script logic
main() {
    case "${1:-help}" in
        "setup")
            check_dependencies
            setup_test_environment
            ;;
        "start")
            check_dependencies
            start_test_vm
            ;;
        "stop")
            stop_test_vm
            ;;
        "destroy")
            destroy_test_vm
            ;;
        "config")
            setup_test_config
            ;;
        "test")
            run_ansible_test
            ;;
        "status")
            show_status
            ;;
        "build-iso")
            build_iso
            ;;
        "build-box")
            check_dependencies
            build_box
            ;;
        "clean")
            clean_all
            ;;
        "help"|*)
            show_help
            ;;
    esac
}

# Check if we're in the right directory
if [ ! -f "Vagrantfile" ]; then
    print_error "Vagrantfile not found. Please run this script from the ansible-nas root directory."
    exit 1
fi

# Run main function
main "$@"