############################################
# variables.tf
############################################

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type (>=4 vCPU, >=8GB RAM)"
  type        = string
  default     = "t3.xlarge" # 4 vCPU, 16GB RAM
}

variable "key_name" {
  description = "Existing EC2 key pair name"
  type        = string
  default     = "olake-key"
}

variable "volume_size_gb" {
  description = "Root volume size (GB)"
  type        = number
  default     = 50
}

variable "allow_ssh_cidr" {
  description = "CIDR allowed to SSH (port 22). Use your IP/CIDR."
  type        = string
  default     = "0.0.0.0/0"
}
