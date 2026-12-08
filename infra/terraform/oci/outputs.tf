output "public_ip" {
  description = "Public IP of the k3s VM."
  value       = oci_core_instance.k3s.public_ip
}

output "ssh_command" {
  description = "SSH into the VM."
  value       = "ssh ubuntu@${oci_core_instance.k3s.public_ip}"
}

output "k3s_ready_check" {
  description = "Run this until it prints 'Ready' (first boot takes 3-5 minutes)."
  value       = "ssh ubuntu@${oci_core_instance.k3s.public_ip} 'sudo k3s kubectl get nodes'"
}
