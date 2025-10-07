
;; ProofChain - Bitcoin-Anchored Document Attestation Protocol
;;
;; Title: ProofChain
;;
;; Summary:
;; A trustless attestation protocol that harnesses Bitcoin's immutability through
;; Stacks to provide cryptographic proof-of-existence for any digital document.
;; Create unforgeable timestamps and establish verifiable custody chains without
;; compromising content privacy.
;;
;; Description:
;; ProofChain bridges Bitcoin's battle-tested security with modern verification
;; needs. By anchoring SHA-256 fingerprints to Bitcoin's blockchain via Stacks,
;; users establish permanent, tamper-proof evidence that a document existed at a
;; specific moment in time. The protocol maintains complete privacy-only hashes
;; touch the chain, never content. Perfect for intellectual property claims, audit
;; trails, legal evidence, and compliance documentation where both proof and
;; confidentiality matter. No intermediaries, no expiration, no trust required.
;;
;; TL;DR:
;; Timestamp anything on Bitcoin. Hash your document, anchor it via Stacks, get
;; permanent cryptographic proof. Verify authenticity later without exposing
;; content. Zero-trust notarization secured by Bitcoin's proof-of-work.
;;

;; ERROR CODES

(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_MESSAGE (err u101))
(define-constant ERR_MESSAGE_NOT_FOUND (err u102))
(define-constant ERR_INVALID_HASH (err u103))
(define-constant ERR_INVALID_RECIPIENT (err u104))
(define-constant ERR_INVALID_VERSION (err u105))
(define-constant ERR_SELF_ATTESTATION (err u106))

;; CONSTANTS

