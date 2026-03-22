output "jumpbox_public_ip" {
  value = var.use_goad_network ? "" : oci_core_instance.jumpbox[0].public_ip
}

output "windows_instance_opc_passwords" {
  value     = { for k, v in oci_core_instance.windows_instance : k => v.metadata.admin_password }
  sensitive = true
}

output "windows_instance_ids" {
  value = { for k, v in oci_core_instance.windows_instance : k => v.id }
}

output "use_goad_network" {
  value = var.use_goad_network
}
