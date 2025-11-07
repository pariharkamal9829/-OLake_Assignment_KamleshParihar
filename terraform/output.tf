############################################
# outputs.tf
############################################

output "vm_public_ip" {
  description = "Public IP of the OLake VM"
  value       = aws_instance.olake_vm.public_ip
}

output "instance_id" {
  description = "EC2 Instance ID"
  value       = aws_instance.olake_vm.id
}

output "ssh_example" {
  value       = "ssh -i <your_key.pem> ubuntu@${aws_instance.olake_vm.public_ip}"
  description = "SSH command example"
}

output "olake_url" {
  description = "Open OLake UI (path-based ingress via NodePort + socat)"
  value       = "http://${aws_instance.olake_vm.public_ip}:8000"
}