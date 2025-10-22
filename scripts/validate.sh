#!/bin/bash

# ansible-nas configuration validation script
# This script validates your configuration before running playbooks

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variables
NAS_CONFIG="inventory/nas/group_vars/nas.yml"
VAULT_CONFIG="inventory/nas/group_vars/all/vault.yml"
INVENTORY_FILE="inventory/nas/hosts"
ERRORS=0
WARNINGS=0

# Functions
print_header() {
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================${NC}"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_info() {
    echo -e "${BLUE}[ℹ]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[⚠]${NC} $1"
    ((WARNINGS++))
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
    ((ERRORS++))
}

check_file_exists() {
    local file="$1"
    local description="$2"

    if [ -f "$file" ]; then
        print_success "$description found: $file"
        return 0
    else
        print_error "$description not found: $file"
        return 1
    fi
}

check_vault_encrypted() {
    local file="$1"

    if [ -f "$file" ]; then
        if head -n1 "$file" | grep -q "\$ANSIBLE_VAULT"; then
            print_success "Vault file is encrypted: $file"
            return 0
        else
            print_warning "Vault file is not encrypted: $file"
            return 1
        fi
    fi
    return 1
}

validate_yaml() {
    local file="$1"
    local description="$2"

    if command -v python3 &> /dev/null; then
        if python3 -c "import yaml; yaml.safe_load(open('$file'))" 2>/dev/null; then
            print_success "$description has valid YAML syntax"
            return 0
        else
            print_error "$description has invalid YAML syntax"
            return 1
        fi
    else
        print_warning "Python3 not available, skipping YAML validation"
        return 0
    fi
}

check_disk_paths() {
    local config="$1"

    print_info "Checking disk paths in configuration..."

    # Extract disk paths from config
    local disks=$(grep -A 10 "zfs_pool_disks:" "$config" | grep -E "^\s*-\s*\"/dev/" | sed 's/.*"\([^"]*\)".*/\1/' || true)

    if [ -z "$disks" ]; then
        print_error "No disk paths found in configuration"
        return 1
    fi

    while IFS= read -r disk; do
        if [ -b "$disk" ]; then
            print_success "Disk exists: $disk"
        else
            print_warning "Disk not found (may be expected if not yet created): $disk"
        fi
    done <<< "$disks"
}

check_ansible_connectivity() {
    local inventory="$1"

    if command -v ansible &> /dev/null; then
        print_info "Testing Ansible connectivity..."

        if ansible -i "$inventory" all -m ping &>/dev/null; then
            print_success "Ansible connectivity test passed"
            return 0
        else
            print_warning "Ansible connectivity test failed"
            print_info "This is normal if the target system is not set up yet"
            return 1
        fi
    else
        print_warning "Ansible not available, skipping connectivity test"
        return 0
    fi
}

validate_services() {
    local config="$1"

    print_info "Validating service configuration..."

    # Check for required service keys
    local required_keys=("config_dir" "image")
    local services=$(grep -E "^\s*\w+:" "$config" | grep -v "^[[:space:]]*#" | grep -v "zfs_" | grep -v "sanoid_" | grep -v "nas_" | grep -v "linux_" | grep -v "repositories_" | grep -v "common_packages" | grep -v "container_" | grep -v "media_path" | grep -v "traefik_" | grep -v "samba_" | grep -v "nfs_" | grep -v "resticprofile_" | sed 's/^\s*\([^:]*\):.*/\1/' || true)

    for service in $services; do
        if grep -q "enabled: true" -A 20 "$service" "$config" 2>/dev/null; then
            for key in "${required_keys[@]}"; do
                if grep -q "$key:" -A 50 "$service:" "$config" 2>/dev/null; then
                    print_success "Service '$service' has required key: $key"
                else
                    print_warning "Service '$service' missing required key: $key"
                fi
            done
        fi
    done
}

