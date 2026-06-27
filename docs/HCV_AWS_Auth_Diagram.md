```mermaid
sequenceDiagram
    autonumber
    
    %% Clear Left-to-Right Participants
    participant HF as Splunk HF (Account B)
    participant Vault as Vault Cluster (Account A)
    participant STS as AWS STS (Account B)
    participant IAM as AWS IAM (Account A)

    %% Flow Sequence
    Note over HF, STS: Phase 1: Local Token Signing
    HF->>STS: Call GetCallerIdentity (via Instance Profile)
    STS-->>HF: Return signed SigV4 headers

    Note over HF, Vault: Phase 2: Cross-Account Login Request
    HF->>Vault: POST /v1/auth/aws/login (role=splunk-prod-role + headers)

    Note over Vault, IAM: Phase 3: Cross-Account Validation Loop
    Vault->>IAM: Run iam:GetRole on Account B's Role ARN
    IAM-->>Vault: Return unique internal Principal ID
    
    Vault->>STS: Forward signed client headers for verification
    STS-->>Vault: Confirm signature is valid and active

    Note over Vault, HF: Phase 4: Token Issuance
    Vault-->>HF: Issue token mapped to 'splunk-prod-role'