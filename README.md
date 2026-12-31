# Splunk Validated Architecture Lab (C1/C11)

This repo provisions and configures a **cost-conscious single-site Splunk lab**. Official Splunk Validated Architecture **C1/C11** is a clustered single-site deployment: indexer clustering plus a Cluster Manager, with one or more standalone search heads. Search Head Clustering is **C3/C13**, which is a later phase.

The current working cloud lab is **SVA C1/C11 on AWS EC2**. The diagrams in `docs/architecture/` show the **best-practice SVA C1/C11 on AWS** that this lab maps toward. The next phase is the same clustered C1/C11 topology on local Docker.

## Version Roadmap

### Current Version — SVA C1/C11 (AWS EC2)

The current working lab is Splunk Validated Architecture **C1/C11** on AWS EC2: indexer clustering with a Cluster Manager, and standalone search heads. Terraform provisions the instances. Ansible configures each Splunk role.

### Next Phase — SVA C1/C11 (Docker)

The next phase is the same clustered **C1/C11** topology on the developer machine. Terraform in `terraform/docker/` starts the containers. Ansible configures indexer clustering and the other Splunk roles. Containers share a Docker bridge network and are reached by name. This phase uses local Terraform plus Ansible, with no Bastion or VPN host.

### Future Phase — SVA C3/C13 (Docker)

A later phase will implement **C3/C13**, which adds Search Head Clustering. That phase will also use Terraform to start Docker containers and Ansible to configure each Splunk instance's role.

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
| Search tier | Included (3 standalone search heads; Search Head Clustering is C3/C13) |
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

The current working lab is clustered **SVA C1/C11 on AWS EC2**, as described in the roadmap above. The next phase is clustered **C1/C11** on local Docker with Terraform and Ansible. **C3/C13** on Docker is the later Search Head Clustering phase.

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

- Search Head Clustering (SHC) + Deployer, which is the C3/C13 phase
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

## Docker lab (next phase): local SVA C1/C11

This section documents the next phase: clustered C1/C11 on the developer machine. AWS EC2 remains the current working cloud lab, and the steps above still apply to that path.

The Docker lab uses the same official C1/C11 shape:

- 1 Cluster Manager + License Manager (`splunk-cm`)
- 3 indexer peers (`idx01`, `idx02`, `idx03`) that receive on TCP `9997`
- 3 standalone search heads (`sh01`, `sh02`, `sh03`)
- Shared Docker bridge network so containers reach each other by name
- Host-published UI and management ports for the Cluster Manager and search heads

Terraform starts generic Splunk containers. Ansible assigns cluster roles. Search Head Clustering stays in the later C3/C13 phase.

### Docker prerequisites

- Docker Engine
- Terraform 1.5+
- `bash` and `python3`
- Ansible with Docker connection support (`community.docker`, plus the Python `docker` module)
- Enough CPU, memory, and disk for seven Splunk containers
- A Splunk admin password and cluster secret that you keep out of git

### Docker variables and local files

Copy the example and fill in your own values. Do not commit the filled-in file.

```bash
cp terraform/docker/terraform.tfvars.example terraform/docker/terraform.tfvars
```

Edit `terraform/docker/terraform.tfvars`:

- `splunk_admin_password`: admin password for every Splunk container. Use the same value later as `SPLUNK_ADMIN_PASSWORD`. It must be at least 8 characters.
- `splunk_image`: optional image override. The default pins `splunk/splunk:10.9.0.3`.
- `docker_host`: optional Docker daemon endpoint. The default is `unix:///var/run/docker.sock`.
- `network_name`: optional bridge network name. The default is `splunk-c1-c11`.
- `license_file_path`: optional absolute path to a license file. Leave empty to use `ansible/roles/splunk_license_manager/files/splunk.lic` when that file exists.

You can also export `TF_VAR_splunk_admin_password` instead of writing `terraform.tfvars`.

Ansible reads secrets from the environment on the developer machine:

```bash
export SPLUNK_ADMIN_PASSWORD='the-same-password-as-terraform'
export SPLUNK_SECRET='a-shared-cluster-secret'
```

See `ansible/secrets.env.example`. For the Docker lab, export those variables locally before running the playbook.

### Docker license

Place a local developer license at `ansible/roles/splunk_license_manager/files/splunk.lic` before `terraform apply` when you have one.

- Terraform mounts that file on the Cluster Manager / License Manager when it exists.
- The Ansible license manager role also copies the same file when it is present.
- If the file is absent, containers continue on the trial license and the playbook still runs.
- You can point Terraform at another file with `license_file_path`.

`splunk.lic` is gitignored and is not stored in this repository.

### D1) Provision local containers

From `terraform/docker/`:

```bash
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars with splunk_admin_password
terraform init
terraform plan
terraform apply
```

Expected outputs include:

- `network_name`
- `container_names`
- `published_ports`
- `cluster_manager_ports`
- `search_head_ui_ports`
- `search_head_management_ports`
- `indexer_receiving_port`
- `license_file_mounted`

