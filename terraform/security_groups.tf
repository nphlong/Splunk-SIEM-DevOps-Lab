# Bastion SSH and OpenVPN are limited to admin_cidr (your public IP or office CIDR).
resource "aws_security_group" "vpn_sg" {
  name        = "splunk-bastion-sg"
  description = "Bastion SSH and OpenVPN from admin_cidr only"
  vpc_id      = aws_vpc.splunk_vpc.id

  ingress {
    description = "SSH from admin CIDR"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "OpenVPN from admin CIDR"
    from_port   = 1194
    to_port     = 1194
    protocol    = "udp"
    cidr_blocks = [var.admin_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "splunk-bastion-sg" }
}

# Shared internal SG for Splunk cluster traffic inside the VPC.
# The lab uses one internal group; production SVA designs split sg-cm, sg-idx, sg-sh, and sg-hf.
resource "aws_security_group" "splunk_internal" {
  name        = "splunk-internal-sg"
  description = "Splunk node-to-node traffic inside the lab VPC"
  vpc_id      = aws_vpc.splunk_vpc.id

  ingress {
    description = "All VPC-internal traffic for cluster, management, and UI ports"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.splunk_vpc.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "splunk-internal-sg" }
}

# Explicit indexer receiving port for Splunk-to-Splunk (C1 ingest).
resource "aws_security_group" "splunk_indexer" {
  name        = "splunk-indexer-sg"
  description = "Indexer receiving on TCP 9997 from VPC and admin CIDR"
  vpc_id      = aws_vpc.splunk_vpc.id

  ingress {
    description = "Splunk receiving from VPC sources (forwarders, search heads, bastion)"
    from_port   = 9997
    to_port     = 9997
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.splunk_vpc.cidr_block]
  }

  ingress {
    description = "Splunk receiving from admin CIDR over VPN or lab clients"
    from_port   = 9997
    to_port     = 9997
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "splunk-indexer-sg" }
}