check_secrets() {
    local config="$1"

    print_info "Checking for vault variable references..."

    local vault_vars=$(grep -o "{{ vault_[^}]* }}" "$config" | sort -u || true)

    if [ -z "$vault_vars" ]; then
        print_info "No vault variables found in configuration"
        return 0
    fi

    print_info "Found vault variables that need to be defined in vault.yml:"
    while IFS= read -r var; do
        echo "  • $var"
    done <<< "$vault_vars"

    if check_vault_encrypted "$VAULT_CONFIG"; then
        print_success "Vault file exists and is encrypted"

        # Try to decrypt vault to check if variables exist (without showing values)
        if command -v ansible-vault &> /dev/null; then
            local temp_file=$(mktemp)
            if ansible-vault view "$VAULT_CONFIG" > "$temp_file" 2>/dev/null; then
                for var in $vault_vars; do
                    local vault_var=$(echo "$var" | sed 's/{{ vault_\([^}]*\) }}/\1/')
                    if grep -q "^$vault_var:" "$temp_file"; then
                        print_success "Vault variable defined: $vault_var"
                    else
                        print_warning "Vault variable not defined: $vault_var"
                    fi
                done
                rm -f "$temp_file"
            else
                print_warning "Could not decrypt vault file to check variables"
            fi
        fi
    fi
}

# Main validation
main() {
    print_header "ansible-nas Configuration Validation"

    print_info "This script validates your ansible-nas configuration."
    print_info "Fix any errors before running the main playbook."
    echo

    # Check required files
    print_header "Checking Required Files"

    check_file_exists "$NAS_CONFIG" "NAS configuration"
    check_file_exists "$INVENTORY_FILE" "Inventory file"

    # Validate file formats
    print_header "Validating File Formats"

    if [ -f "$NAS_CONFIG" ]; then
        validate_yaml "$NAS_CONFIG" "NAS configuration"
    fi

    # Check disk paths
    if [ -f "$NAS_CONFIG" ]; then
        print_header "Checking Disk Configuration"
        check_disk_paths "$NAS_CONFIG"
    fi

    # Check vault configuration
    print_header "Checking Vault Configuration"

    if check_file_exists "$VAULT_CONFIG" "Vault configuration"; then
        check_vault_encrypted "$VAULT_CONFIG"
    else
        print_info "Vault configuration not found. You can create it from vault.yml.example"
    fi

    # Check secrets
    if [ -f "$NAS_CONFIG" ]; then
        print_header "Checking Secrets Configuration"
        check_secrets "$NAS_CONFIG"
    fi

    # Validate services
    if [ -f "$NAS_CONFIG" ]; then
        print_header "Validating Services Configuration"
        validate_services "$NAS_CONFIG"
    fi

    # Test connectivity
    if [ -f "$INVENTORY_FILE" ]; then
        print_header "Testing Connectivity"
        check_ansible_connectivity "$INVENTORY_FILE"
    fi

    # Summary
    print_header "Validation Summary"

    if [ $ERRORS -eq 0 ]; then
        print_success "Configuration validation passed!"

        if [ $WARNINGS -eq 0 ]; then
            print_info "You're ready to run the playbook!"
            echo
            print_info "Next steps:"
            echo "  1. If you haven't already, encrypt your vault:"
            echo "     ansible-vault encrypt $VAULT_CONFIG"
            echo "  2. Test connectivity:"
            echo "     ansible -i $INVENTORY_FILE all -m ping"
            echo "  3. Run the playbook:"
            echo "     ansible-playbook -i $INVENTORY_FILE playbooks/nas.yml"
        else
            print_warning "Configuration passed with $WARNINGS warning(s)."
            print_info "Review the warnings above, but you should be able to proceed."
        fi
    else
        print_error "Configuration validation failed with $ERRORS error(s) and $WARNINGS warning(s)."
        print_info "Please fix the errors before running the playbook."
        echo
        print_info "Common fixes:"
        echo "  • Copy .example files to create missing configuration files"
        echo "  • Encrypt your vault: ansible-vault encrypt $VAULT_CONFIG"
        echo "  • Update disk paths in $NAS_CONFIG"
        echo "  • Define missing vault variables in $VAULT_CONFIG"

        exit 1
    fi
}

# Check dependencies
check_dependencies() {
    if ! command -v ansible &> /dev/null; then
        print_warning "Ansible not found. Some validation checks will be skipped."
    fi

    if ! command -v python3 &> /dev/null; then
        print_warning "Python3 not found. YAML syntax validation will be skipped."
    fi
}

# Script execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    check_dependencies
    main "$@"
fi
