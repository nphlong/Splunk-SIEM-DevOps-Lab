resource "aws_instance" "heavy_forwarder" {
  ami                    = var.splunk_ami_id != "" ? var.splunk_ami_id : data.aws_ami.splunk_enterprise[0].id
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.private.id
  key_name               = aws_key_pair.generated_key.key_name
  vpc_security_group_ids = [aws_security_group.splunk_internal.id]

  user_data = <<-EOF
              #!/bin/bash
              until [ -f /opt/splunk/bin/splunk ]; do sleep 5; done
              /opt/splunk/bin/splunk edit user admin -password "${var.splunk_admin_password}" -role admin -auth admin:changeme
              EOF

  tags = { Name = "Splunk-Heavy-Forwarder" }
}
