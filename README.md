# ansible-nas

A comprehensive Ansible-based solution for deploying and managing a modern Network Attached Storage (NAS) server with ZFS, Docker, and various media services, base on **Arch Linux**.

**Documentation**: [English](README.md) | [中文文档](README.zh.md)

> **Note**: This project is specifically designed for Arch Linux systems. If you're looking for a Debian/Ubuntu-based NAS solution, check out the excellent [davestephens/ansible-nas](https://github.com/davestephens/ansible-nas) project which targets Ubuntu LTS.

## Features

- **ZFS Storage Management**: Automated pool creation, dataset management, and intelligent snapshots
- **Docker Services**: Containerized applications with automatic reverse proxy configuration
- **File Sharing**: Samba and NFS servers with flexible share management
- **Media Services**: Jellyfin streaming, Immich photo management, and Dashy dashboard
- **Backup Solution**: Automated backups to S3-compatible storage with retention policies
- **Testing Support**: Vagrant integration for safe development and testing
- **Monitoring**: Built-in health checks, ZFS scrubbing, and maintenance automation

## Requirements

- **Target System**: Arch Linux or compatible distribution
- **Control Node**: Ansible installed (can run locally or remotely)
- **Storage**: Minimum 2 disks for ZFS mirror setup (recommended for data safety)
- **Network**: SSH access with sudo privileges on target machine
- **Hardware**: UEFI support, minimum 4GB RAM

## Quick Start

### 1. Clone Repository

```bash
git clone https://github.com/Xunop/ansible-nas.git
cd ansible-nas
```

### 2. Configure

Copy and customize the configuration templates:

```bash
# Copy configuration files
cp inventory/nas/group_vars/nas.yml.example inventory/nas/group_vars/nas.yml
cp inventory/nas/group_vars/all/vault.yml.example inventory/nas/group_vars/all/vault.yml

# Edit main configuration
nvim inventory/nas/group_vars/nas.yml
```

**Key Settings to Configure:**
- Disk paths for ZFS pool (`zfs_pool_disks`)
- Network settings (`nas_lan_ip`, `base_domain`)
- Usernames and IDs for services
- Enable/disable specific services

### 3. Set Up Secrets

Encrypt sensitive data with Ansible Vault:

```bash
# Create encrypted vault (will prompt for password)
ansible-vault edit inventory/nas/group_vars/all/vault.yml
```

**Required Secrets:**
- Samba user passwords
- Traefik SSL certificates and API tokens
- Immich database credentials
- Restic backup passwords

### 4. Configure Inventory

Edit the inventory file with your target system:

```bash
nvim inventory/nas/hosts
```

Example:
```ini
[nas]
nas-server ansible_host=192.168.1.100 ansible_user=admin

[nas:vars]
ansible_python_interpreter=/usr/bin/python3
timezone=Asia/Shanghai
```

### 5. Deploy

```bash
# Test run (recommended)
ansible-playbook -i inventory/nas/hosts playbooks/nas.yml --check

# Full deployment
ansible-playbook -i inventory/nas/hosts playbooks/nas.yml --ask-vault-pass

# Deploy specific services only
ansible-playbook -i inventory/nas/hosts playbooks/nas.yml --tags "traefik,jellyfin" --ask-vault-pass
```

Your NAS will be automatically configured with:
- ZFS storage pool and datasets
- Docker container environment
- Selected services (Traefik, Jellyfin, etc.)
- File sharing (Samba/NFS)
- Automated backup system

## Services

### Core Services
- **Traefik**: Reverse proxy & SSL termination (ports 80, 443)
- **OpenList**: File manager & S3 storage (ports 5244, 5246)
- **Dashy**: Service dashboard (port 8097)

### Media Services
- **Jellyfin**: Media streaming server (port 8096)
- **Immich**: Photo & video management (port 8098)

### Storage Services
- **ZFS**: Advanced filesystem with data protection
- **Sanoid**: Automated snapshot management
- **Samba**: Windows file sharing
- **NFS**: Network file sharing
- **Resticprofile**: Automated backup to S3 storage

## Project Structure

```
ansible-nas/
├── inventory/nas/          # Configuration and inventory
├── playbooks/              # Main deployment playbooks
├── roles/                  # Ansible roles for services
├── scripts/                # Helper scripts
└── tests/                  # Test configurations
```

## Testing

For testing and development, use Vagrant:

```bash
# Set up test environment
./scripts/vagrant-test.sh setup

# Start test VM
./scripts/vagrant-test.sh start

# Run tests
./scripts/vagrant-test.sh test

# Clean up
./scripts/vagrant-test.sh destroy
```

## Documentation

For detailed documentation, see the [docs](docs/README.md) directory.

## Acknowledgments

- Inspired by the [davestephens/ansible-nas](https://github.com/davestephens/ansible-nas) project, which provides an excellent Debian/Ubuntu-based NAS solution with many applications
- The Arch Linux community for providing cutting-edge packages and excellent documentation

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
