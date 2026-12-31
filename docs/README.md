# Architecture notes

## Official C1/C11 definition

Splunk Validated Architecture **C1/C11** is a clustered single-site deployment: indexer clustering plus a Cluster Manager, with one or more standalone search heads. Search Head Clustering belongs to **C3/C13**, which is a later phase.

This repository follows that definition for both the current AWS EC2 lab and the next-phase local Docker lab.

## Best-practice reference

The current reference is the Splunk SVA C1/C11 on AWS diagram:

- High-resolution image: [splunk-sva-c1-c11-aws-style.png](architecture/splunk-sva-c1-c11-aws-style.png)
- Scalable vector: [splunk-sva-c1-c11-aws-style.svg](architecture/splunk-sva-c1-c11-aws-style.svg)
- Editable source: [splunk-sva-c1-c11-aws-style.excalidraw](architecture/splunk-sva-c1-c11-aws-style.excalidraw)

That diagram is the production-oriented target: public and private subnets, NAT, restricted admin access, clustered indexers, standalone search heads, and optional enterprise services.

## Runnable C1/C11 lab on AWS EC2

This repository's current working cloud lab is a smaller AWS deployment that is meant to be stood up and torn down cheaply:

- One VPC with a public subnet (bastion, NAT Gateway) and a private subnet (Splunk nodes)
- Cluster Manager and License Manager on one instance
- Three indexer peers that receive on TCP `9997`
- Three standalone search heads that search the indexer cluster
- Bastion SSH and OpenVPN limited to `admin_cidr`

Search Head Clustering is reserved for the later C3/C13 phase.

## Next phase: local Docker C1/C11

The next phase runs the same clustered C1/C11 topology on the developer machine:

- Local Terraform in `terraform/docker/` starts seven Splunk containers on a shared Docker bridge network
- Ansible configures Cluster Manager, indexer peers, and standalone search heads through `ansible/inventory.docker.ini`
- `scripts/deploy-ansible-docker.sh` reads Terraform outputs, writes the Docker inventory, and can run the playbook locally
- Containers are reached by name with `ansible_connection=docker`
- Host-published ports: Cluster Manager UI `8000` and management `8089`; search-head UIs `8001`-`8003`; search-head management ports `8090`-`8092`; indexer receiving on TCP `9997`

This Docker lab uses local Terraform plus Ansible. It has no Bastion or VPN host.

Setup, variables, license handling, and validation steps are in the root [README.md](../README.md).

`docker-compose.yml` and `docker-compose_standalone.yml` were leftover Compose experiments. Those files have been removed. The Docker lab uses local Terraform plus Ansible.

## Included versus optional production add-ons

Included in the AWS lab:

- NAT Gateway and private default route
- Indexer clustering and license manager
- Splunk-to-Splunk receiving on `9997`
- Local developer license support when `ansible/roles/splunk_license_manager/files/splunk.lic` is present

Included in the Docker lab:

- Cluster Manager and License Manager on one container
- Indexer clustering with TCP `9997` receiving
- Standalone search heads
- Local developer license support when the same `splunk.lic` file is present

Optional production add-ons shown on the reference diagram and not deployed by either lab:

- Application Load Balancer and Network Load Balancer
- AWS WAF
- AWS Client VPN (the AWS lab documents a bastion OpenVPN installer instead)
- SmartStore on S3
- Dedicated Deployment Server
- Heavy Forwarder / SC4S
- Dedicated Enterprise Security Search Head for C11
- Search Head Clustering and Deployer (C3/C13)

## Historical diagram and later SHC phase

`Distributed_Clustered_Deployment_With_SHC_Single_Site_C3-C13.png` is the C3/C13 illustration. C3/C13 is the later Search Head Clustering phase. New C1/C11 setup instructions use the AWS reference diagram and the Docker lab notes above.