(define-constant CONTRACT_OWNER tx-sender)
(define-constant NULL_ADDRESS 'SP000000000000000000002Q6VF78)

;; DATA STORAGE

(define-data-var total-attestations uint u0)
(define-data-var protocol-version uint u1)

;; Primary attestation ledger
(define-map attestations
  { attestation-id: uint }
  {
    originator: principal,
    recipient: principal,
    content-hash: (buff 32),
    timestamp: uint,
    block-height: uint,
    verification-status: bool
  }
)

;; User activity tracker
(define-map user-attestation-count
  { user: principal }
  { count: uint }
)

;; Hash registry for reverse lookups
(define-map hash-verification-registry
  { content-hash: (buff 32) }
  { 
    attestation-id: uint,
    verification-attempts: uint
  }
)

;; PRIVATE UTILITIES

(define-private (is-valid-hash (hash (buff 32)))
  (> (len hash) u0)
)

(define-private (is-valid-principal (user principal))
  (not (is-eq user NULL_ADDRESS))
)

(define-private (increment-attestation-count (user principal))
  (let 
    (
      (current-count (default-to u0 
        (get count (map-get? user-attestation-count { user: user }))
      ))
    )
    (map-set user-attestation-count 
      { user: user }
      { count: (+ current-count u1) }
    )
  )
)

;; CORE PROTOCOL FUNCTIONS

;; Creates a permanent attestation record
;; 
;; Anchors a SHA-256 hash to Bitcoin via Stacks, establishing cryptographic proof
;; of document existence at current block height. Creates verifiable custody chain
;; between originator and recipient while preserving content privacy.
;;
;; @param recipient: Principal receiving attestation (must differ from sender)
;; @param content-hash: 32-byte SHA-256 digest of attested content
;; @returns: Unique attestation ID on success
(define-public (create-attestation 
  (recipient principal) 
  (content-hash (buff 32))
)
  (let 
    (
      (attestation-id (+ (var-get total-attestations) u1))
      (current-block stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (is-valid-principal recipient) ERR_INVALID_RECIPIENT)
    (asserts! (is-valid-hash content-hash) ERR_INVALID_HASH)
    (asserts! (not (is-eq tx-sender recipient)) ERR_SELF_ATTESTATION)
    
    ;; Store attestation
    (map-set attestations
      { attestation-id: attestation-id }
      {
        originator: tx-sender,
        recipient: recipient,
        content-hash: content-hash,
        timestamp: current-block,
        block-height: current-block,
        verification-status: false
      }
    )
    
    ;; Index hash for lookups
    (map-set hash-verification-registry
      { content-hash: content-hash }
      {
        attestation-id: attestation-id,
        verification-attempts: u1
      }
    )
    
    ;; Update state
    (var-set total-attestations attestation-id)
    (increment-attestation-count tx-sender)
    
    (ok attestation-id)
  )
)

;; Performs zero-knowledge verification
;;
;; Validates content authenticity by comparing provided hash against on-chain
;; record. Updates verification status and audit counter on match. Proves
;; document integrity without exposing original content.
;;
;; @param attestation-id: Target attestation identifier
;; @param provided-hash: Hash to verify against stored record
;; @returns: Boolean indicating match status
(define-public (verify-attestation 
  (attestation-id uint) 
  (provided-hash (buff 32))
)
  (let 
    (
      (attestation-record (unwrap! 
        (map-get? attestations { attestation-id: attestation-id }) 
        ERR_MESSAGE_NOT_FOUND
      ))
      (stored-hash (get content-hash attestation-record))
    )
    ;; Validate inputs
    (asserts! (is-valid-hash provided-hash) ERR_INVALID_HASH)
    (asserts! (> attestation-id u0) ERR_INVALID_MESSAGE)
    
    (if (is-eq stored-hash provided-hash)
      (begin
        ;; Update verification status
        (map-set attestations
          { attestation-id: attestation-id }
          (merge attestation-record { verification-status: true })
        )
        
        ;; Increment audit counter
        (let 
          (
            (registry-entry (default-to 
              { attestation-id: u0, verification-attempts: u0 } 
              (map-get? hash-verification-registry { content-hash: provided-hash })
            ))
          )
          (map-set hash-verification-registry
            { content-hash: provided-hash }
            {
              attestation-id: attestation-id,
              verification-attempts: (+ (get verification-attempts registry-entry) u1)
            }
          )
        )
        (ok true)
      )
      (ok false)
    )
  )
)

;; READ-ONLY QUERIES

;; Retrieves complete attestation record
(define-read-only (get-attestation-info (attestation-id uint))
  (begin
    (asserts! (> attestation-id u0) ERR_INVALID_MESSAGE)
    (ok (map-get? attestations { attestation-id: attestation-id }))
  )
)

;; Returns user's total attestation count
(define-read-only (get-user-attestation-count (user principal))
  (begin
    (asserts! (is-valid-principal user) ERR_INVALID_RECIPIENT)
    (ok (default-to u0 
      (get count (map-get? user-attestation-count { user: user }))
    ))
  )
)

;; Returns global attestation counter
(define-read-only (get-total-attestations)
  (ok (var-get total-attestations))
)

;; Returns current protocol version
(define-read-only (get-protocol-version)
  (ok (var-get protocol-version))
)

;; Checks if hash exists in registry
(define-read-only (hash-exists (hash (buff 32)))
  (begin
    (asserts! (is-valid-hash hash) ERR_INVALID_HASH)
    (ok (is-some (map-get? hash-verification-registry { content-hash: hash })))
  )
)

;; Returns verification attempt count for hash
(define-read-only (get-verification-attempts (hash (buff 32)))
  (begin
    (asserts! (is-valid-hash hash) ERR_INVALID_HASH)
    (ok (default-to u0 
      (get verification-attempts 
        (map-get? hash-verification-registry { content-hash: hash })
      )
    ))
  )
)

;; ADMINISTRATIVE FUNCTIONS

;; Updates protocol version (owner-only)
(define-public (update-protocol-version (new-version uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> new-version (var-get protocol-version)) ERR_INVALID_VERSION)
    (var-set protocol-version new-version)
    (ok true)
  )
)