resource "aws_instance" "bastion_controller" {
  ami                    = data.aws_ami.latest_al2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public.id
  key_name               = aws_key_pair.generated_key.key_name
  vpc_security_group_ids = [aws_security_group.vpn_sg.id]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  user_data = <<-EOF
              #!/bin/bash
              # 1. Install Ansible
              dnf update -y
              dnf install -y ansible-core git python3-pip

              # 2. Provision the Master Private Key for Ansible
              mkdir -p /home/ec2-user/.ssh
              echo "${tls_private_key.main_key.private_key_pem}" > /home/ec2-user/.ssh/id_rsa
              chmod 400 /home/ec2-user/.ssh/id_rsa
              chown ec2-user:ec2-user /home/ec2-user/.ssh/id_rsa

              # 3. Download a pinned OpenVPN installer and verify its checksum.
              # The upstream project publishes no release tags, so this lab pins a
              # specific commit instead of tracking master. The installer is not
              # auto-executed: it prompts for input and can hang cloud-init.
              dnf install -y openvpn iptables openssl ca-certificates curl tar bind-utils socat --allowerasing
              OPENVPN_INSTALL_COMMIT="b330a02a1a3004a40698a9f3f98305e2b56dc75b"
              OPENVPN_INSTALL_SHA256="fefcdeea7277aa94826283ba6af6954c8ae7186ab96838e74fd445f4b88f14af"
              curl -fsSL -o /home/ec2-user/openvpn-install.sh \
                "https://raw.githubusercontent.com/angristan/openvpn-install/$${OPENVPN_INSTALL_COMMIT}/openvpn-install.sh"
              echo "$${OPENVPN_INSTALL_SHA256}  /home/ec2-user/openvpn-install.sh" | sha256sum -c
              chmod +x /home/ec2-user/openvpn-install.sh
              chown ec2-user:ec2-user /home/ec2-user/openvpn-install.sh
              EOF

  tags = { Name = "Splunk-Bastion-Controller" }
}
