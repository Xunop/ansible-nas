# ansible-nas

一个基于 Ansible 的综合性解决方案，用于部署和管理现代化的网络附加存储 (NAS) 服务器，支持 ZFS、Docker 和多种媒体服务，基于 **Arch Linux**。

**文档**: [English](README.md) | [中文文档](README.zh.md)

> **注意**: 本项目专门为 Arch Linux 系统设计。如果您在寻找基于 Debian/Ubuntu 的 NAS 解决方案，推荐查看优秀的 [davestephens/ansible-nas](https://github.com/davestephens/ansible-nas) 项目，该项目针对 Ubuntu LTS。

## 核心特性

- **ZFS 存储管理**: 自动化池创建、数据集管理和智能快照
- **Docker 服务**: 容器化应用程序与自动反向代理配置
- **文件共享**: Samba 和 NFS 服务器，灵活的共享管理
- **媒体服务**: Jellyfin 流媒体、Immich 照片管理、Dashy 仪表板
- **备份解决方案**: 自动备份到 S3 兼容存储，智能保留策略
- **测试支持**: Vagrant 集成，安全的开发和测试环境
- **监控**: 内置健康检查、ZFS 清理和维护自动化

## 系统要求

- **目标系统**: Arch Linux 或兼容发行版
- **控制节点**: 安装 Ansible（可本地或远程运行）
- **存储**: 最少 2 个磁盘用于 ZFS 镜像设置（推荐确保数据安全）
- **网络**: 具有 sudo 权限的 SSH 访问目标机器
- **硬件**: UEFI 支持，最少 4GB 内存

## 快速开始

### 1. 克隆仓库

```bash
git clone https://github.com/Xunop/ansible-nas.git
cd ansible-nas
```

### 2. 配置

复制并自定义配置模板：

```bash
# 复制配置文件
cp inventory/nas/group_vars/nas.yml.example inventory/nas/group_vars/nas.yml
cp inventory/nas/group_vars/all/vault.yml.example inventory/nas/group_vars/all/vault.yml

# 编辑主配置
nvim inventory/nas/group_vars/nas.yml
```

**需要配置的关键设置：**
- ZFS 池的磁盘路径 (`zfs_pool_disks`)
- 网络设置 (`nas_lan_ip`, `base_domain`)
- 服务的用户名和 ID
- 启用/禁用特定服务

### 3. 保护密钥

使用 Ansible Vault 加密敏感数据：

```bash
# 创建加密vault（将提示输入密码）
ansible-vault edit inventory/nas/group_vars/all/vault.yml
```

**必需的密钥：**
- Samba 用户密码
- Traefik SSL 证书和 API 令牌
- Immich 数据库凭据
- Restic 备份密码

### 4. 设置目标机器

用目标系统配置 inventory：

```bash
nvim inventory/nas/hosts
```

示例：
```ini
[nas]
nas-server ansible_host=192.168.1.100 ansible_user=admin

[nas:vars]
ansible_python_interpreter=/usr/bin/python3
timezone=Asia/Shanghai
```

### 5. 部署

```bash
# 测试运行（推荐）
ansible-playbook -i inventory/nas/hosts playbooks/nas.yml --check

# 完整部署
ansible-playbook -i inventory/nas/hosts playbooks/nas.yml --ask-vault-pass

# 仅部署特定服务
ansible-playbook -i inventory/nas/hosts playbooks/nas.yml --tags "traefik,jellyfin" --ask-vault-pass
```

您的 NAS 将自动配置：
- ZFS 存储池和数据集
- Docker 容器环境
- 选定的服务（Traefik、Jellyfin 等）
- 文件共享（Samba/NFS）
- 自动备份系统

## 服务

### 核心服务
- **Traefik**: 反向代理和 SSL 终止（端口 80, 443）
- **OpenList**: 文件管理器和 S3 存储（端口 5244, 5246）
- **Dashy**: 服务仪表板（端口 8097）

### 媒体服务
- **Jellyfin**: 媒体流媒体服务器（端口 8096）
- **Immich**: 照片和视频管理（端口 8098）

### 存储服务
- **ZFS**: 具有数据保护功能的高级文件系统
- **Sanoid**: 自动快照管理
- **Samba**: Windows 文件共享
- **NFS**: 网络文件共享
- **Resticprofile**: 自动备份到 S3 存储

## 项目结构

```
ansible-nas/
├── inventory/nas/          # 配置和清单
├── playbooks/              # 主要部署playbooks
├── roles/                  # 服务的Ansible角色
├── scripts/                # 辅助脚本
└── tests/                  # 测试配置
```

## 测试

使用 Vagrant 进行测试和开发：

```bash
# 设置测试环境
./scripts/vagrant-test.sh setup

# 启动测试VM
./scripts/vagrant-test.sh start

# 运行测试
./scripts/vagrant-test.sh test

# 清理
./scripts/vagrant-test.sh destroy
```

## 文档

详细文档请参见 [docs](docs/) 目录。

## 致谢

- 受 [davestephens/ansible-nas](https://github.com/davestephens/ansible-nas) 项目启发，该项目提供了优秀的基于 Debian/Ubuntu 的 NAS 解决方案，支持许多应用程序
- Arch Linux 社区提供了前沿的软件包和优秀的文档

## 许可证

本项目根据 MIT 许可证授权 - 详见 [LICENSE](LICENSE) 文件。
