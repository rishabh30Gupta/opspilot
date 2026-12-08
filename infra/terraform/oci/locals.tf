locals {
  compartment_id = var.compartment_ocid != "" ? var.compartment_ocid : var.tenancy_ocid
  shape          = "VM.Standard.A1.Flex"
  protocol_tcp   = "6"
  protocol_icmp  = "1"

  tags = {
    project    = var.project
    managed-by = "terraform"
  }
}
