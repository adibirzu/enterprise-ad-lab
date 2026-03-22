# =============================================================================
# OCI Resource Manager Stack Variables for Enterprise AD Lab
# =============================================================================
# Note: tenancy_ocid and compartment_ocid are auto-injected by ORM.
# No auth variables (user_ocid, fingerprint, private_key_path) needed.

# --- Identity & Region ---

variable "tenancy_ocid" {
  description = "The OCID of the tenancy (auto-injected by ORM)."
  type        = string
}

variable "compartment_ocid" {
  description = "The compartment where all resources will be created."
  type        = string
}

variable "region" {
  description = "The OCI region for deployment."
  type        = string
  default     = "eu-frankfurt-1"
}

variable "availability_domain" {
  description = "The availability domain for instance placement."
  type        = string
}

# --- SSH & Credentials ---

variable "ssh_authorized_keys" {
  description = "Your SSH public key for accessing the jumpbox."
  type        = string
}

variable "windows_password" {
  description = "Password for the 'ansible' user on all Windows instances. Must meet Windows complexity requirements."
  type        = string
  sensitive   = true
}

# --- Network ---

variable "vcn_cidr" {
  description = "CIDR block for the VCN."
  type        = string
  default     = "192.168.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet (jumpbox)."
  type        = string
  default     = "192.168.57.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for the private subnet (Windows AD hosts)."
  type        = string
  default     = "192.168.56.0/24"
}

variable "create_service_gateway" {
  description = "Create a Service Gateway for OCI service access without internet."
  type        = bool
  default     = true
}

# --- Windows Compute ---

variable "windows_shape" {
  description = "Compute shape for Windows AD instances."
  type        = string
  default     = "VM.Standard.E5.Flex"
}

variable "windows_ocpus" {
  description = "Number of OCPUs for each Windows instance."
  type        = number
  default     = 2
}

variable "windows_memory_in_gbs" {
  description = "Memory in GBs for each Windows instance."
  type        = number
  default     = 32
}

variable "windows_boot_volume_size_in_gbs" {
  description = "Boot volume size in GBs for Windows instances."
  type        = number
  default     = 256
}

variable "windows2019_image_ocid" {
  description = "Override image OCID for Windows Server 2019. Leave empty for auto-lookup."
  type        = string
  default     = ""
}

variable "windows2016_image_ocid" {
  description = "Override image OCID for Windows Server 2016. Leave empty for auto-lookup."
  type        = string
  default     = ""
}

# --- Jumpbox ---

variable "jumpbox_shape" {
  description = "Compute shape for the jumpbox (runs Ansible)."
  type        = string
  default     = "VM.Standard.E5.Flex"
}

variable "jumpbox_ocpus" {
  description = "Number of OCPUs for the jumpbox."
  type        = number
  default     = 2
}

variable "jumpbox_memory_in_gbs" {
  description = "Memory in GBs for the jumpbox."
  type        = number
  default     = 16
}

variable "jumpbox_boot_volume_size_in_gbs" {
  description = "Boot volume size in GBs for the jumpbox."
  type        = number
  default     = 50
}

variable "ubuntu_image_ocid" {
  description = "Override image OCID for Ubuntu 22.04. Leave empty for auto-lookup."
  type        = string
  default     = ""
}

variable "repo_url" {
  description = "Git repository URL for the enterprise-ad-lab project."
  type        = string
  default     = "https://github.com/adibirzu/enterprise-ad-lab.git"
}

variable "repo_branch" {
  description = "Git branch to checkout."
  type        = string
  default     = "main"
}

# --- Management Agent ---

variable "enable_management_agent" {
  description = "Run the OCI Management Agent install playbook after provisioning."
  type        = bool
  default     = false
}

variable "management_agent_install_key" {
  description = "OCI Management Agent install key (required if enable_management_agent is true)."
  type        = string
  default     = ""
  sensitive   = true
}

# --- Tags ---

variable "freeform_tags" {
  description = "Freeform tags applied to all resources."
  type        = map(string)
  default = {
    "Project" = "enterprise-ad-lab"
    "Lab"     = "apex-global"
  }
}

variable "defined_tags" {
  description = "Defined tags applied to all resources."
  type        = map(string)
  default     = {}
}
