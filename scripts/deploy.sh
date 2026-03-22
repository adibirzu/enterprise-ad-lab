#!/bin/bash
# Enterprise AD Lab - Deployment wrapper
# Usage: ./deploy.sh [build|ad|servers|security|laps|all|check]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
ANSIBLE_DIR="$PROJECT_ROOT/ansible"
PLAYBOOKS_DIR="$ANSIBLE_DIR/playbooks"
INVENTORY="$ANSIBLE_DIR/inventory/hosts"

# Require ansible_password via environment or prompt
if [ -z "${ANSIBLE_PASSWORD:-}" ]; then
    echo -n "Enter Windows admin password (ansible_password): "
    read -rs ANSIBLE_PASSWORD
    echo
fi
export ANSIBLE_PASSWORD

# Write temporary extra vars file
EXTRA_VARS_FILE=$(mktemp)
python3 -c "import json, os; print(json.dumps({'ansible_password': os.environ['ANSIBLE_PASSWORD']}))" > "$EXTRA_VARS_FILE"
EXTRA="--extra-vars @$EXTRA_VARS_FILE"

cleanup() {
    rm -f "$EXTRA_VARS_FILE" 2>/dev/null || true
}
trap cleanup EXIT

cd "$ANSIBLE_DIR"

# Install Ansible Galaxy collections if not already present
if ! ansible-galaxy collection list ansible.windows 2>/dev/null | grep -q ansible.windows; then
    echo "=== Installing Ansible Galaxy collections ==="
    ansible-galaxy collection install -r requirements.yml --force
fi

run_playbook() {
    local playbook="$1"
    echo "=== Running: $playbook ==="
    ansible-playbook -i "$INVENTORY" "$PLAYBOOKS_DIR/$playbook" $EXTRA
}

case "${1:-all}" in
    build)
        run_playbook "build.yml"
        ;;
    ad)
        run_playbook "ad-servers.yml"
        run_playbook "ad-parent_domain.yml"
        run_playbook "ad-child_domain.yml"
        run_playbook "ad-members.yml"
        run_playbook "ad-trusts.yml"
        run_playbook "ad-data.yml"
        run_playbook "ad-gmsa.yml"
        run_playbook "ad-relations.yml"
        run_playbook "adcs.yml"
        run_playbook "adfs.yml"
        run_playbook "ad-acl.yml"
        ;;
    servers)
        run_playbook "servers.yml"
        ;;
    security)
        run_playbook "security.yml"
        run_playbook "vulnerabilities.yml"
        ;;
    laps)
        run_playbook "laps.yml"
        ;;
    all)
        run_playbook "build.yml"
        run_playbook "ad-servers.yml"
        run_playbook "ad-parent_domain.yml"
        run_playbook "ad-child_domain.yml"
        echo "=== Waiting 5 min for child domain replication ==="
        sleep 300
        run_playbook "ad-members.yml"
        run_playbook "ad-trusts.yml"
        run_playbook "ad-data.yml"
        run_playbook "ad-gmsa.yml"
        run_playbook "ad-relations.yml"
        run_playbook "adcs.yml"
        run_playbook "adfs.yml"
        run_playbook "ad-acl.yml"
        run_playbook "servers.yml"
        run_playbook "security.yml"
        run_playbook "vulnerabilities.yml"
        ;;
    check)
        echo "=== Dry-run: build.yml ==="
        ansible-playbook -i "$INVENTORY" "$PLAYBOOKS_DIR/build.yml" $EXTRA --check
        ;;
    *)
        echo "Usage: $0 [build|ad|servers|security|laps|all|check]"
        echo ""
        echo "  build     - Install prerequisites (NuGet, PowerShellGet)"
        echo "  ad        - Configure all AD domains, trusts, users, ADCS, ADFS, ACLs"
        echo "  servers   - Configure MSSQL, IIS, WebDAV"
        echo "  security  - Apply security hardening and vulnerabilities"
        echo "  laps      - Configure LAPS"
        echo "  all       - Run full deployment (all of the above in order)"
        echo "  check     - Ansible dry-run"
        echo ""
        echo "Environment: ANSIBLE_PASSWORD must be set (or will be prompted)"
        exit 1
        ;;
esac

echo "=== Deployment complete ==="
