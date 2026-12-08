variable "tenancy_ocid" {
  description = "OCID of your tenancy (Profile → Tenancy)."
  type        = string
}

variable "user_ocid" {
  description = "OCID of the API user (Profile → My profile)."
  type        = string
}

variable "fingerprint" {
  description = "Fingerprint of the API signing key."
  type        = string
}

variable "private_key_path" {
  description = "Path to the API signing private key."
  type        = string
  default     = "~/.oci/oci_api_key.pem"
}

variable "region" {
  description = "OCI home region, e.g. ap-mumbai-1 or ap-hyderabad-1."
  type        = string
}

variable "compartment_ocid" {
  description = "Compartment to create resources in. Leave empty to use the tenancy (root) compartment."
  type        = string
  default     = ""
}

variable "ssh_public_key_path" {
  description = "Public key you'll use to SSH into the VM."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "allowed_admin_cidr" {
  description = "CIDR allowed to reach SSH (22) and the Kubernetes API (6443). Use your public IP with /32."
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_admin_cidr, 0))
    error_message = "allowed_admin_cidr must be a valid CIDR, e.g. 203.0.113.10/32."
  }
}

variable "project" {
  description = "Name prefix for every resource."
  type        = string
  default     = "opspilot"
}

variable "availability_domain_index" {
  description = "Which availability domain to use (0-based). Change it if you hit 'Out of capacity'."
  type        = number
  default     = 0
}

# Always Free allows up to 4 OCPUs and 24 GB RAM in total across A1 instances.
variable "instance_ocpus" {
  description = "A1.Flex OCPUs (Always Free max total: 4)."
  type        = number
  default     = 4

  validation {
    condition     = var.instance_ocpus >= 1 && var.instance_ocpus <= 4
    error_message = "Keep OCPUs between 1 and 4 to stay inside the Always Free tier."
  }
}

variable "instance_memory_gb" {
  description = "A1.Flex memory in GB (Always Free max total: 24)."
  type        = number
  default     = 24

  validation {
    condition     = var.instance_memory_gb >= 6 && var.instance_memory_gb <= 24
    error_message = "Keep memory between 6 and 24 GB to stay inside the Always Free tier."
  }
}

variable "boot_volume_gb" {
  description = "Boot volume size (Always Free includes 200 GB of block storage in total)."
  type        = number
  default     = 100
}

variable "k3s_version" {
  description = "k3s release to install. Pin it so rebuilds are reproducible."
  type        = string
  default     = "v1.31.4+k3s1"
}
