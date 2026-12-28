# Look up the official Splunk Enterprise AMI
data "aws_ami" "splunk_enterprise" {
  count       = var.splunk_ami_id == "" ? 1 : 0
  most_recent = true
  owners      = ["679593333241"] # Official Splunk AWS Marketplace Owner ID

  filter {
    name   = "name"
    values = ["*Splunk*Enterprise*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

locals {
  splunk_ami_id = var.splunk_ami_id != "" ? var.splunk_ami_id : data.aws_ami.splunk_enterprise[0].id
}

resource "aws_instance" "splunk_nodes" {
  count = 7
  ami   = local.splunk_ami_id

  # Using t3.medium for the Manager to handle the AMI overhead
  instance_type = (count.index == 6 ? "t3.medium" : "t3.small")

  subnet_id = aws_subnet.private.id
  key_name  = aws_key_pair.generated_key.key_name
  vpc_security_group_ids = concat(
    [aws_security_group.splunk_internal.id],
    count.index >= 3 && count.index <= 5 ? [aws_security_group.splunk_indexer.id] : []
  )

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # Splunk 7.2.5+ AMIs default the admin password to SPLUNK-<instance-id>.
  # Older images used changeme. Fetch the instance ID over IMDSv2 and set the lab password.
  user_data = <<-EOF
              #!/bin/bash
              set -euo pipefail
              exec > /var/log/splunk-password-bootstrap.log 2>&1

              imds() {
                local path="$1"
                local token=""
                token="$(curl -fsS -X PUT "http://169.254.169.254/latest/api/token" \
                  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" || true)"
                if [ -n "$${token}" ]; then
                  curl -fsS -H "X-aws-ec2-metadata-token: $${token}" \
                    "http://169.254.169.254/latest/meta-data/$${path}"
                else
                  curl -fsS "http://169.254.169.254/latest/meta-data/$${path}"
                fi
              }

              until [ -x /opt/splunk/bin/splunk ]; do sleep 5; done

              INSTANCE_ID="$(imds instance-id)"
              NEW_PASS="$(printf '%s' '${base64encode(var.splunk_admin_password)}' | base64 -d)"

              for _ in $(seq 1 90); do
                if /opt/splunk/bin/splunk status 2>/dev/null | grep -q "splunkd is running"; then
                  break
                fi
                sleep 5
              done

              auth_ok() {
                /opt/splunk/bin/splunk list user admin -auth "$1" >/dev/null 2>&1
              }

              if auth_ok "admin:$${NEW_PASS}"; then
                echo "Admin password already matches the lab value."
              elif auth_ok "admin:SPLUNK-$${INSTANCE_ID}"; then
                /opt/splunk/bin/splunk edit user admin -password "$${NEW_PASS}" -role admin -auth "admin:SPLUNK-$${INSTANCE_ID}"
              elif auth_ok "admin:changeme"; then
                /opt/splunk/bin/splunk edit user admin -password "$${NEW_PASS}" -role admin -auth "admin:changeme"
              else
                echo "Unable to authenticate with the configured password or Splunk AMI defaults." >&2
                exit 1
              fi
              EOF

  user_data_replace_on_change = true

  tags = {
    Name = count.index == 6 ? "Splunk-Manager" : "Splunk-Node-${count.index}"
  }
}
