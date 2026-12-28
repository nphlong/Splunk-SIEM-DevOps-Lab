# Architecture notes

## Best-practice reference

The current reference is the Splunk SVA C1/C11 on AWS diagram:

- High-resolution image: [splunk-sva-c1-c11-aws-style.png](architecture/splunk-sva-c1-c11-aws-style.png)
- Scalable vector: [splunk-sva-c1-c11-aws-style.svg](architecture/splunk-sva-c1-c11-aws-style.svg)
- Editable source: [splunk-sva-c1-c11-aws-style.excalidraw](architecture/splunk-sva-c1-c11-aws-style.excalidraw)

That diagram is the production-oriented target: public and private subnets, NAT, restricted admin access, clustered indexers, search heads, and optional enterprise services.

## Runnable C1 lab

This repository deploys a smaller lab that is meant to be stood up and torn down cheaply:

- One VPC with a public subnet (bastion, NAT Gateway) and a private subnet (Splunk nodes)
- Cluster Manager and License Manager on one instance
- Three indexer peers that receive on TCP `9997`
- Three search heads that search the indexer cluster
- Bastion SSH and OpenVPN limited to `admin_cidr`

## Included versus optional production add-ons

Included in the lab:

- NAT Gateway and private default route
- Indexer clustering and license manager
- Splunk-to-Splunk receiving on `9997`
- Local developer license support when `ansible/roles/splunk_license_manager/files/splunk.lic` is present

Optional production add-ons shown on the reference diagram and not deployed by this lab:

- Application Load Balancer and Network Load Balancer
- AWS WAF
- AWS Client VPN (the lab documents a bastion OpenVPN installer instead)
- SmartStore on S3
- Dedicated Deployment Server
- Heavy Forwarder / SC4S
- Dedicated Enterprise Security Search Head for C11

## Historical diagram

`Distributed_Clustered_Deployment_With_SHC_Single_Site_C3-C13.png` is the previous C3/C13 illustration. New setup instructions use the C1/C11 AWS reference.
