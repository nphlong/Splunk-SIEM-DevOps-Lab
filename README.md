# Splunk Validated Architecture Lab (C1, with C1/C11 AWS reference)

This repo provisions and configures a **cost-conscious single-site Splunk lab on AWS**. The diagrams in `docs/architecture/` show the **best-practice Splunk Validated Architecture (SVA) C1/C11 on AWS** that this lab maps toward.

## Version Roadmap

### Current Version — SVA C1/C11 (AWS EC2)

The current version of this lab focuses on Splunk Validated Architecture **C1/C11**: a single-site, non-clustered deployment on AWS EC2, provisioned with Terraform and configured with Ansible.

### Next Phase — SVA C1/C11 (Docker)

The next phase is a containerized version of **C1/C11**. Terraform will spin up Docker containers, and Ansible will configure each Splunk instance's role. This phase excludes the Bastion/VPN host: Docker networking differs from AWS VPC networking, and routing all traffic strictly through a VPN-only bastion container adds unnecessary complexity for a local Docker lab.

### Future Phase — SVA C3/C13 (Docker)

A later phase will implement **C3/C13** using Terraform to spin up Docker containers and Ansible to configure each Splunk instance's role.

## Architecture

### Best-practice SVA C1/C11 on AWS

![Splunk SVA C1/C11 on AWS best-practice reference architecture](docs/architecture/splunk-sva-c1-c11-aws-style.png)

Editable sources:

- [SVG diagram](docs/architecture/splunk-sva-c1-c11-aws-style.svg)
- [Excalidraw source](docs/architecture/splunk-sva-c1-c11-aws-style.excalidraw)
- [Architecture notes](docs/README.md)

### How the runnable C1 lab maps to that reference

| Best-practice C1/C11 component | In this lab |
| --- | --- |
| VPC, public + private subnets, IGW, NAT Gateway | Included |
| Bastion in the public subnet | Included (also the Ansible controller) |
| Cluster Manager + License Manager | Included on one node |
| Indexer cluster peers with TCP `9997` receiving | Included (3 indexers) |
| Search tier | Included (3 search heads; SHC is not enabled yet) |
| Admin access restricted by CIDR | Included via `admin_cidr` |
| Application / Network Load Balancer | Optional production add-on |
| AWS WAF | Optional production add-on |
| AWS Client VPN | Optional; lab uses a bastion OpenVPN installer instead |
| SmartStore / S3 | Optional production add-on |
| Dedicated Deployment Server | Optional production add-on |
| Heavy Forwarder / SC4S | Optional production add-on; indexers listen on `9997` so a forwarder can be added later |
| Dedicated ES Search Head (C11) | Optional production add-on |

The previous C3/C13 single-site diagram remains at `docs/Distributed_Clustered_Deployment_With_SHC_Single_Site_C3-C13.png` for historical reference.

## Phase Plan

The current working lab is **SVA C1/C11 on AWS EC2**, as described in the roadmap above. The next phase is containerized **C1/C11** on Docker, and **C3/C13** on Docker is the future phase after that.

### Phase 1 (Current State — Working)

Phase 1 brings up a stable distributed deployment with Indexer Clustering and a Search tier connected to the cluster manager.

- 1 Bastion/Controller (public subnet)
- 1 Cluster Manager + License Manager (node 6)
- 3 Indexers (nodes 3-5), receiving on TCP `9997`
- 3 Search Heads (nodes 0-2)
- NAT Gateway so private Splunk nodes can reach the internet for packages and updates

Provisioning is done with Terraform from your local machine.  
Configuration is done with Ansible from the Bastion host.

**Deployed capabilities in Phase 1**

- Cluster Manager (Indexer Cluster)
- License Manager (applies a local `files/splunk.lic` when present)
- Indexer peers joined to the Cluster Manager
- Indexer Splunk-to-Splunk receiving on `9997`
- Search Heads configured to use the indexer cluster for search

**Not yet implemented (planned later)**

