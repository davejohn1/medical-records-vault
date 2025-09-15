;; Patient Vault Contract
;; Manages encrypted patient medical records, handles access permissions 
;; and consent management, and maintains immutable audit logs of all data 
;; access requests and approvals.

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMS (err u103))
(define-constant ERR-EXPIRED-ACCESS (err u104))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u105))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures
(define-map medical-records
    { patient: principal, record-id: (buff 32) }
    {
        record-hash: (buff 32),
        record-type: (string-ascii 50),
        encryption-key: (buff 33),
        metadata: (string-utf8 500),
        created-at: uint,
        last-updated: uint,
        is-active: bool
    }
)

(define-map access-permissions
    { patient: principal, provider: principal, record-type: (string-ascii 50) }
    {
        access-level: uint,  ;; 1=read, 2=read+write, 3=admin
        granted-at: uint,
        expires-at: uint,
        granted-by: principal,
        is-active: bool
    }
)

(define-map patient-consent
    { patient: principal }
    {
        default-access-level: uint,
        emergency-override: bool,
        audit-level: uint,  ;; 1=basic, 2=detailed, 3=full
        data-retention-period: uint,
        last-updated: uint
    }
)

(define-map access-audit-log
    { log-id: uint }
    {
        patient: principal,
        provider: principal,
        record-type: (string-ascii 50),
        access-type: (string-ascii 20),
        timestamp: uint,
        result: (string-ascii 20),
        details: (string-utf8 300)
    }
)

;; Global variables
(define-data-var next-log-id uint u1)

;; Private helper functions
(define-private (generate-log-id)
    (let ((log-id (var-get next-log-id)))
        (var-set next-log-id (+ log-id u1))
        log-id
    )
)

(define-private (is-valid-access-level (level uint))
    (and (>= level u1) (<= level u3))
)

(define-private (is-access-expired (expires-at uint))
    (> block-height expires-at)
)

(define-private (log-access-attempt 
    (patient principal) 
    (provider principal) 
    (record-type (string-ascii 50))
    (access-type (string-ascii 20))
    (result (string-ascii 20))
    (details (string-utf8 300))
)
    (let ((log-id (generate-log-id)))
        (map-set access-audit-log
            { log-id: log-id }
            {
                patient: patient,
                provider: provider,
                record-type: record-type,
                access-type: access-type,
                timestamp: block-height,
                result: result,
                details: details
            }
        )
        (ok log-id)
    )
)

;; Public functions

;; Store medical record
(define-public (store-medical-record 
    (record-id (buff 32))
    (record-hash (buff 32))
    (record-type (string-ascii 50))
    (encryption-key (buff 33))
    (metadata (string-utf8 500))
)
    (let ((patient tx-sender))
        (asserts! (is-none (map-get? medical-records { patient: patient, record-id: record-id })) ERR-ALREADY-EXISTS)
        
        (map-set medical-records
            { patient: patient, record-id: record-id }
            {
                record-hash: record-hash,
                record-type: record-type,
                encryption-key: encryption-key,
                metadata: metadata,
                created-at: block-height,
                last-updated: block-height,
                is-active: true
            }
        )
        
        (unwrap! (log-access-attempt 
            patient 
            patient 
            record-type 
            "store" 
            "success" 
            u"Medical record stored successfully"
        ) (err u999))
        
        (ok record-id)
    )
)

;; Grant access permission to healthcare provider
(define-public (grant-access
    (provider principal)
    (record-type (string-ascii 50))
    (access-level uint)
    (expiry-block uint)
)
    (let ((patient tx-sender))
        (asserts! (is-valid-access-level access-level) ERR-INVALID-PARAMS)
        (asserts! (> expiry-block block-height) ERR-INVALID-PARAMS)
        
        (map-set access-permissions
            { patient: patient, provider: provider, record-type: record-type }
            {
                access-level: access-level,
                granted-at: block-height,
                expires-at: expiry-block,
                granted-by: patient,
                is-active: true
            }
        )
        
        (unwrap! (log-access-attempt 
            patient 
            provider 
            record-type 
            "grant" 
            "success" 
            u"Access permission granted"
        ) (err u999))
        
        (ok true)
    )
)

