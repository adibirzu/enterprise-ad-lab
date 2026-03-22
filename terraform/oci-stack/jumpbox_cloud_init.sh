#!/bin/bash
# =============================================================================
# Enterprise AD Lab — Jumpbox Cloud-Init Script
# =============================================================================
# Clones the enterprise-ad-lab repo, installs Ansible + dependencies, writes a
# dynamic inventory, waits for all Windows hosts, then runs the full playbook
# sequence. All output is logged to /var/log/apex-provision.log.
#
# Variables injected via Terraform templatefile():
#   windows_password, repo_url, repo_branch, windows_hosts (JSON map),
#   enable_management_agent, management_agent_install_key

set -euo pipefail
exec > >(tee -a /var/log/apex-provision.log) 2>&1
echo "=== Enterprise AD Lab provisioning started at $(date -u) ==="

APEX_USER="apex"
APEX_HOME="/home/$APEX_USER"
APEX_DIR="$APEX_HOME/enterprise-ad-lab"
ANSIBLE_DIR="$APEX_DIR/ansible"
VENV_DIR="$APEX_HOME/.apex/.venv"

# --- Create apex user ---
if ! id "$APEX_USER" &>/dev/null; then
  useradd -m -s /bin/bash "$APEX_USER"
  echo "$APEX_USER ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$APEX_USER
fi

# --- Install system packages ---
echo "=== Installing system packages ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y git python3-venv python3-pip netcat-openbsd jq

# --- Clone enterprise-ad-lab repository ---
echo "=== Cloning enterprise-ad-lab repository ==="
if [ ! -d "$APEX_DIR" ]; then
  su - "$APEX_USER" -c "git clone --branch '${repo_branch}' '${repo_url}' '$APEX_DIR'"
fi

# --- Set up Python virtual environment ---
echo "=== Setting up Python venv ==="
mkdir -p "$APEX_HOME/.apex"
su - "$APEX_USER" -c "python3 -m venv '$VENV_DIR'"
su - "$APEX_USER" -c "source '$VENV_DIR/bin/activate' && pip install --upgrade pip && pip install 'ansible[azure]' pywinrm"

# --- Install Ansible Galaxy collections ---
echo "=== Installing Ansible Galaxy collections ==="
su - "$APEX_USER" -c "source '$VENV_DIR/bin/activate' && cd '$ANSIBLE_DIR' && ansible-galaxy collection install -r requirements.yml --force"

# --- Generate config.json if generate_users.py exists ---
if [ -f "$APEX_DIR/scripts/generate_users.py" ]; then
  echo "=== Generating config.json ==="
  su - "$APEX_USER" -c "cd '$APEX_DIR' && python3 scripts/generate_users.py" || true
fi

# --- Write dynamic Ansible inventory ---
echo "=== Writing Ansible inventory ==="
cat > "$ANSIBLE_DIR/inventory/hosts" <<'INVEOF'
[default]
; apex.corp (Forest Root - US HQ)
%{ for key, host in windows_hosts ~}
${host.dict_key} ansible_host=${host.private_ip} dns_domain=${host.dns_domain} dict_key=${host.dict_key} ansible_user=ansible
%{ endfor ~}

[all:vars]
domain_name=enterprise-ad-lab
admin_user=administrator
keyboard_layouts=["en-US", "da-DK", "fr-FR"]

; OCI VMs — single adapter
add_route=no
route_gateway=192.168.56.1
route_network=10.0.0.0/8
two_adapters=no
domain_adapter=Ethernet 2
enable_http_proxy=no

; DNS
force_dns_server=no
dns_server=1.1.1.1
dns_server_forwarder=1.1.1.1

; WinRM connection
ansible_connection=winrm
ansible_winrm_server_cert_validation=ignore
ansible_winrm_transport=basic
ansible_port=5986
ansible_winrm_scheme=https
ansible_winrm_operation_timeout_sec=250
ansible_winrm_read_timeout_sec=300
message_encryption=auto

[domain]
dc01
dc02
dc03
srv02
srv03

[dc]
dc01
dc02
dc03

[server]
srv02
srv03

[workstation]

[parent_dc]
dc01
dc03

[child_dc]
dc02

[trust]
dc01
dc03

[adcs]
dc01
srv03

[adcs_customtemplates]
dc03

[iis]
srv02

[mssql]
srv02
srv03

[mssql_ssms]
srv02

[webdav]
srv02
srv03

[laps_dc]
dc03

[laps_server]
srv03

[laps_workstation]

[update]
srv02

[no_update]
dc01
dc02
dc03
srv03

[defender_on]
dc01
dc02
dc03
srv03

