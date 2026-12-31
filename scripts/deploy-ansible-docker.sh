#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${1:-"$SCRIPT_DIR/.."}"
RUN_PLAYBOOK="${RUN_PLAYBOOK:-false}"

require_command() {
  local name="$1"
  if ! command -v "$name" >/dev/null 2>&1; then
    echo "Required command '$name' not found in PATH." >&2
    exit 1
  fi
}

require_command terraform
require_command python3

PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"
TERRAFORM_DIR="$PROJECT_ROOT/terraform/docker"
ANSIBLE_DIR="$PROJECT_ROOT/ansible"
GENERATOR="$ANSIBLE_DIR/generate-inventory-docker.py"
INVENTORY_PATH="$ANSIBLE_DIR/inventory.docker.ini"
PLAYBOOK_PATH="$ANSIBLE_DIR/site.yml"
LICENSE_PATH="$ANSIBLE_DIR/roles/splunk_license_manager/files/splunk.lic"

[[ -d "$TERRAFORM_DIR" ]] || { echo "Terraform Docker directory not found: $TERRAFORM_DIR" >&2; exit 1; }
[[ -d "$ANSIBLE_DIR" ]] || { echo "Ansible directory not found: $ANSIBLE_DIR" >&2; exit 1; }
[[ -f "$GENERATOR" ]] || { echo "Docker inventory generator not found: $GENERATOR" >&2; exit 1; }
[[ -f "$PLAYBOOK_PATH" ]] || { echo "Ansible playbook not found: $PLAYBOOK_PATH" >&2; exit 1; }

if [[ -f "$LICENSE_PATH" ]]; then
  echo "Local developer license found: $LICENSE_PATH"
else
  echo "No local developer license at $LICENSE_PATH; containers continue on the trial license."
fi

echo "Reading terraform/docker outputs..."
TF_JSON="$(terraform -chdir="$TERRAFORM_DIR" output -json)" || {
  echo "terraform/docker outputs are unavailable. Run terraform apply in terraform/docker first." >&2
  exit 1
}

python3 - <<'PY' "$TF_JSON"
import json
import sys

data = json.loads(sys.argv[1])

required = (
    "container_names",
    "cluster_manager_ports",
    "search_head_ui_ports",
    "search_head_management_ports",
    "indexer_receiving_port",
)
missing = [key for key in required if key not in data]
if missing:
    print("Missing terraform/docker outputs: " + ", ".join(missing), file=sys.stderr)
    sys.exit(1)

names = data["container_names"]["value"]
expected = ("splunk-cm", "idx01", "idx02", "idx03", "sh01", "sh02", "sh03")
absent = [key for key in expected if key not in names]
if absent:
    print("terraform/docker container_names missing: " + ", ".join(absent), file=sys.stderr)
    sys.exit(1)

cm = data["cluster_manager_ports"]["value"]
sh_ui = data["search_head_ui_ports"]["value"]
sh_mgmt = data["search_head_management_ports"]["value"]
receiving = data["indexer_receiving_port"]["value"]

print("Docker C1/C11 containers:")
for key in expected:
    print(f"  {key}: {names[key]}")
print(
    "Published ports: "
    f"CM UI {cm.get('ui')} / mgmt {cm.get('management')}; "
    f"SH UI {sh_ui.get('sh01')},{sh_ui.get('sh02')},{sh_ui.get('sh03')}; "
    f"SH mgmt {sh_mgmt.get('sh01')},{sh_mgmt.get('sh02')},{sh_mgmt.get('sh03')}; "
    f"indexer receiving {receiving}"
)
PY

python3 "$GENERATOR" -o "$INVENTORY_PATH"
echo "Updated Docker inventory: $INVENTORY_PATH"
echo "From the developer machine, export SPLUNK_ADMIN_PASSWORD and SPLUNK_SECRET, then:"
echo "  cd $ANSIBLE_DIR && ansible-playbook -i inventory.docker.ini site.yml"

if [[ "$RUN_PLAYBOOK" == "true" ]]; then
  require_command ansible-playbook
  if [[ -z "${SPLUNK_ADMIN_PASSWORD:-}" || -z "${SPLUNK_SECRET:-}" ]]; then
    echo "RUN_PLAYBOOK=true requires SPLUNK_ADMIN_PASSWORD and SPLUNK_SECRET in the local environment." >&2
    exit 1
  fi
  (
    cd "$ANSIBLE_DIR"
    ansible-playbook -i inventory.docker.ini site.yml
  )
fi
