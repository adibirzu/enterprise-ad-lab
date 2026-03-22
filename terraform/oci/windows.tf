resource "oci_core_instance" "windows_instance" {
  for_each = {
    hq-dc01 = {
      name               = "hq-dc01"
      private_ip_address = "192.168.56.30"
      image_ocid         = var.windows2019_image_ocid
    }
    eu-dc01 = {
      name               = "eu-dc01"
      private_ip_address = "192.168.56.31"
      image_ocid         = var.windows2019_image_ocid
    }
    eu-app01 = {
      name               = "eu-app01"
      private_ip_address = "192.168.56.32"
      image_ocid         = var.windows2019_image_ocid
    }
    apac-dc01 = {
      name               = "apac-dc01"
      private_ip_address = "192.168.56.33"
      image_ocid         = var.windows2016_image_ocid
    }
    apac-db01 = {
      name               = "apac-db01"
      private_ip_address = "192.168.56.34"
      image_ocid         = var.windows2016_image_ocid
    }
  }

  availability_domain = var.availability_domain
  compartment_id      = var.compartment_ocid
  display_name        = each.value.name
  shape               = var.shape

  shape_config {
    ocpus         = 2
    memory_in_gbs = 32
  }

  source_details {
    source_id   = each.value.image_ocid
    source_type = "image"
  }

  create_vnic_details {
    assign_ipv6ip             = false
    assign_private_dns_record = true
    assign_public_ip          = false
    subnet_id                 = local.private_subnet_id
    hostname_label            = each.value.name
    private_ip                = each.value.private_ip_address
  }

  metadata = {
    user_data      = base64encode(templatefile("${path.module}/windows_cloud_init.ps1", { admin_password = var.admin_password }))
    admin_password = var.admin_password
  }

  freeform_tags = var.freeform_tags

  agent_config {
    is_management_disabled = false
    is_monitoring_disabled = false
    plugins_config {
      desired_state = "ENABLED"
      name          = "Management Agent"
    }
    plugins_config {
      desired_state = "ENABLED"
      name          = "Custom Logs Monitoring"
    }
    plugins_config {
      desired_state = "ENABLED"
      name          = "Vulnerability Scanning"
    }
    plugins_config {
      desired_state = "ENABLED"
      name          = "Compute Instance Run Command"
    }
    plugins_config {
      desired_state = "ENABLED"
      name          = "Compute Instance Monitoring"
    }
  }
}