- Search Head Clustering (SHC) + Deployer
- Monitoring Console (MC)
- Deployment Server (DS)
- Heavy Forwarder / SC4S ingest tier
- Dedicated ES Search Head (C11)

## Prerequisites

- AWS credentials configured for Terraform
- Terraform 1.5+
- OpenSSH client (`ssh`, `scp`)
- For Windows flow: PowerShell
- For Unix flow: `bash`, `python3`
- Your public IP (or trusted CIDR) for `admin_cidr`
- A Splunk admin password and cluster secret that you keep out of git

## Required variables and local files

Copy the examples and fill in your own values. Do not commit the filled-in files.

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Edit `terraform/terraform.tfvars`:

- `admin_cidr`: your public IP as `x.x.x.x/32`, or another trusted CIDR. Bastion SSH (`22`) and OpenVPN (`1194`) accept traffic only from this CIDR.
- `splunk_admin_password`: admin password for every Splunk instance. Use the same value later as `SPLUNK_ADMIN_PASSWORD`.
- `splunk_ami_id`: optional Marketplace AMI override.

Ansible reads secrets from the environment on the control host (the bastion):

```bash
export SPLUNK_ADMIN_PASSWORD='the-same-password-as-terraform'
export SPLUNK_SECRET='a-shared-cluster-secret'
```

See `ansible/secrets.env.example`.

### Local developer license

`splunk.lic` is a **local developer license**. It is gitignored and is not stored in this repository.

- Example placeholder: `ansible/roles/splunk_license_manager/files/splunk.lic.example`
- Drop your real license at: `ansible/roles/splunk_license_manager/files/splunk.lic`
- If that file is absent, the license manager role skips install with a clear message and the playbook continues. Fresh clones therefore do not fail.
- If the file is present, the role copies it to the manager automatically.
- Place the license **before** running the deploy script so it is copied to the bastion with the rest of `ansible/`.

`shared_keys/license.lic.example` is a second placeholder for documentation; the Ansible role reads `files/splunk.lic`.

## 1) Provision Infrastructure

From `terraform/`:

```bash
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars with admin_cidr and splunk_admin_password
terraform init
terraform plan
terraform apply
```

Expected outputs include:

- `bastion_public_ip`
- `all_splunk_private_ips`
- `manager_private_ip`
- `searchhead_private_ips`
- `indexer_private_ips`

Private-subnet Splunk nodes reach the internet through the NAT Gateway in the public subnet. Splunk AMI user-data sets the admin password from the real AMI default (`SPLUNK-<instance-id>`, with a `changeme` fallback) using IMDSv2.

## 2) Push Ansible to Bastion and Build Inventory

The deploy scripts live under `scripts/` and resolve the repository root from their own location, so you can invoke them from the repo root or from `scripts/`.

### Windows

```powershell
.\scripts\deploy-ansible-to-bastion.ps1
```

Optional (also runs playbook on bastion). Export `SPLUNK_ADMIN_PASSWORD` and `SPLUNK_SECRET` first:

```powershell
$env:SPLUNK_ADMIN_PASSWORD = "the-same-password-as-terraform"
$env:SPLUNK_SECRET = "a-shared-cluster-secret"
.\scripts\deploy-ansible-to-bastion.ps1 -RunPlaybook
```

### Unix/macOS/Linux

```bash
chmod +x ./scripts/deploy-ansible-to-bastion.sh
./scripts/deploy-ansible-to-bastion.sh
```

Optional (also runs playbook on bastion):

```bash
export SPLUNK_ADMIN_PASSWORD='the-same-password-as-terraform'
export SPLUNK_SECRET='a-shared-cluster-secret'
RUN_PLAYBOOK=true ./scripts/deploy-ansible-to-bastion.sh
```

What this step does:

- Reads Terraform outputs
- Regenerates `ansible/inventory.ini` with live private IPs
- Copies `ansible/` to `/home/ec2-user/ansible` on bastion, including `files/splunk.lic` when you placed it locally

## 3) Run Ansible From Bastion

