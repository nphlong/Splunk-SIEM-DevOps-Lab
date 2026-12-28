resource "aws_vpc" "splunk_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "splunk-lab-vpc" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.splunk_vpc.id
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.splunk_vpc.id
  cidr_block              = "10.0.100.0/24"
  map_public_ip_on_launch = true
  tags                    = { Name = "splunk-lab-public" }
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.splunk_vpc.id
  cidr_block = "10.0.1.0/24"
  tags       = { Name = "splunk-lab-private" }
}

# Public route table: Bastion and NAT Gateway use the Internet Gateway.
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.splunk_vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "splunk-lab-public-rt" }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public_rt.id
}

# NAT Gateway gives private-subnet Splunk nodes outbound internet
# for OS packages, Splunk updates, and related downloads.
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "splunk-lab-nat-eip" }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id
  tags          = { Name = "splunk-lab-nat" }

  depends_on = [aws_internet_gateway.igw]
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.splunk_vpc.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
  tags = { Name = "splunk-lab-private-rt" }
}

resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private_rt.id
}
