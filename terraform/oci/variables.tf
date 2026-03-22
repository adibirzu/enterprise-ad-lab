variable "create_service_gateway" {
  description = "Flag to create the service gateway"
  type        = bool
  default     = false
}

variable "label_prefix" {
  description = "Prefix for resource labels"
  type        = string
  default     = "none"
}

variable "service_gateway_display_name" {
  description = "Display name for the service gateway"
  type        = string
  default     = "Service Gateway"
}

variable "tenancy_ocid" {
  description = "The OCID of your tenancy."
  type        = string
}

variable "user_ocid" {
  description = "The OCID of the user calling the API."
  type        = string
}

variable "fingerprint" {
  description = "The fingerprint of the API key."
  type        = string
}

variable "private_key_path" {
  description = "The path to the private key."
  type        = string
}

variable "region" {
  description = "The region to use."
  type        = string
  default     = "eu-frankfurt-1"
}

variable "compartment_ocid" {
  description = "The OCID of the compartment to use."
  type        = string
}

variable "availability_domain" {
  description = "The availability domain to use."
  type        = string
}

variable "shape" {
  description = "The shape of the instance to be created."
  type        = string
  default     = "VM.Standard.E5.Flex"
}

variable "ocpus" {
  description = "The number of OCPUs to allocate."
  type        = number
  default     = 1
}

variable "memory_in_gbs" {
  description = "The amount of memory in GBs."
  type        = number
  default     = 12
}

variable "ssh_authorized_keys" {
  description = "The public key for SSH access to the instances."
  type        = string
}

variable "windows2016_image_ocid" {
  description = "The OCID of the Windows Server 2016 image."
  type        = string
}

variable "windows2019_image_ocid" {
  description = "The OCID of the Windows Server 2019 image."
  type        = string
}

variable "image_ocid" {
  description = "The OCID of the Ubuntu image for the jumpbox. Defaults to Ubuntu 22.04 in eu-frankfurt-1."
  type        = string
  default     = "ocid1.image.oc1.eu-frankfurt-1.aaaaaaaaxroekfbow3kdrdjlwao6tsxxfcb23xmqrdjtjcay2ow52eijvzqa"
}

variable "admin_password" {
  description = "Administrator password for all Apex AD Lab Windows VMs. Same as GOAD C0_WINDOWS_ADMIN_PASSWORD."
  type        = string
  sensitive   = true
}

variable "use_goad_network" {
  description = "When true, deploy Apex VMs into an existing GOAD subnet instead of creating a standalone VCN."
  type        = bool
  default     = false
}

variable "existing_subnet_id" {
  description = "OCID of the existing GOAD private subnet (192.168.56.0/24). Required when use_goad_network=true."
  type        = string
  default     = ""
}

variable "freeform_tags" {
  description = "Freeform tags for the resources"
  type        = map(string)
  default = {
    project = "enterprise-ad-lab"
    lab     = "apex-global"
  }
}

variable "defined_tags" {
  description = "Defined tags for the resources"
  type        = map(string)
  default     = {}
}
