# Enterprise AD Lab - Apex Global Solutions

A realistic enterprise Active Directory lab for security testing, monitoring demos, and red/blue team training. Replaces fantasy-themed lab identities with a multinational corporate environment.

## Domain Architecture

| Domain | NETBIOS | Role | Description |
|--------|---------|------|-------------|
| `apex.corp` | APEX | Forest root | US HQ - Executive, IT, Finance, Legal, HR, Marketing |
| `eu.apex.corp` | EU | Child domain | European subsidiary - Engineering, Sales, Operations |
| `apexasia.com` | APAC | Separate forest | APAC partner - Management, Engineering, Sales, Ops |

## Host Mapping (5 VMs)

| Key | Hostname | Role | Domain | OS | IP |
|-----|----------|------|--------|-----|-----|
| dc01 | hq-dc01 | Primary DC (HQ) | apex.corp | Server 2019 | 192.168.56.30 |
| dc02 | eu-dc01 | Child DC (Europe) | eu.apex.corp | Server 2019 | 192.168.56.31 |
| srv02 | eu-app01 | Member server (MSSQL, IIS) | eu.apex.corp | Server 2019 | 192.168.56.32 |
| dc03 | apac-dc01 | APAC DC | apexasia.com | Server 2016 | 192.168.56.33 |
| srv03 | apac-db01 | APAC DB (MSSQL) | apexasia.com | Server 2016 | 192.168.56.34 |

## Users

210+ users across 3 domains with realistic corporate departments:

- **apex.corp**: ~80 users (Executive, IT, Finance, Legal, HR, Marketing, Service Accounts, Contractors)
- **eu.apex.corp**: ~70 users (Engineering, Sales, Operations, Regional IT, Service Accounts, Contractors)
- **apexasia.com**: ~60 users (Management, Engineering, Sales, Operations, Service Accounts, Contractors)

### Vulnerability Properties

- 6 users with weak passwords (Password1, Welcome2024, Summer2024, Apex123)
- 2 users with password = username
- 2 users with password in AD description field
- 3 AS-REP roasting targets (DoesNotRequirePreAuth)
- 6 accounts with SPNs (Kerberoasting targets)
- 2 constrained delegation configurations
- ACL abuse chains (GenericAll, WriteDacl, WriteOwner, ForceChangePassword)
- 1 GPO abuse path
- MSSQL linked servers between eu-app01 and apac-db01

## Deployment Options

### Option 1: OCI Resource Manager Stack (Recommended)

Deploy directly from the OCI Console with a guided UI — no local tools required.

1. Download the stack: `cd terraform/oci-stack && zip -r ../apex-ad-lab-stack.zip .`
2. Go to **OCI Console > Developer Services > Resource Manager > Stacks**
3. Click **Create Stack** > Upload the ZIP file
4. Fill in the form:
   - **Compartment**: Select your target compartment
   - **Region**: Select your OCI region
   - **Availability Domain**: Select an AD
   - **SSH Public Key**: Paste your public key
   - **Windows Password**: Set a complex password (12+ chars, mixed case, numbers, symbols)
   - All other fields have sensible defaults
5. Click **Plan** then **Apply**
6. After apply completes, SSH to the jumpbox and tail the provisioning log:
   ```bash
   ssh ubuntu@<jumpbox_public_ip> 'tail -f /var/log/apex-provision.log'
   ```

The jumpbox automatically clones this repo, installs Ansible, and runs all playbooks. Full provisioning takes 30-60 minutes.

### Option 2: Local Terraform + Ansible

For development or customization:

```bash
# 1. Generate config.json from YAML sources
python3 scripts/generate_users.py

# 2. Validate user configuration
python3 scripts/generate_users.py --validate

# 3. Deploy infrastructure (OCI)
cd terraform/oci
cp terraform.tfvars.example terraform.tfvars  # Edit with your values
terraform init && terraform apply

# 4. Run Ansible deployment from jumpbox
./scripts/deploy.sh all
```

### Option 3: Existing VCN Integration

If deploying into an existing OCI-DEMO environment, use the C29 component:

```bash
cd ~/dev/OCI-DEMO
python deploy.py -c c29
```

## Prerequisites

- **OCI Tenancy** with sufficient limits:
  - 5 Windows VMs (VM.Standard.E5.Flex, 2 OCPU / 32 GB each)
  - 1 Ubuntu jumpbox (VM.Standard.E5.Flex, 2 OCPU / 16 GB)
  - 1 VCN, 2 subnets, Internet Gateway, NAT Gateway
- **Windows Server images** available in your region (2016 Standard, 2019 Standard)
- **SSH key pair** for jumpbox access

## Project Structure

```
ansible/          Roles and playbooks (from GOADv3)
  playbooks/      22 Ansible playbooks (build, AD, ADCS, ADFS, security, vulns)
  roles/          43 Ansible roles (AD, services, vulnerabilities)
  inventory/      Host inventory and group variables
data/             config.json + YAML user sources
terraform/
  oci/            Local Terraform (CLI-based deployment)
  oci-stack/      OCI Resource Manager stack (Console deployment)
scripts/          Deployment tools and PowerShell vuln scripts
files/            Vulnerability files deployed to hosts
tools/            Integration mapping and utilities
```

## Integration with Other Projects

| Account | Purpose | Connected Project |
|---------|---------|-------------------|
| svc.crm | CRM portal service (SPN) | enterprise-crm-portal |
| svc.sso | SSO/IDCS federation | OCI-DEMO |
| svc.droneshop | ATP database service | octo-drone-shop |
| svc.monitoring | OCI mgmt agent | OCI-DEMO |
| nina.patel | SOC dashboard user | OCI-DEMO |
| derek.hoffman | OCI admin role | OCI-DEMO |

## Based On

Built on [GOAD (Game of Active Directory)](https://github.com/Orange-Cyberdefense/GOAD) Ansible roles and playbook framework.
