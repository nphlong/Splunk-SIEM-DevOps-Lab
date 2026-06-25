#!/usr/bin/env python3
"""
Splunk scripted input: authenticate to Vault via AppRole, read API config secret,
poll the configured endpoint, and emit JSON events to stdout.
"""

import configparser
import json
import os
import sys
import urllib.error
import urllib.request

CONFIG_PATH = os.path.join(
    os.path.dirname(__file__),
    "..",
    "local",
    "vault_approle.ini",
)


def read_config():
    parser = configparser.ConfigParser()
    if not parser.read(CONFIG_PATH):
        raise RuntimeError(f"Missing Vault AppRole config: {CONFIG_PATH}")
    section = parser["vault"]
    return {
        "addr": section.get("addr", "").rstrip("/"),
        "role_id": section.get("role_id", ""),
        "secret_id": section.get("secret_id", ""),
        "kv_path": section.get("kv_path", ""),
    }


def vault_login(cfg):
    payload = json.dumps(
        {"role_id": cfg["role_id"], "secret_id": cfg["secret_id"]}
    ).encode("utf-8")
    req = urllib.request.Request(
        f"{cfg['addr']}/v1/auth/approle/login",
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        body = json.loads(resp.read().decode("utf-8"))
    return body["auth"]["client_token"]


def vault_read_secret(cfg, token):
    req = urllib.request.Request(
        f"{cfg['addr']}/v1/{cfg['kv_path']}",
        headers={"X-Vault-Token": token},
        method="GET",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        body = json.loads(resp.read().decode("utf-8"))
    return body["data"]["data"]


def fetch_api(secret):
    api_url = secret["api_url"]
    auth_type = secret.get("auth_type", "none")
    headers = {"Accept": "application/json"}
    if auth_type == "bearer":
        headers["Authorization"] = f"Bearer {secret.get('api_token', '')}"
    req = urllib.request.Request(api_url, headers=headers, method="GET")
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def main():
    try:
        cfg = read_config()
        token = vault_login(cfg)
        secret = vault_read_secret(cfg, token)
        payload = fetch_api(secret)
        event = {
            "source": secret.get("api_url"),
            "sourcetype": secret.get("sourcetype", "lab:mock_api:json"),
            "index": secret.get("index", "main"),
            "collector": "vault_api_collector_stub",
            "payload": payload,
        }
        print(json.dumps(event))
    except Exception as exc:
        print(
            json.dumps(
                {
                    "collector": "vault_api_collector_stub",
                    "error": str(exc),
                    "level": "error",
                }
            )
        )
        sys.exit(1)


if __name__ == "__main__":
    main()
