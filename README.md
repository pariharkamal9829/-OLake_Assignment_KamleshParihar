# 🚀 OLake Deployment on Minikube using Terraform (AWS + Cloud-Init)

This project demonstrates end-to-end Infrastructure as Code (IaC) deployment of **OLake** on **Minikube** using **Terraform**, with fully automated provisioning, installation, and application deployment.

It meets all assignment requirements including IaC best practices, Kubernetes deployment, Helm usage, documentation, and cleanup steps.

---

## 📚 Table of Contents

- [Project Overview](#-project-overview)
- [Architecture](#-architecture)
- [Prerequisites](#-prerequisites)
- [Repository Structure](#-repository-structure)
- [Setup Instructions](#-setup-instructions)
- [Accessing the OLake UI](#-accessing-the-olake-ui)
- [Verification & Required Screenshots](#-verification--required-screenshots)
- [Cleanup Instructions](#-cleanup-instructions)
- [Security Notes](#-security-notes)
- [Troubleshooting](#-troubleshooting)

---

## 🧾 Project Overview

This project provisions a cloud VM using Terraform, installs Minikube via **cloud-init (Option B)**, deploys OLake using Helm, configures Ingress with **path-based routing**, and exposes OLake UI on:

http://<VM_PUBLIC_IP>:8000


### ✅ Key Deliverables Completed

| Requirement | Status |
|------------|--------|
| Terraform VM Provisioning | ✅ |
| Minikube Automated Installation via Cloud-Init | ✅ |
| OLake Deployment via Helm Provider | ✅ |
| Ingress Configured for External Access | ✅ |
| UI Accessible via `<IP>:8000` | ✅ |
| Fully Automated, No Manual Steps Needed | ✅ |

---

## 🏗️ Architecture

| Component | Technology |
|-----------|------------|
| Cloud Provider | AWS |
| IaC | Terraform |
| OS | Ubuntu 22.04 |
| Kubernetes | Minikube (Docker Driver) |
| Deployment | Helm |
| Access | Ingress + NodePort + Socat Proxy |

---

## 🔧 Prerequisites

Install the following tools **locally**:

| Tool | Version |
|-------|----------|
| Terraform | ≥ 1.6.0 |
| AWS CLI | ≥ 2.x |
| SSH Client | Any (OpenSSH recommended) |

### AWS Requirements

- AWS Account
- One EC2 Key Pair in selected region
- IAM permissions for EC2, VPC, Security Groups

---

## 📂 Repository Structure



OLake_Assignment_YourName/
├── terraform/
│ ├── main.tf
│ ├── variables.tf
│ ├── outputs.tf
│ ├── terraform.tfvars.example
├── values.yaml
├── screenshots/
│ ├── 01-terraform-apply.png
│ ├── 02-olake-login.png
│ ├── 03-olake-dashboard.png
│ ├── 04-kubectl-pods.png
│ └── 05-terraform-destroy.png
└── README.md


---

## ⚙️ Setup Instructions

### 1️⃣ Clone the Repository

```bash
git clone https://github.com/<your-username>/OLake_Assignment.git
cd OLake_Assignment/terraform

2️⃣ Update Variables

Create and update terraform.tfvars:

aws_region      = "us-east-1"
key_name        = "your-keypair-name"

3️⃣ Initialize Terraform
terraform init

4️⃣ Validate & Apply
terraform plan
terraform apply -auto-approve


⏳ Wait 5–7 minutes for cloud-init automation to complete inside the VM.

🌐 Accessing the OLake UI

After successful deployment, open:

http://<VM_PUBLIC_IP>:8000

Default Login Credentials
Field	Value
Username	admin
Password	password
🔍 Verification & Required Screenshots

Capture and add the below screenshots in /screenshots folder:

#	File	What to Capture
01	01-terraform-apply.png	Successful terraform apply
02	02-olake-login.png	OLake login screen
03	03-olake-dashboard.png	Dashboard after login
04	04-kubectl-pods.png	kubectl get pods -A output
05	05-terraform-destroy.png	Successful terraform destroy

SSH Commands (if needed):

ssh -i <your-key.pem> ubuntu@<VM_PUBLIC_IP>
kubectl get pods -A
kubectl -n olake get ingress,svc

🧹 Cleanup Instructions

Destroy resources to avoid AWS charges:

terraform destroy -auto-approve

🔐 Security Notes

❌ Do NOT include in your submission:

AWS Access Keys

.tfstate or .tfstate.backup

Private Keys (.pem files)

✅ You may include:

.tf files

README.md

values.yaml

Screenshots


🛠️ Troubleshooting
Issue	Fix
UI not opening	Wait 2–3 more minutes — cloud-init may still be running
Pods not running	Run: kubectl get pods -A
Ingress not resolving	Restart ingress: kubectl -n ingress-nginx rollout restart deploy ingress-nginx-controller
Port 8000 unreachable	Ensure Security Group allows inbound 8000