```mermaid
sequenceDiagram
    autonumber
    
    participant Rotator as AWS Secrets Manager /<br>Vault Rotation Engine
    participant Vault as Vault KV Store<br>(Account A)
    participant HF_Script as Splunk HF Script / TA<br>(vault_api_collector.py)
    participant API as Target Mock API<br>(Account B)

    %% Phase 1: The Rotation Event
    Note over Rotator, Vault: Phase 1: Automated Secret Rotation (Background)
    Rotator->>API: Generate & update new service credentials
    Rotator->>Vault: Write new credentials to secret/data/splunk/hf/api-collector/mock
    Note over Vault: Vault KV version increments<br>(e.g., v1 -> v2)

    %% Phase 2: Splunk Script Execution Loop
    Note over HF_Script, API: Phase 2: Dynamic Execution & Cache Verification
    HF_Script->>HF_Script: Check local cache (Valid Token & Secrets exist)
    HF_Script->>API: Attempt GET /v1/metrics using cached credentials (v1)
    
    alt API accepts cached credentials
        API-->>HF_Script: 200 OK (Process logs normally)
    else API rejects credentials (v1 expired due to rotation)
        API-->>HF_Script: 401 Unauthorized / Token Expired
        
        %% Phase 3: On-the-Fly Secret Fetching
        Note over HF_Script, Vault: Phase 3: Dynamic Refresh Gate
        HF_Script->>HF_Script: Clear invalid cached credentials from memory
        HF_Script->>Vault: GET /v1/secret/data/splunk/hf/api-collector/mock (Fetch latest)
        Vault-->>HF_Script: Return updated credentials (v2)
        
        %% Phase 4: Re-try Execution
        Note over HF_Script, API: Phase 4: Recovery & Ingestion Continuous Flow
        HF_Script->>API: Retry GET /v1/metrics using fresh credentials (v2)
        API-->>HF_Script: 200 OK (Return raw target log payload)
    end