[defender_off]
srv02

[extensions]
INVEOF

chown "$APEX_USER:$APEX_USER" "$ANSIBLE_DIR/inventory/hosts"

# --- Create symlink for vulns/files role path resolution ---
mkdir -p "$ANSIBLE_DIR/ad/enterprise-ad-lab"
ln -sf ../../../files "$ANSIBLE_DIR/ad/enterprise-ad-lab/files"

# --- Wait for WinRM on all Windows hosts ---
wait_for_winrm() {
  local host_ip="$1"
  local host_name="$2"
  local max_wait=1800  # 30 minutes
  local elapsed=0
  local interval=15

  echo "Waiting for WinRM on $host_name ($host_ip)..."
  while [ $elapsed -lt $max_wait ]; do
    if nc -z -w 3 "$host_ip" 5986 2>/dev/null; then
      echo "  $host_name ($host_ip) WinRM is ready after $${elapsed}s"
      return 0
    fi
    sleep $interval
    elapsed=$((elapsed + interval))
  done
  echo "  WARNING: $host_name ($host_ip) WinRM not reachable after $${max_wait}s"
  return 1
}

echo "=== Waiting for Windows hosts ==="
%{ for key, host in windows_hosts ~}
wait_for_winrm "${host.private_ip}" "${host.dict_key}"
%{ endfor ~}

# Allow extra settling time after WinRM comes up
echo "Waiting 60s for Windows services to stabilize..."
sleep 60

# --- Write extra vars file with password ---
echo "=== Writing Ansible credentials ==="
python3 -c "import json, sys; print(json.dumps({'ansible_password': sys.argv[1]}))" \
  "${windows_password}" > /tmp/apex_extra_vars.json
chown "$APEX_USER:$APEX_USER" /tmp/apex_extra_vars.json
EXTRA="--extra-vars @/tmp/apex_extra_vars.json"

# --- Run Ansible playbooks ---
run_playbook() {
  local playbook="$1"
  echo "=== Running playbook: $playbook at $(date -u) ==="
  su - "$APEX_USER" -c "source '$VENV_DIR/bin/activate' && cd '$ANSIBLE_DIR' && ansible-playbook -i inventory/hosts playbooks/$playbook $EXTRA"
  echo "=== Completed playbook: $playbook at $(date -u) ==="
}

echo "=== Starting Apex AD Lab playbook sequence at $(date -u) ==="

# Phase 1: Core AD setup
PLAYBOOKS_PHASE1=(
  "build.yml"
  "ad-servers.yml"
  "ad-parent_domain.yml"
  "ad-child_domain.yml"
)

for pb in "$${PLAYBOOKS_PHASE1[@]}"; do
  run_playbook "$pb"
done

# Wait 5 minutes after child domain creation for replication
echo "Waiting 5 minutes for child domain to stabilize..."
sleep 300

# Phase 2: Domain data, services, security, vulnerabilities
PLAYBOOKS_PHASE2=(
  "ad-members.yml"
  "ad-trusts.yml"
  "ad-data.yml"
  "ad-gmsa.yml"
  "ad-relations.yml"
  "adcs.yml"
  "adfs.yml"
  "ad-acl.yml"
  "servers.yml"
  "security.yml"
  "vulnerabilities.yml"
)

for pb in "$${PLAYBOOKS_PHASE2[@]}"; do
  run_playbook "$pb"
done

echo "=== Core Apex AD Lab provisioning completed at $(date -u) ==="

# --- Management Agent ---
%{ if enable_management_agent ~}
echo "=== Running Management Agent playbook ==="
export OCI_MGMT_AGENT_INSTALL_KEY="${management_agent_install_key}"
run_playbook "oci_management_agent.yml"
%{ endif ~}

# --- Cleanup sensitive data ---
rm -f /tmp/apex_extra_vars.json

echo "============================================="
echo "=== Enterprise AD Lab provisioning FINISHED at $(date -u) ==="
echo "============================================="
echo ""
echo "Domain Architecture:"
echo "  apex.corp       (Forest Root - US HQ)    - hq-dc01   192.168.56.30"
echo "  eu.apex.corp    (Child Domain - Europe)   - eu-dc01   192.168.56.31"
echo "  eu.apex.corp    (Member Server)           - eu-app01  192.168.56.32"
echo "  apexasia.com    (Separate Forest - APAC)  - apac-dc01 192.168.56.33"
echo "  apexasia.com    (APAC DB Server)          - apac-db01 192.168.56.34"
echo ""
echo "Total users: 210+ across 3 domains"
echo "SSH to jumpbox, then use Ansible to interact with VMs."