Host-published ports with the default topology:

| Node | Container UI `8000` | Container management `8089` |
| --- | --- | --- |
| `splunk-cm` | `8000` | `8089` |
| `sh01` | `8001` | `8090` |
| `sh02` | `8002` | `8091` |
| `sh03` | `8003` | `8092` |

Indexers receive Splunk-to-Splunk traffic on TCP `9997` on the Docker network. Open the Cluster Manager UI at `http://localhost:8000` and the search heads at `http://localhost:8001`, `http://localhost:8002`, and `http://localhost:8003`.

### D2) Generate the Docker inventory

`scripts/deploy-ansible-docker.sh` reads `terraform/docker` outputs, writes `ansible/inventory.docker.ini` through `ansible/generate-inventory-docker.py`, and can optionally run the playbook from the developer machine.

```bash
chmod +x ./scripts/deploy-ansible-docker.sh
./scripts/deploy-ansible-docker.sh
```

Optional (also runs the playbook locally). Export `SPLUNK_ADMIN_PASSWORD` and `SPLUNK_SECRET` first:

```bash
export SPLUNK_ADMIN_PASSWORD='the-same-password-as-terraform'
export SPLUNK_SECRET='a-shared-cluster-secret'
RUN_PLAYBOOK=true ./scripts/deploy-ansible-docker.sh
```

What this step does:

- Reads Terraform outputs from `terraform/docker`
- Regenerates `ansible/inventory.docker.ini` with container names and the published ports above
- Uses `ansible_connection=docker`, so Ansible talks to the containers from this machine

The inventory uses these default names and ports:

```ini
[manager]
splunk-cm ansible_host=splunk-cm splunk_ui_host_port=8000 splunk_mgmt_host_port=8089

[indexers]
idx01 ansible_host=idx01 splunk_receiving_port=9997
idx02 ansible_host=idx02 splunk_receiving_port=9997
idx03 ansible_host=idx03 splunk_receiving_port=9997

[searchheads]
sh01 ansible_host=sh01 splunk_ui_host_port=8001 splunk_mgmt_host_port=8090
sh02 ansible_host=sh02 splunk_ui_host_port=8002 splunk_mgmt_host_port=8091
sh03 ansible_host=sh03 splunk_ui_host_port=8003 splunk_mgmt_host_port=8092
```

### D3) Run Ansible locally

If you did not use the optional auto-run flag, run the playbook from the developer machine:

```bash
cd ansible
export SPLUNK_ADMIN_PASSWORD='the-same-password-as-terraform'
export SPLUNK_SECRET='a-shared-cluster-secret'
ansible-playbook -i inventory.docker.ini site.yml
```

### D4) Validate the Docker cluster

Check that Ansible can reach every container:

```bash
ansible -i ansible/inventory.docker.ini splunk_cluster -m command -a "/opt/splunk/bin/splunk status"
```

Check cluster manager status:

```bash
docker exec splunk-cm /opt/splunk/bin/splunk show cluster-status -auth admin:<password>
```

Check peer registration from the manager:

```bash
docker exec splunk-cm /opt/splunk/bin/splunk list cluster-peers -auth admin:<password>
```

Confirm indexer receiving:

```bash
docker exec idx01 /opt/splunk/bin/splunk display listen
```

Open the search-head UIs and confirm they can search the indexer cluster:

- Cluster Manager: `http://localhost:8000`
- `sh01`: `http://localhost:8001`
- `sh02`: `http://localhost:8002`
- `sh03`: `http://localhost:8003`

## Leftover local Docker Compose files

`docker-compose.yml` and `docker-compose_standalone.yml` are leftover local Docker experiments. They are unused by the AWS EC2 lab and by the Terraform/Ansible Docker lab. They will be retired once that leftover Compose path is fully replaced by `terraform/docker` plus Ansible.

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
- Docker Terraform cannot read outputs:
  - Run `terraform apply` in `terraform/docker/` before `./scripts/deploy-ansible-docker.sh`
- Ansible cannot connect to Docker containers:
  - Confirm the containers are running (`docker ps`)
  - Confirm `ansible/inventory.docker.ini` was regenerated after the latest `terraform apply`
  - Confirm Ansible can use the Docker connection plugin (`community.docker`)
- Docker Ansible fails asking for `SPLUNK_ADMIN_PASSWORD` or `SPLUNK_SECRET`:
  - Export both variables on the developer machine before `ansible-playbook`
- Docker license not applied:
  - Place `ansible/roles/splunk_license_manager/files/splunk.lic` before `terraform apply`, or set `license_file_path`, then re-run the playbook

## Security Reminder

- Keep `terraform.tfvars`, `splunk.lic`, SSH keys, and shell exports out of git
- Keep `terraform/docker/terraform.tfvars` out of git as well
- Pass your own `admin_cidr`; do not open bastion SSH/VPN to the world
- Rotate the lab admin password and cluster secret for any long-lived environment
