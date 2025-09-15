;; Provider Gateway Contract
;; Enables healthcare providers to request patient data access, processes 
;; emergency override protocols, and facilitates secure data sharing between 
;; authorized medical professionals.

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-INVALID-PARAMS (err u203))
(define-constant ERR-REQUEST-EXPIRED (err u204))
(define-constant ERR-INSUFFICIENT-CREDENTIALS (err u205))
(define-constant ERR-EMERGENCY-NOT-ALLOWED (err u206))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Provider credentials and status levels
(define-constant PROVIDER-PENDING u0)
(define-constant PROVIDER-VERIFIED u1)
(define-constant PROVIDER-SUSPENDED u2)
(define-constant PROVIDER-EMERGENCY u3)

;; Urgency levels for access requests
(define-constant URGENCY-ROUTINE u1)
(define-constant URGENCY-URGENT u2)
(define-constant URGENCY-EMERGENCY u3)

;; Data structures
(define-map healthcare-providers
    { provider: principal }
    {
        license-number: (string-ascii 50),
        provider-type: (string-ascii 30),  ;; doctor, nurse, pharmacy, insurance
        organization: (string-ascii 100),
        credentials-hash: (buff 32),
        verification-status: uint,
        verified-at: uint,
        expires-at: uint,
        emergency-access: bool,
        reputation-score: uint,
        total-requests: uint,
        approved-requests: uint
    }
)

(define-map access-requests
    { request-id: uint }
    {
        patient: principal,
        provider: principal,
        record-type: (string-ascii 50),
        justification: (string-utf8 300),
        urgency-level: uint,
        requested-at: uint,
        expires-at: uint,
        status: (string-ascii 20),  ;; pending, approved, denied, expired
        approved-by: (optional principal),
        approved-at: (optional uint)
    }
)

(define-map provider-data-sharing
    { sharing-id: uint }
    {
        sharing-provider: principal,
        receiving-provider: principal,
        patient: principal,
        record-type: (string-ascii 50),
        data-hash: (buff 32),
        shared-at: uint,
        expires-at: uint,
        purpose: (string-utf8 200),
        is-active: bool
    }
)

(define-map emergency-overrides
    { override-id: uint }
    {
        patient: principal,
        provider: principal,
        emergency-type: (string-ascii 50),
        override-reason: (string-utf8 300),
        initiated-at: uint,
        authorized-by: principal,
        patient-notified: bool,
        review-required: bool
    }
)

(define-map provider-network-connections
    { provider-a: principal, provider-b: principal }
    {
        connection-type: (string-ascii 30),  ;; referral, collaboration, network
        established-at: uint,
        last-interaction: uint,
        trust-level: uint,  ;; 1-5 scale
        shared-patients: uint,
        is-active: bool
    }
)

;; Global variables
(define-data-var next-request-id uint u1)
(define-data-var next-sharing-id uint u1)
(define-data-var next-override-id uint u1)

;; Private helper functions
(define-private (generate-request-id)
    (let ((request-id (var-get next-request-id)))
        (var-set next-request-id (+ request-id u1))
        request-id
    )
)

(define-private (generate-sharing-id)
    (let ((sharing-id (var-get next-sharing-id)))
        (var-set next-sharing-id (+ sharing-id u1))
        sharing-id
    )
)

(define-private (generate-override-id)
    (let ((override-id (var-get next-override-id)))
        (var-set next-override-id (+ override-id u1))
        override-id
    )
)

(define-private (is-verified-provider (provider principal))
    (match (map-get? healthcare-providers { provider: provider })
        provider-data (is-eq (get verification-status provider-data) PROVIDER-VERIFIED)
        false
    )
)

(define-private (is-emergency-provider (provider principal))
    (match (map-get? healthcare-providers { provider: provider })
        provider-data (get emergency-access provider-data)
        false
    )
)

(define-private (is-valid-urgency-level (level uint))
    (and (>= level URGENCY-ROUTINE) (<= level URGENCY-EMERGENCY))
)

(define-private (calculate-approval-probability (provider principal) (urgency uint))
    (match (map-get? healthcare-providers { provider: provider })
        provider-data (let (
            (reputation (get reputation-score provider-data))
            (success-rate (if (> (get total-requests provider-data) u0)
                            (/ (* (get approved-requests provider-data) u100) 
                               (get total-requests provider-data))
                            u50))
        )
            (+ reputation success-rate (if (is-eq urgency URGENCY-EMERGENCY) u20 u0))
        )
        u0
    )
)

;; Public functions

;; Register healthcare provider
(define-public (register-provider
    (license-number (string-ascii 50))
    (provider-type (string-ascii 30))
    (organization (string-ascii 100))
    (credentials-hash (buff 32))
)
    (let ((provider tx-sender))
        (asserts! (is-none (map-get? healthcare-providers { provider: provider })) ERR-ALREADY-EXISTS)
        
        (map-set healthcare-providers
            { provider: provider }
            {
                license-number: license-number,
                provider-type: provider-type,
                organization: organization,
                credentials-hash: credentials-hash,
                verification-status: PROVIDER-PENDING,
                verified-at: u0,
                expires-at: u0,
                emergency-access: false,
                reputation-score: u50,  ;; Start with neutral reputation
                total-requests: u0,
                approved-requests: u0
            }
        )
        
        (ok provider)
    )
)

