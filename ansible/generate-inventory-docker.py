#!/usr/bin/env python3
"""Generate ansible/inventory.docker.ini from terraform/docker outputs.

Reads `terraform output -json` when state exists. Use --defaults to write the
inventory from the committed terraform/docker example topology without contacting
Docker or reading Terraform state.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUTPUT = Path(__file__).resolve().parent / "inventory.docker.ini"
TF_DIR = REPO_ROOT / "terraform" / "docker"

# Matches terraform/docker/main.tf locals.nodes and terraform.tfvars.example.
DEFAULT_TOPOLOGY = {
    "container_names": {
        "splunk-cm": "splunk-cm",
        "idx01": "idx01",
        "idx02": "idx02",
        "idx03": "idx03",
        "sh01": "sh01",
        "sh02": "sh02",
        "sh03": "sh03",
    },
    "cluster_manager_ports": {"ui": 8000, "management": 8089},
    "search_head_ui_ports": {"sh01": 8001, "sh02": 8002, "sh03": 8003},
    "search_head_management_ports": {"sh01": 8090, "sh02": 8091, "sh03": 8092},
    "indexer_receiving_port": 9997,
}

MANAGER_KEY = "splunk-cm"
INDEXER_KEYS = ("idx01", "idx02", "idx03")
SEARCHHEAD_KEYS = ("sh01", "sh02", "sh03")


def terraform_outputs() -> dict:
    result = subprocess.run(
        ["terraform", f"-chdir={TF_DIR}", "output", "-json"],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise SystemExit(
            "terraform output failed. Apply terraform/docker first, or pass "
            "--defaults to generate inventory from committed example values.\n"
            + (result.stderr or result.stdout)
        )
    raw = json.loads(result.stdout)
    return {key: item["value"] for key, item in raw.items()}


def host_line(container_name: str, extra: dict[str, object] | None = None) -> str:
    parts = [container_name, f"ansible_host={container_name}"]
    if extra:
        for key, value in extra.items():
            if value is None:
                continue
            parts.append(f"{key}={value}")
    return " ".join(parts)


def render_inventory(outputs: dict) -> str:
    names = outputs["container_names"]
    missing = [key for key in (MANAGER_KEY, *INDEXER_KEYS, *SEARCHHEAD_KEYS) if key not in names]
    if missing:
        raise SystemExit(f"terraform outputs missing container names: {', '.join(missing)}")

    cm_ports = outputs.get("cluster_manager_ports") or {}
    sh_ui = outputs.get("search_head_ui_ports") or {}
    sh_mgmt = outputs.get("search_head_management_ports") or {}
    receiving = outputs.get("indexer_receiving_port", 9997)

    lines = [
        "# Generated from terraform/docker outputs. Do not add secrets here.",
        "# ansible_connection=docker talks to containers by name; no SSH or bastion.",
        "# Refresh with: ansible/generate-inventory-docker.py",
        "",
        "[manager]",
        host_line(
            names[MANAGER_KEY],
            {
                "splunk_ui_host_port": cm_ports.get("ui"),
                "splunk_mgmt_host_port": cm_ports.get("management"),
            },
        ),
        "",
        "[indexers]",
        *[
            host_line(names[key], {"splunk_receiving_port": receiving})
            for key in INDEXER_KEYS
        ],
        "",
        "[searchheads]",
        *[
            host_line(
                names[key],
                {
                    "splunk_ui_host_port": sh_ui.get(key),
                    "splunk_mgmt_host_port": sh_mgmt.get(key),
                },
            )
            for key in SEARCHHEAD_KEYS
        ],
        "",
        "[splunk_cluster:children]",
        "manager",
        "indexers",
        "searchheads",
        "",
        "[all:vars]",
        "ansible_connection=docker",
        "ansible_user=root",
        "ansible_python_interpreter=/usr/bin/python3",
        "splunk_containerized=true",
        "",
    ]
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--defaults",
        action="store_true",
        help="Use committed terraform/docker example topology; do not read state or Docker.",
    )
    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        default=DEFAULT_OUTPUT,
        help=f"Inventory path (default: {DEFAULT_OUTPUT})",
    )
    args = parser.parse_args()

    outputs = DEFAULT_TOPOLOGY if args.defaults else terraform_outputs()
    inventory = render_inventory(outputs)
    args.output.write_text(inventory, encoding="utf-8")
    print(f"Wrote {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
