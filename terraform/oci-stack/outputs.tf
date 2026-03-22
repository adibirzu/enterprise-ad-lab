# =============================================================================
# Outputs — Post-deployment information
# =============================================================================

output "jumpbox_public_ip" {
  description = "Public IP of the jumpbox instance."
  value       = oci_core_instance.jumpbox.public_ip
}

output "jumpbox_ssh_command" {
  description = "SSH command to connect to the jumpbox."
  value       = "ssh ubuntu@${oci_core_instance.jumpbox.public_ip}"
}

output "provision_log_command" {
  description = "Command to tail the provisioning log on the jumpbox."
  value       = "ssh ubuntu@${oci_core_instance.jumpbox.public_ip} 'tail -f /var/log/apex-provision.log'"
}

output "windows_instances" {
  description = "Map of Windows instance names to their private IPs."
  value = join("\n", [
    for k, v in oci_core_instance.windows : "${v.display_name} = ${v.private_ip}"
  ])
}

output "windows_ansible_password" {
  description = "The password configured on all Windows instances for the 'ansible' user."
  value       = var.windows_password
  sensitive   = true
}

output "domain_info" {
  description = "Domain architecture summary."
  value       = "apex.corp (Forest Root) | eu.apex.corp (Child) | apexasia.com (External Trust)"
}

output "user_count" {
  description = "Total number of users provisioned."
  value       = "210+ users across 3 domains (apex.corp: 80, eu.apex.corp: 70, apexasia.com: 60)"
}