;; Request access to patient medical data
(define-public (request-access
    (patient principal)
    (record-type (string-ascii 50))
    (justification (string-utf8 300))
    (urgency-level uint)
)
    (let (
        (provider tx-sender)
        (request-id (generate-request-id))
    )
        (asserts! (is-verified-provider provider) ERR-INSUFFICIENT-CREDENTIALS)
        (asserts! (is-valid-urgency-level urgency-level) ERR-INVALID-PARAMS)
        
        (let ((expiry-blocks (if (is-eq urgency-level URGENCY-EMERGENCY) 
                               u144   ;; ~24 hours for emergency
                               u1008  ;; ~1 week for routine
                            )))
            
            (map-set access-requests
                { request-id: request-id }
                {
                    patient: patient,
                    provider: provider,
                    record-type: record-type,
                    justification: justification,
                    urgency-level: urgency-level,
                    requested-at: block-height,
                    expires-at: (+ block-height expiry-blocks),
                    status: "pending",
                    approved-by: none,
                    approved-at: none
                }
            )
            
            ;; Update provider statistics
            (match (map-get? healthcare-providers { provider: provider })
                provider-data (map-set healthcare-providers
                    { provider: provider }
                    (merge provider-data { total-requests: (+ (get total-requests provider-data) u1) })
                )
                false
            )
            
            (ok request-id)
        )
    )
)

;; Emergency override access (high-privilege function)
(define-public (emergency-override
    (patient principal)
    (provider principal)
    (emergency-type (string-ascii 50))
    (override-reason (string-utf8 300))
)
    (let (
        (requester tx-sender)
        (override-id (generate-override-id))
    )
        ;; Only verified emergency providers or contract owner can initiate
        (asserts! (or (is-eq requester CONTRACT-OWNER)
                     (and (is-verified-provider requester) 
                          (is-emergency-provider requester)))
                 ERR-NOT-AUTHORIZED)
        
        (map-set emergency-overrides
            { override-id: override-id }
            {
                patient: patient,
                provider: provider,
                emergency-type: emergency-type,
                override-reason: override-reason,
                initiated-at: block-height,
                authorized-by: requester,
                patient-notified: false,
                review-required: true
            }
        )
        
        (ok override-id)
    )
)

;; Share medical data with another provider
(define-public (share-with-provider
    (receiving-provider principal)
    (patient principal)
    (record-type (string-ascii 50))
    (data-hash (buff 32))
    (purpose (string-utf8 200))
    (duration-blocks uint)
)
    (let (
        (sharing-provider tx-sender)
        (sharing-id (generate-sharing-id))
    )
        (asserts! (is-verified-provider sharing-provider) ERR-INSUFFICIENT-CREDENTIALS)
        (asserts! (is-verified-provider receiving-provider) ERR-INSUFFICIENT-CREDENTIALS)
        (asserts! (> duration-blocks u0) ERR-INVALID-PARAMS)
        
        ;; TODO: Check that sharing-provider has valid access to patient data
        ;; This would require integration with the patient-vault contract
        
        (map-set provider-data-sharing
            { sharing-id: sharing-id }
            {
                sharing-provider: sharing-provider,
                receiving-provider: receiving-provider,
                patient: patient,
                record-type: record-type,
                data-hash: data-hash,
                shared-at: block-height,
                expires-at: (+ block-height duration-blocks),
                purpose: purpose,
                is-active: true
            }
        )
        
        ;; Update provider network connections
        (unwrap! (update-provider-connection sharing-provider receiving-provider) (err u999))
        
        (ok sharing-id)
    )
)

