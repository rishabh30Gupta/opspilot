resource "oci_core_vcn" "main" {
  compartment_id = local.compartment_id
  cidr_blocks    = ["10.10.0.0/16"]
  display_name   = "${var.project}-vcn"
  dns_label      = var.project
  freeform_tags  = local.tags
}

resource "oci_core_internet_gateway" "main" {
  compartment_id = local.compartment_id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "${var.project}-igw"
  enabled        = true
  freeform_tags  = local.tags
}

resource "oci_core_route_table" "public" {
  compartment_id = local.compartment_id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "${var.project}-public-rt"
  freeform_tags  = local.tags

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.main.id
  }
}

resource "oci_core_security_list" "public" {
  compartment_id = local.compartment_id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "${var.project}-public-sl"
  freeform_tags  = local.tags

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  # SSH — admin only
  ingress_security_rules {
    protocol    = local.protocol_tcp
    source      = var.allowed_admin_cidr
    description = "SSH from admin"
    tcp_options {
      min = 22
      max = 22
    }
  }

  # Kubernetes API — admin only
  ingress_security_rules {
    protocol    = local.protocol_tcp
    source      = var.allowed_admin_cidr
    description = "k3s API from admin"
    tcp_options {
      min = 6443
      max = 6443
    }
  }

  # HTTP/HTTPS for the ingress controller (Traefik ships with k3s)
  dynamic "ingress_security_rules" {
    for_each = [80, 443]
    content {
      protocol    = local.protocol_tcp
      source      = "0.0.0.0/0"
      description = "Public web traffic on ${ingress_security_rules.value}"
      tcp_options {
        min = ingress_security_rules.value
        max = ingress_security_rules.value
      }
    }
  }

  # ICMP path-MTU discovery
  ingress_security_rules {
    protocol = local.protocol_icmp
    source   = "0.0.0.0/0"
    icmp_options {
      type = 3
      code = 4
    }
  }
}

resource "oci_core_subnet" "public" {
  compartment_id             = local.compartment_id
  vcn_id                     = oci_core_vcn.main.id
  cidr_block                 = "10.10.1.0/24"
  display_name               = "${var.project}-public-subnet"
  dns_label                  = "public"
  route_table_id             = oci_core_route_table.public.id
  security_list_ids          = [oci_core_security_list.public.id]
  prohibit_public_ip_on_vnic = false
  freeform_tags              = local.tags
}
