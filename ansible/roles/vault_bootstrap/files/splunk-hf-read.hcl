path "secret/data/splunk/hf/*" {
  capabilities = ["read"]
}

path "secret/metadata/splunk/hf/*" {
  capabilities = ["read", "list"]
}