If you did not use the optional auto-run flag, SSH to bastion and run:

```bash
cd /home/ec2-user/ansible
export SPLUNK_ADMIN_PASSWORD='the-same-password-as-terraform'
export SPLUNK_SECRET='a-shared-cluster-secret'
ansible-playbook -i inventory.ini site.yml
```

## 4) Validate Cluster Health

On bastion, validate services:

```bash
ansible -i /home/ec2-user/ansible/inventory.ini splunk_cluster -m shell -a "sudo /opt/splunk/bin/splunk status"
```

Check cluster manager status:

```bash
ssh -i ~/.ssh/id_rsa ec2-user@<manager_private_ip> "sudo /opt/splunk/bin/splunk show cluster-status -auth admin:<password>"
```

Check peer registration from manager:

```bash
ssh -i ~/.ssh/id_rsa ec2-user@<manager_private_ip> "sudo /opt/splunk/bin/splunk list cluster-peers -auth admin:<password>"
```

Confirm indexer receiving:

```bash
ssh -i ~/.ssh/id_rsa ec2-user@<indexer_private_ip> "sudo /opt/splunk/bin/splunk display listen"
```

## 5) OpenVPN Note

The OpenVPN installer is downloaded during bastion bootstrap from a **pinned commit** of [angristan/openvpn-install](https://github.com/angristan/openvpn-install) and checked with SHA-256. It is not auto-executed, because the upstream script prompts for input and can hang cloud-init.

Bastion SSH and OpenVPN are reachable only from `admin_cidr`.

Run manually on bastion when ready.

Install the server:

```bash
cd /home/ec2-user
sudo ./openvpn-install.sh install
```

Create a client profile:

```bash
sudo ./openvpn-install.sh client add splunk-lab
```

## Unused local Docker files

`docker-compose.yml` and `docker-compose_standalone.yml` are leftover local Docker experiments. They are not used by the Terraform/Ansible AWS lab path.

## Troubleshooting

- `ssh` permission errors on Windows private key:
  - Re-run `.\scripts\deploy-ansible-to-bastion.ps1` (it enforces key ACLs via `icacls`).
- Terraform asks for `admin_cidr` or `splunk_admin_password`:
  - Copy `terraform/terraform.tfvars.example` to `terraform/terraform.tfvars` and set both values.
- Terraform fails with Splunk AMI lookup returning no results:
  - Confirm your AWS account is subscribed to the Splunk Marketplace AMI in `us-east-1`.
  - Use manual override in `terraform.tfvars`:
  - `splunk_ami_id = "ami-xxxxxxxxxxxxxxxxx"`
  - You can then run `terraform plan`/`apply` without marketplace name lookup dependency.
- Ansible cannot connect to private nodes:
  - Confirm bastion has `/home/ec2-user/.ssh/id_rsa`
  - Confirm SG rules permit private subnet traffic
  - Confirm inventory was regenerated after latest `terraform apply`
  - Confirm the private route table sends `0.0.0.0/0` to the NAT Gateway
- Ansible fails asking for `SPLUNK_ADMIN_PASSWORD` or `SPLUNK_SECRET`:
  - Export both variables on the bastion before `ansible-playbook`.
- Splunk API/auth failures:
  - Ensure `splunk_admin_password` in Terraform and `SPLUNK_ADMIN_PASSWORD` in Ansible match
  - Ensure `SPLUNK_SECRET` is set and consistent for the playbook run
  - Splunk 7.2.5+ AMIs start with `SPLUNK-<instance-id>`; user-data and `splunk_common` both handle that default
- License role skipped:
  - Place your developer license at `ansible/roles/splunk_license_manager/files/splunk.lic` and re-copy Ansible to the bastion

## Security Reminder

- Keep `terraform.tfvars`, `splunk.lic`, SSH keys, and shell exports out of git
- Pass your own `admin_cidr`; do not open bastion SSH/VPN to the world
- Rotate the lab admin password and cluster secret for any long-lived environment
