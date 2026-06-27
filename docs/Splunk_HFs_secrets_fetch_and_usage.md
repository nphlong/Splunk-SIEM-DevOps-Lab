```mermaid
sequenceDiagram
    autonumber
    
    participant HF_Script as Script / TA<br>(vault_api_collector.py)
    participant HF_Mem as HF Memory Space<br>(Volatile Env)
    participant Vault as Vault Cluster<br>(Account A)
    participant API as Target Mock API<br>(Account B)

    %% Phase 1: Authentication & Token Management
    Note over HF_Script, Vault: Phase 1: Token Acquisition & Memory Storage
    HF_Script->>Vault: POST /v1/auth/aws/login (Using SigV4 headers)
    Vault-->>HF_Script: Return scoped Vault Client Token (~1h TTL)
    HF_Script->>HF_Mem: Write Vault Token to runtime environment memory

    %% Phase 2: Secret Retrieval
    Note over HF_Script, Vault: Phase 2: Secure Secret Fetching
    HF_Script->>Vault: GET /v1/secret/data/splunk/hf/api-collector/mock<br>(Headers: X-Vault-Token)
    Vault->>Vault: Authorize token against KV Engine policies
    Vault-->>HF_Script: Return JSON response containing API credentials<br>(api_key, api_username)

    %% Phase 3: Data Collection Execution
    Note over HF_Script, API: Phase 3: In-Memory Ingestion Loop
    HF_Script->>HF_Mem: Extract API credentials directly into ephemeral variables
    HF_Script->>API: GET /v1/metrics (Headers: Authorization Bearer <api_key>)
    API-->>HF_Script: Return raw target log payload (JSON/Syslog)

    %% Phase 4: Teardown
    Note over HF_Script, HF_Mem: Phase 4: Volatile Clean-up
    HF_Script->>HF_Mem: Flush/Nullify all API secret variables from memory space
    HF_Script->>Vault: POST /v1/auth/token/revoke-self (Gracefully invalidate session)