
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  backend "local" {} # keep local state per assignment
}

provider "aws" {
  region = var.aws_region
}

############################################
# Data lookups (default VPC + Ubuntu 22.04)
############################################

data "aws_region" "current" {}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default_vpc_subnets" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_ami" "ubuntu_2204" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

############################################
# Security Group (22 SSH, 8000 OLake UI)
############################################

resource "aws_security_group" "olake_sg" {
  name        = "olake-minikube-sg"
  description = "Allow SSH (22) and OLake UI (8000)"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allow_ssh_cidr]
  }

  ingress {
    description = "OLake UI"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All egress"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Project = "OLake"
    Module  = "minikube"
  }
}

############################################
# Cloud-init (Option B)
# - Install Docker, kubectl, minikube, helm
# - Start Minikube as 'ubuntu' (NOT root)
# - Enable ingress + storage-provisioner (+ default SC)
# - Helm install OLake
# - Create Ingress (path-based, no host)
# - Expose ingress-nginx via NodePort (HTTP port 80 -> nodePort)
# - Run 'socat' systemd service: VM:8000 -> MinikubeIP:NodePort
############################################

locals {
  cloud_init = <<-CLOUDCFG
    #cloud-config
    package_update: true
    package_upgrade: true

    packages:
      - ca-certificates
      - curl
      - gnupg
      - lsb-release
      - conntrack
      - socat
      - git
      - net-tools
      - jq

    write_files:
      - path: /usr/local/bin/olake_bootstrap.sh
        owner: root:root
        permissions: "0755"
        content: |
          #!/usr/bin/env bash
          set -euo pipefail

          echo "[1/9] Install Docker"
          install -m 0755 -d /etc/apt/keyrings
          curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
          chmod a+r /etc/apt/keyrings/docker.gpg
          echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" > /etc/apt/sources.list.d/docker.list
          apt-get update -y
          apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
          systemctl enable --now docker
          usermod -aG docker ubuntu || true

          echo "[2/9] Install kubectl"
          curl -fsSLo /usr/share/keyrings/kubernetes-archive-keyring.gpg https://packages.cloud.google.com/apt/doc/apt-key.gpg
          echo "deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://apt.kubernetes.io/ kubernetes-xenial main" > /etc/apt/sources.list.d/kubernetes.list
          apt-get update -y
          apt-get install -y kubectl

          echo "[3/9] Install minikube"
          curl -fsSL https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64 -o /usr/local/bin/minikube
          chmod +x /usr/local/bin/minikube

          echo "[4/9] Install helm"
          curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

          echo "[5/9] Start minikube as ubuntu"
          su - ubuntu -c "minikube delete || true"
          su - ubuntu -c "minikube start --cpus=3 --memory=6144 --driver=docker"

          echo "[6/9] Enable addons + default StorageClass"
          su - ubuntu -c "minikube addons enable ingress"
          su - ubuntu -c "minikube addons enable storage-provisioner"
          # Ensure a default storage class exists
          if ! su - ubuntu -c "kubectl get sc | grep -q '(default)'"; then
            su - ubuntu -c "minikube addons enable default-storageclass || true"
            su - ubuntu -c "kubectl get sc standard >/dev/null 2>&1 && kubectl annotate sc standard storageclass.kubernetes.io/is-default-class='true' --overwrite"
          fi

          echo "[7/9] Helm install OLake"
          su - ubuntu -c "kubectl create namespace olake --dry-run=client -o yaml | kubectl apply -f -"
          su - ubuntu -c "helm repo add olake https://datazip-inc.github.io/olake-helm"
          su - ubuntu -c "helm repo update"
          # Write values for path-based ingress (chart v0.0.5 doesn't create ingress reliably -> we create it below)
          cat >/home/ubuntu/olake-values.yaml <<'VALS'
          service:
            port: 8000
          # Add more chart values if needed (resources, persistence, etc.)
          VALS
          chown ubuntu:ubuntu /home/ubuntu/olake-values.yaml

          su - ubuntu -c "helm upgrade --install olake olake/olake -n olake -f /home/ubuntu/olake-values.yaml"

          echo "[8/9] Create path-based Ingress (no host) targeting olake-ui:8000"
          cat >/root/olake-ingress.yaml <<'EOFY'
          apiVersion: networking.k8s.io/v1
          kind: Ingress
          metadata:
            name: olake-ui
            namespace: olake
            annotations:
              kubernetes.io/ingress.class: nginx
              nginx.ingress.kubernetes.io/rewrite-target: /
          spec:
            rules:
            - http:
                paths:
                - path: /
                  pathType: Prefix
                  backend:
                    service:
                      name: olake-ui
                      port:
                        number: 8000
          EOFY
          su - ubuntu -c "kubectl apply -f /root/olake-ingress.yaml"

          echo "[wait] ingress controller + OLake ready"
          su - ubuntu -c "kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller --timeout=300s || true"
          su - ubuntu -c "kubectl -n olake wait --for=condition=available --timeout=600s deploy --all || true"

          echo "[Expose] Set Ingress service (HTTP 80) to NodePort & discover nodePort"
          su - ubuntu -c "kubectl -n ingress-nginx patch svc ingress-nginx-controller -p '{\"spec\": {\"type\": \"NodePort\"}}' || true"
          NODE_PORT=$(su - ubuntu -c "kubectl -n ingress-nginx get svc ingress-nginx-controller -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}'")
          echo "Ingress NodePort on :$NODE_PORT"

          echo "[9/9] Create systemd service: socat 0.0.0.0:8000 -> MinikubeIP:\$${NODE_PORT}"
          MINI_IP=$(su - ubuntu -c "minikube ip")
          cat >/etc/systemd/system/olake-8000-proxy.service <<EOS
          [Unit]
          Description=OLake 8000 TCP proxy to Minikube Ingress NodePort
          After=network-online.target docker.service
          Wants=network-online.target

          [Service]
          ExecStart=/usr/bin/socat TCP-LISTEN:8000,fork,reuseaddr TCP:\$${MINI_IP}:\$${NODE_PORT}
          Restart=always
          RestartSec=2
          User=root

          [Install]
          WantedBy=multi-user.target
          EOS

          systemctl daemon-reload
          systemctl enable --now olake-8000-proxy.service

          PUBIP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)
          echo "================================================================"
          echo "Open OLake:  http://$${PUBIP}:8000"
          echo "Login       : admin / password"
          echo "================================================================"
          touch /root/OLAKE_READY

    runcmd:
      - [ bash, -c, "/usr/local/bin/olake_bootstrap.sh > /root/olake_bootstrap.log 2>&1" ]
  CLOUDCFG
}

############################################
# EC2 Instance
############################################

resource "aws_instance" "olake_vm" {
  ami                    = data.aws_ami.ubuntu_2204.id
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnets.default_vpc_subnets.ids[0]
  vpc_security_group_ids = [aws_security_group.olake_sg.id]
  key_name               = var.key_name

  associate_public_ip_address = true

  root_block_device {
    volume_size = var.volume_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = local.cloud_init

  tags = {
    Name    = "olake-minikube-vm"
    Project = "OLake"
    Owner   = "DevOps-Assignment"
  }

  lifecycle {
    ignore_changes = [user_data] # allow editing script without forced replacement
  }
}
