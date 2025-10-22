# -*- mode: ruby -*-
# vi: set ft=ruby :

# Define the name for our custom box and the IP for the test VM
BOX_NAME = "arch-nas-box"
BOX_FILE = "build/arch-nas.box" # The output of 'vagrant package'
INSTALLER_DISK = "build/installer-disk.qcow2" # A transient disk for building the box
STORAGE_DISK_1 = "build/storage-disk-1.qcow2" # First data disk for the test VM
STORAGE_DISK_2 = "build/storage-disk-2.qcow2" # Second data disk for the test VM
UEFI_VARS_FILE = "build/nas-vm_VARS.fd" # UEFI variables file

Vagrant.configure("2") do |config|
  #############################################################################
  # STEP 1: VM definition to BUILD the box from your custom ISO.
  # This uses the "no box" method, building the VM from scratch.
  #
  # USAGE (with QEMU provider):
  # 1. Ensure you have the 'vagrant-qemu' plugin: vagrant plugin install vagrant-qemu
  # 2. Create a blank disk image for the installer:
  #    mkdir -p build && qemu-img create -f qcow2 build/installer-disk.qcow2 20G
  # 3. Create a UEFI variables file (copying the template):
  #    cp /usr/share/ovmf/x64/OVMF_VARS.4m.fd build/nas-vm_VARS.fd
  # 4. Run: vagrant up installer --provider=qemu
  # 5. Package: vagrant package --base installer --output build/arch-nas.box
  # 6. Add box: vagrant box add --name arch-nas-box build/arch-nas.box --force
  # 7. Destroy and clean up:
  #    vagrant destroy installer -f
  #    rm build/installer-disk.qcow2 build/nas-vm_VARS.fd
  #############################################################################
  config.ssh.username = "root"
  config.ssh.private_key_path = "/home/xun/.ssh/id_ed25519"

  config.vm.synced_folder ".", "/vagrant", type: "rsync",
    rsync__exclude: ["build/", ".git/"]

  config.vm.define "installer" do |installer_config|
    # We specify NO BOX. This tells Vagrant to create a VM from scratch.
    installer_config.vm.box = nil

    installer_config.vm.provider "qemu" do |qemu|
      # Configure for a standard x86_64 machine
      qemu.arch = "x86_64"
      qemu.machine = "q35"
      qemu.cpu = "max"
      qemu.net_device = "virtio-net-pci"

      qemu.memory = "2G"
      qemu.smp = "2"
      qemu.disk_interface = "virtio"
      
      # Standard QEMU paths on Arch Linux
      qemu.qemu_bin = "/usr/bin/qemu-system-x86_64"
      qemu.qemu_dir = "/usr/share/qemu"
      
      # Configure the main disk and installer ISO
      qemu.image_path = File.expand_path(INSTALLER_DISK)
      qemu.use_default_disk = true
      
      # Attach the installer ISO, UEFI firmware, and boot from the CD
      qemu.extra_qemu_args = [
        '-drive', "if=pflash,format=raw,readonly=on,file=/usr/share/ovmf/x64/OVMF_CODE.4m.fd",
        '-drive', "if=pflash,format=raw,file=#{File.expand_path(UEFI_VARS_FILE)}",
        '-cdrom', File.expand_path('build/archlinux-nas-installer.iso'),
        '-boot', 'd'
      ]
    end
  end

  #############################################################################
  # STEP 2: VM definition to TEST your playbooks using the created box.
  #
  # USAGE:
  # 1. Create storage disks for the test VM:
  #    qemu-img create -f qcow2 build/storage-disk-1.qcow2 10G
  #    qemu-img create -f qcow2 build/storage-disk-2.qcow2 10G
  # 2. Run: vagrant up nas-test
  #############################################################################
  config.vm.define "nas-test" do |nas_test_config|
    # Use the box you created in STEP 1
    # nas_test_config.vm.box = BOX_NAME
    nas_test_config.vm.box = "mybox"
    nas_test_config.vm.hostname = "nas-test"

    nas_test_config.vm.provider "qemu" do |qemu|
      # Configure for a standard x86_64 machine
      qemu.arch = "x86_64"
      qemu.machine = "q35"
      qemu.cpu = "max"
      qemu.net_device = "virtio-net-pci"
      qemu.memory = "2G"
      qemu.smp = "2"
      qemu.display = "none" # Equivalent to -display none -vga none
# Add UEFI firmware and the two extra storage disks
      # These are directly translated from your QEMU command line.
      qemu.extra_qemu_args = [
        '-drive', "if=pflash,format=raw,readonly=on,file=/usr/share/ovmf/x64/OVMF_CODE.4m.fd",
        '-drive', "if=pflash,format=raw,file=#{File.expand_path(UEFI_VARS_FILE)}",
        '-drive', "if=virtio,id=disk1,format=qcow2,file=#{File.expand_path(STORAGE_DISK_1)}",
        '-drive', "if=virtio,id=disk2,format=qcow2,file=#{File.expand_path(STORAGE_DISK_2)}",
        # '-serial', 'stdio'
      ]

      # Standard QEMU paths on Arch Linux
      qemu.qemu_bin = "/usr/bin/qemu-system-x86_64"
      qemu.qemu_dir = "/usr/share/qemu"
      
      # NOTE: The '-cdrom' and '-boot d' options are typically used for the installer VM,
      # not the test VM which should boot from its main hard disk.
      # If you need to attach the ISO for another reason, you can add them here:
      # qemu.extra_qemu_args += ['-cdrom', File.expand_path('build/archlinux-nas-installer.iso')]
      # qemu.extra_qemu_args += ['-boot', 'd']
    end

    nas_test_config.vm.provision "ansible" do |ansible|
      ansible.playbook = "playbooks/nas.yml"
      ansible.inventory_path = "inventory/nas/hosts.ini"
      ansible.verbose = "v"
      ansible.extra_vars = {
        "ansible_user" => "vagrant"
      }
    end
  end
end