;; Revoke access permission
(define-public (revoke-access
    (provider principal)
    (record-type (string-ascii 50))
)
    (let ((patient tx-sender))
        (match (map-get? access-permissions { patient: patient, provider: provider, record-type: record-type })
            permission (begin
                (map-set access-permissions
                    { patient: patient, provider: provider, record-type: record-type }
                    (merge permission { is-active: false })
                )
                
                (unwrap! (log-access-attempt 
                    patient 
                    provider 
                    record-type 
                    "revoke" 
                    "success" 
                    u"Access permission revoked"
                ) (err u999))
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Update consent preferences
(define-public (update-consent
    (default-access-level uint)
    (emergency-override bool)
    (audit-level uint)
    (data-retention-period uint)
)
    (let ((patient tx-sender))
        (asserts! (is-valid-access-level default-access-level) ERR-INVALID-PARAMS)
        (asserts! (and (>= audit-level u1) (<= audit-level u3)) ERR-INVALID-PARAMS)
        (asserts! (> data-retention-period u0) ERR-INVALID-PARAMS)
        
        (map-set patient-consent
            { patient: patient }
            {
                default-access-level: default-access-level,
                emergency-override: emergency-override,
                audit-level: audit-level,
                data-retention-period: data-retention-period,
                last-updated: block-height
            }
        )
        
        (unwrap! (log-access-attempt 
            patient 
            patient 
            "consent" 
            "update" 
            "success" 
            u"Consent preferences updated"
        ) (err u999))
        
        (ok true)
    )
)

;; Access medical record (by provider)
(define-public (access-medical-record
    (patient principal)
    (record-id (buff 32))
    (record-type (string-ascii 50))
    (justification (string-utf8 200))
)
    (let (
        (provider tx-sender)
        (permission-key { patient: patient, provider: provider, record-type: record-type })
    )
        (match (map-get? access-permissions permission-key)
            permission (begin
                (asserts! (get is-active permission) ERR-NOT-AUTHORIZED)
                (asserts! (not (is-access-expired (get expires-at permission))) ERR-EXPIRED-ACCESS)
                
                (match (map-get? medical-records { patient: patient, record-id: record-id })
                    record (begin
                        (asserts! (get is-active record) ERR-NOT-FOUND)
                        
                        (unwrap! (log-access-attempt 
                            patient 
                            provider 
                            record-type 
                            "access" 
                            "success" 
                            justification
                        ) (err u999))
                        
                        (ok record)
                    )
                    (begin
                        (unwrap! (log-access-attempt 
                            patient 
                            provider 
                            record-type 
                            "access" 
                            "failed" 
                            u"Record not found"
                        ) (err u999))
                        ERR-NOT-FOUND
                    )
                )
            )
            (begin
                (unwrap! (log-access-attempt 
                    patient 
                    provider 
                    record-type 
                    "access" 
                    "denied" 
                    u"No valid permission"
                ) (err u999))
                ERR-NOT-AUTHORIZED
            )
        )
    )
)

;; Read-only functions

;; Get medical record metadata (patient only)
(define-read-only (get-record-metadata (record-id (buff 32)))
    (let ((patient tx-sender))
        (map-get? medical-records { patient: patient, record-id: record-id })
    )
)

;; Get access permissions for provider
(define-read-only (get-access-permission
    (patient principal)
    (provider principal)
    (record-type (string-ascii 50))
)
    (map-get? access-permissions { patient: patient, provider: provider, record-type: record-type })
)

;; Get patient consent settings
(define-read-only (get-patient-consent (patient principal))
    (map-get? patient-consent { patient: patient })
)

;; Get access history for patient (limited to recent entries)
(define-read-only (get-access-history-entry (log-id uint))
    (map-get? access-audit-log { log-id: log-id })
)

;; Check if provider has valid access to record type
(define-read-only (has-valid-access
    (patient principal)
    (provider principal)
    (record-type (string-ascii 50))
)
    (match (map-get? access-permissions { patient: patient, provider: provider, record-type: record-type })
        permission (and 
            (get is-active permission)
            (not (is-access-expired (get expires-at permission)))
        )
        false
    )
)

;; Get current log ID counter
(define-read-only (get-next-log-id)
    (var-get next-log-id)
)

;; Admin functions (contract owner only)

;; Emergency access for critical situations
(define-public (emergency-access
    (patient principal)
    (provider principal)
    (record-id (buff 32))
    (emergency-type (string-ascii 50))
    (justification (string-utf8 300))
)
    (begin
        ;; Only authorized emergency responders or contract owner can use this
        (asserts! (or (is-eq tx-sender CONTRACT-OWNER) 
                     (is-some (map-get? access-permissions 
                        { patient: patient, provider: tx-sender, record-type: "emergency" }))
                 ) 
                 ERR-NOT-AUTHORIZED)
        
        (match (map-get? patient-consent { patient: patient })
            consent (begin
                (asserts! (get emergency-override consent) ERR-NOT-AUTHORIZED)
                
                (match (map-get? medical-records { patient: patient, record-id: record-id })
                    record (begin
                        (unwrap! (log-access-attempt 
                            patient 
                            provider 
                            emergency-type 
                            "emergency" 
                            "success" 
                            justification
                        ) (err u999))
                        
                        (ok record)
                    )
                    ERR-NOT-FOUND
                )
            )
            ;; Default to allowing emergency access if no consent settings
            (match (map-get? medical-records { patient: patient, record-id: record-id })
                record (begin
                    (unwrap! (log-access-attempt 
                        patient 
                        provider 
                        emergency-type 
                        "emergency" 
                        "success" 
                        justification
                    ) (err u999))
                    
                    (ok record)
                )
                ERR-NOT-FOUND
            )
        )
    )
)