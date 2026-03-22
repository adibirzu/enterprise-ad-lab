locals {
  service_gateway_display_name = var.label_prefix == "none" ? var.service_gateway_display_name : "${var.label_prefix}-${var.service_gateway_display_name}"

  # When reusing GOAD network, use the existing subnet; otherwise use the newly created one
  private_subnet_id = var.use_goad_network ? var.existing_subnet_id : oci_core_subnet.private_subnet[0].id
}

#######################
# Virtual Cloud Network (VCN) — skipped when reusing GOAD
#######################

resource "oci_core_vcn" "generated_oci_core_vcn" {
  count          = var.use_goad_network ? 0 : 1
  cidr_block     = "192.168.0.0/16"
  compartment_id = var.compartment_ocid
  display_name   = "apex-ad-lab-vcn"
  dns_label      = "apexvcn"
}

#######################
# Subnets — skipped when reusing GOAD
#######################

resource "oci_core_subnet" "public_subnet" {
  count          = var.use_goad_network ? 0 : 1
  cidr_block     = "192.168.57.0/24"
  compartment_id = var.compartment_ocid
  display_name   = "public-subnet"
  dns_label      = "publicsubnet"
  vcn_id         = oci_core_vcn.generated_oci_core_vcn[0].id
  route_table_id = oci_core_route_table.public_route_table[0].id
}

resource "oci_core_subnet" "private_subnet" {
  count                      = var.use_goad_network ? 0 : 1
  cidr_block                 = "192.168.56.0/24"
  compartment_id             = var.compartment_ocid
  display_name               = "private-subnet"
  dns_label                  = "privatesubnet"
  vcn_id                     = oci_core_vcn.generated_oci_core_vcn[0].id
  route_table_id             = oci_core_route_table.private_route_table[0].id
  prohibit_internet_ingress  = true
  prohibit_public_ip_on_vnic = true
  security_list_ids          = [oci_core_security_list.winrm_rdp_security_list[0].id]
}

#######################
# Gateways — skipped when reusing GOAD
#######################

resource "oci_core_internet_gateway" "generated_oci_core_internet_gateway" {
  count          = var.use_goad_network ? 0 : 1
  compartment_id = var.compartment_ocid
  display_name   = "Internet Gateway apex-ad-lab-vcn"
  enabled        = true
  vcn_id         = oci_core_vcn.generated_oci_core_vcn[0].id
}

resource "oci_core_nat_gateway" "generated_oci_core_nat_gateway" {
  count          = var.use_goad_network ? 0 : 1
  compartment_id = var.compartment_ocid
  display_name   = "NAT Gateway apex-ad-lab-vcn"
  vcn_id         = oci_core_vcn.generated_oci_core_vcn[0].id
}

#######################
# Service Gateway (SGW) — skipped when reusing GOAD
#######################

data "oci_core_services" "all_oci_services" {
  filter {
    name   = "name"
    values = ["All .* Services In Oracle Services Network"]
    regex  = true
  }
  count = var.use_goad_network ? 0 : (var.create_service_gateway == true ? 1 : 0)
}

resource "oci_core_service_gateway" "service_gateway" {
  compartment_id = var.compartment_ocid
  display_name   = local.service_gateway_display_name
  freeform_tags  = var.freeform_tags
  defined_tags   = var.defined_tags

  services {
    service_id = lookup(data.oci_core_services.all_oci_services[0].services[0], "id")
  }

  vcn_id = oci_core_vcn.generated_oci_core_vcn[0].id

  lifecycle {
    ignore_changes = [defined_tags, freeform_tags]
  }

  count = var.use_goad_network ? 0 : (var.create_service_gateway == true ? 1 : 0)
}

resource "oci_core_route_table" "service_gw" {
  compartment_id = var.compartment_ocid
  display_name   = local.service_gateway_display_name
  freeform_tags  = var.freeform_tags
  defined_tags   = var.defined_tags

  dynamic "route_rules" {
    for_each = var.create_service_gateway == true ? [1] : []
    content {
      destination       = lookup(data.oci_core_services.all_oci_services[0].services[0], "cidr_block")
      destination_type  = "SERVICE_CIDR_BLOCK"
      network_entity_id = oci_core_service_gateway.service_gateway[0].id
      description       = "All Services in region to Service Gateway"
    }
  }

  vcn_id = oci_core_vcn.generated_oci_core_vcn[0].id

  lifecycle {
    ignore_changes = [defined_tags, freeform_tags]
  }

  count = var.use_goad_network ? 0 : (var.create_service_gateway == true ? 1 : 0)
}

#######################
# Route Tables — skipped when reusing GOAD
#######################

resource "oci_core_route_table" "public_route_table" {
  count          = var.use_goad_network ? 0 : 1
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.generated_oci_core_vcn[0].id
  display_name   = "public-route-table"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.generated_oci_core_internet_gateway[0].id
  }
}

resource "oci_core_route_table" "private_route_table" {
  count          = var.use_goad_network ? 0 : 1
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.generated_oci_core_vcn[0].id
  display_name   = "private-route-table"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_nat_gateway.generated_oci_core_nat_gateway[0].id
  }
}

#######################
# DHCP Options — skipped when reusing GOAD
#######################

resource "oci_core_default_dhcp_options" "default_dhcp_options" {
  count                      = var.use_goad_network ? 0 : 1
  manage_default_resource_id = oci_core_vcn.generated_oci_core_vcn[0].default_dhcp_options_id

  options {
    type               = "DomainNameServer"
    server_type        = "CustomDnsServer"
    custom_dns_servers = ["192.168.56.30", "8.8.8.8"]
  }

  options {
    type                = "SearchDomain"
    search_domain_names = ["apex.corp"]
  }
}

#######################
# Security List — skipped when reusing GOAD (GOAD subnet already allows 192.168.0.0/16)
#######################

resource "oci_core_security_list" "winrm_rdp_security_list" {
  count          = var.use_goad_network ? 0 : 1
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.generated_oci_core_vcn[0].id
  display_name   = "apex-ad-lab-security-list"

  egress_security_rules {
    protocol    = "all"
    destination = "0.0.0.0/0"
    stateless   = false
  }

  ingress_security_rules {
    protocol  = "all"
    source    = "192.168.0.0/16"
    stateless = false
  }
}
