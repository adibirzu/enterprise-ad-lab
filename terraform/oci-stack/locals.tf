# =============================================================================
# Computed Values
# =============================================================================

locals {
  # Resolve image OCIDs: use override if provided, otherwise use dynamic lookup
  ubuntu_image_ocid      = var.ubuntu_image_ocid != "" ? var.ubuntu_image_ocid : data.oci_core_images.ubuntu_22_04.images[0].id
  windows2019_image_ocid = var.windows2019_image_ocid != "" ? var.windows2019_image_ocid : data.oci_core_images.windows_2019.images[0].id
  windows2016_image_ocid = var.windows2016_image_ocid != "" ? var.windows2016_image_ocid : data.oci_core_images.windows_2016.images[0].id

  # Windows instance definitions — Apex Global Solutions topology
  windows_instances = {
    hq-dc01 = {
      name       = "hq-dc01"
      private_ip = "192.168.56.30"
      image_ocid = local.windows2019_image_ocid
      dict_key   = "dc01"
      dns_domain = "dc01"
    }
    eu-dc01 = {
      name       = "eu-dc01"
      private_ip = "192.168.56.31"
      image_ocid = local.windows2019_image_ocid
      dict_key   = "dc02"
      dns_domain = "dc01"
    }
    eu-app01 = {
      name       = "eu-app01"
      private_ip = "192.168.56.32"
      image_ocid = local.windows2019_image_ocid
      dict_key   = "srv02"
      dns_domain = "dc02"
    }
    apac-dc01 = {
      name       = "apac-dc01"
      private_ip = "192.168.56.33"
      image_ocid = local.windows2016_image_ocid
      dict_key   = "dc03"
      dns_domain = "dc03"
    }
    apac-db01 = {
      name       = "apac-db01"
      private_ip = "192.168.56.34"
      image_ocid = local.windows2016_image_ocid
      dict_key   = "srv03"
      dns_domain = "dc03"
    }
  }

  # Playbook sequence — enterprise-ad-lab default provisioning order
  playbook_sequence_phase1 = [
    "build.yml",
    "ad-servers.yml",
    "ad-parent_domain.yml",
    "ad-child_domain.yml",
  ]

  playbook_sequence_phase2 = [
    "ad-members.yml",
    "ad-trusts.yml",
    "ad-data.yml",
    "ad-gmsa.yml",
    "ad-relations.yml",
    "adcs.yml",
    "adfs.yml",
    "ad-acl.yml",
    "servers.yml",
    "security.yml",
    "vulnerabilities.yml",
  ]
}
