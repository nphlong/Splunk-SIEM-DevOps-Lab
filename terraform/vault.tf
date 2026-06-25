resource "aws_instance" "vault" {
  ami                    = var.vault_ami_id != "" ? var.vault_ami_id : data.aws_ami.latest_al2023.id
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.private.id
  key_name               = aws_key_pair.generated_key.key_name
  vpc_security_group_ids = [aws_security_group.splunk_internal.id]

  tags = { Name = "HashiCorp-Vault" }
}