;; Update provider credentials and status
(define-public (update-provider-status
    (provider principal)
    (verification-status uint)
    (emergency-access bool)
    (reputation-adjustment int)
)
    ;; Only contract owner or authorized verifier can update status
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        
        (match (map-get? healthcare-providers { provider: provider })
            provider-data (let (
                (current-reputation (get reputation-score provider-data))
                (new-reputation (if (>= reputation-adjustment 0)
                    (+ current-reputation (to-uint reputation-adjustment))
                    (if (>= current-reputation (to-uint (- 0 reputation-adjustment)))
                        (- current-reputation (to-uint (- 0 reputation-adjustment)))
                        u0)))
            )
                (map-set healthcare-providers
                    { provider: provider }
                    (merge provider-data {
                        verification-status: verification-status,
                        verified-at: (if (is-eq verification-status PROVIDER-VERIFIED) block-height (get verified-at provider-data)),
                        expires-at: (if (is-eq verification-status PROVIDER-VERIFIED) 
                                      (+ block-height u52560)  ;; ~1 year
                                      (get expires-at provider-data)),
                        emergency-access: emergency-access,
                        reputation-score: new-reputation
                    })
                )
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Verify healthcare provider credentials
(define-public (verify-credentials
    (provider principal)
    (credentials-hash (buff 32))
)
    (match (map-get? healthcare-providers { provider: provider })
        provider-data (begin
            (asserts! (is-eq (get credentials-hash provider-data) credentials-hash) ERR-INSUFFICIENT-CREDENTIALS)
            (ok {
                license-number: (get license-number provider-data),
                provider-type: (get provider-type provider-data),
                organization: (get organization provider-data),
                verification-status: (get verification-status provider-data),
                reputation-score: (get reputation-score provider-data)
            })
        )
        ERR-NOT-FOUND
    )
)

;; Private helper to update provider network connections
(define-private (update-provider-connection (provider-a principal) (provider-b principal))
    (let ((connection-key { provider-a: provider-a, provider-b: provider-b }))
        (match (map-get? provider-network-connections connection-key)
            connection (map-set provider-network-connections
                connection-key
                (merge connection {
                    last-interaction: block-height,
                    shared-patients: (+ (get shared-patients connection) u1),
                    trust-level: (if (< (get trust-level connection) u5) 
                                   (+ (get trust-level connection) u1) 
                                   u5)
                })
            )
            (map-set provider-network-connections
                connection-key
                {
                    connection-type: "collaboration",
                    established-at: block-height,
                    last-interaction: block-height,
                    trust-level: u1,
                    shared-patients: u1,
                    is-active: true
                }
            )
        )
        (ok true)
    )
)

;; Read-only functions

;; Get provider information
(define-read-only (get-provider-info (provider principal))
    (map-get? healthcare-providers { provider: provider })
)

;; Get access request details
(define-read-only (get-access-request (request-id uint))
    (map-get? access-requests { request-id: request-id })
)

;; Get data sharing details
(define-read-only (get-data-sharing (sharing-id uint))
    (map-get? provider-data-sharing { sharing-id: sharing-id })
)

;; Get emergency override details
(define-read-only (get-emergency-override (override-id uint))
    (map-get? emergency-overrides { override-id: override-id })
)

;; Check if provider is verified and in good standing
(define-read-only (is-provider-authorized (provider principal))
    (match (map-get? healthcare-providers { provider: provider })
        provider-data (and
            (is-eq (get verification-status provider-data) PROVIDER-VERIFIED)
            (> (get expires-at provider-data) block-height)
            (>= (get reputation-score provider-data) u30)  ;; Minimum reputation threshold
        )
        false
    )
)

;; Get provider network connection
(define-read-only (get-provider-connection (provider-a principal) (provider-b principal))
    (map-get? provider-network-connections { provider-a: provider-a, provider-b: provider-b })
)

;; Get provider reputation and statistics
(define-read-only (get-provider-stats (provider principal))
    (match (map-get? healthcare-providers { provider: provider })
        provider-data (ok {
            reputation-score: (get reputation-score provider-data),
            total-requests: (get total-requests provider-data),
            approved-requests: (get approved-requests provider-data),
            success-rate: (if (> (get total-requests provider-data) u0)
                           (/ (* (get approved-requests provider-data) u100) (get total-requests provider-data))
                           u0),
            verification-status: (get verification-status provider-data)
        })
        ERR-NOT-FOUND
    )
)

;; Get next available request ID
(define-read-only (get-next-request-id)
    (var-get next-request-id)
)

;; Administrative functions

;; Approve access request (can be called by patient or authorized party)
(define-public (approve-access-request (request-id uint))
    (match (map-get? access-requests { request-id: request-id })
        request (let (
            (patient (get patient request))
            (provider (get provider request))
        )
            (asserts! (or (is-eq tx-sender patient) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
            (asserts! (is-eq (get status request) "pending") ERR-INVALID-PARAMS)
            (asserts! (> (get expires-at request) block-height) ERR-REQUEST-EXPIRED)
            
            (map-set access-requests
                { request-id: request-id }
                (merge request {
                    status: "approved",
                    approved-by: (some tx-sender),
                    approved-at: (some block-height)
                })
            )
            
            ;; Update provider statistics
            (match (map-get? healthcare-providers { provider: provider })
                provider-data (map-set healthcare-providers
                    { provider: provider }
                    (merge provider-data { 
                        approved-requests: (+ (get approved-requests provider-data) u1),
                        reputation-score: (if (< (get reputation-score provider-data) u95)
                                           (+ (get reputation-score provider-data) u1)
                                           u95)
                    })
                )
                false
            )
            
            (ok request-id)
        )
        ERR-NOT-FOUND
    )
)

;; Deny access request
(define-public (deny-access-request (request-id uint) (reason (string-utf8 200)))
    (match (map-get? access-requests { request-id: request-id })
        request (let ((patient (get patient request)))
            (asserts! (or (is-eq tx-sender patient) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
            (asserts! (is-eq (get status request) "pending") ERR-INVALID-PARAMS)
            
            (map-set access-requests
                { request-id: request-id }
                (merge request {
                    status: "denied",
                    approved-by: (some tx-sender),
                    approved-at: (some block-height)
                })
            )
            
            (ok request-id)
        )
        ERR-NOT-FOUND
    )
)