;; photonic-manuscript-web - Decentralized Academic Repository Protocol

;; System Administrator Configuration
(define-constant VAULT_OVERSEER tx-sender)

;; Protocol Error Definitions
(define-constant ERR_FORBIDDEN_ACCESS (err u300))
(define-constant ERR_MANUSCRIPT_NOT_FOUND (err u301))
(define-constant ERR_CONTENT_SIZE_BREACH (err u304))
(define-constant ERR_DUPLICATE_MANUSCRIPT (err u302))
(define-constant ERR_PERMISSION_DENIED (err u305))
(define-constant ERR_METADATA_INVALID (err u303))

;; Global Manuscript Counter State
(define-data-var manuscript-id-counter uint u0)

;; Repository Data Architecture

;; Manuscript repository with comprehensive metadata storage
(define-map manuscript-repository
  { manuscript-id: uint }
  {
    manuscript-name: (string-ascii 80),
    original-creator: principal,
    content-byte-size: uint,
    creation-height: uint,
    research-summary: (string-ascii 256),
    topic-tags: (list 8 (string-ascii 40))
  }
)

;; Access control matrix for manuscript permissions
(define-map permission-matrix
  { manuscript-id: uint, scholar: principal }
  { read-authorized: bool }
)

;; Utility Functions for Data Validation and Checks

;; Determines if caller is the manuscript creator
(define-private (validate-creator-rights (manuscript-id uint) (creator principal))
  (match (map-get? manuscript-repository { manuscript-id: manuscript-id })
    manuscript-record (is-eq (get original-creator manuscript-record) creator)
    false
  )
)

;; Retrieves manuscript size from repository
(define-private (fetch-manuscript-size (manuscript-id uint))
  (default-to u0 
    (get content-byte-size 
      (map-get? manuscript-repository { manuscript-id: manuscript-id })
    )
  )
)

;; Verifies manuscript existence in vault
(define-private (manuscript-exists-check (manuscript-id uint))
  (is-some (map-get? manuscript-repository { manuscript-id: manuscript-id }))
)

;; Validates individual topic tag format
(define-private (validate-topic-tag (tag (string-ascii 40)))
  (and 
    (> (len tag) u0)
    (< (len tag) u41)
  )
)

;; Validates complete topic tags list structure
(define-private (validate-topic-tags-list (tags (list 8 (string-ascii 40))))
  (and
    (> (len tags) u0)
    (<= (len tags) u8)
    (is-eq (len (filter validate-topic-tag tags)) (len tags))
  )
)

;; Primary Manuscript Registration Interface
(define-public (vault-manuscript-registration (name (string-ascii 80)) (byte-size uint) (summary (string-ascii 256)) (tags (list 8 (string-ascii 40))))
  (let
    (
      (new-manuscript-id (+ (var-get manuscript-id-counter) u1))
    )
    ;; Comprehensive input validation protocol
    (asserts! (> (len name) u0) ERR_METADATA_INVALID)
    (asserts! (< (len name) u81) ERR_METADATA_INVALID)
    (asserts! (> byte-size u0) ERR_CONTENT_SIZE_BREACH)
    (asserts! (< byte-size u2000000000) ERR_CONTENT_SIZE_BREACH)
    (asserts! (> (len summary) u0) ERR_METADATA_INVALID)
    (asserts! (< (len summary) u257) ERR_METADATA_INVALID)
    (asserts! (validate-topic-tags-list tags) ERR_METADATA_INVALID)

    ;; Store manuscript in quantum vault
    (map-insert manuscript-repository
      { manuscript-id: new-manuscript-id }
      {
        manuscript-name: name,
        original-creator: tx-sender,
        content-byte-size: byte-size,
        creation-height: block-height,
        research-summary: summary,
        topic-tags: tags
      }
    )

    ;; Initialize creator access permissions
    (map-insert permission-matrix
      { manuscript-id: new-manuscript-id, scholar: tx-sender }
      { read-authorized: true }
    )

    ;; Increment vault counter
    (var-set manuscript-id-counter new-manuscript-id)
    (ok new-manuscript-id)
  )
)

;; Secondary Manuscript Cataloging Implementation
(define-public (archive-new-research (name (string-ascii 80)) (byte-size uint) (summary (string-ascii 256)) (tags (list 8 (string-ascii 40))))
  (let
    (
      (generated-id (+ (var-get manuscript-id-counter) u1))
    )
    ;; Input integrity verification suite
    (asserts! (> (len name) u0) ERR_METADATA_INVALID)
    (asserts! (< (len name) u81) ERR_METADATA_INVALID)
    (asserts! (> byte-size u0) ERR_CONTENT_SIZE_BREACH)
    (asserts! (< byte-size u2000000000) ERR_CONTENT_SIZE_BREACH)
    (asserts! (> (len summary) u0) ERR_METADATA_INVALID)
    (asserts! (< (len summary) u257) ERR_METADATA_INVALID)
    (asserts! (validate-topic-tags-list tags) ERR_METADATA_INVALID)

    ;; Archive manuscript in repository
    (map-insert manuscript-repository
      { manuscript-id: generated-id }
      {
        manuscript-name: name,
        original-creator: tx-sender,
        content-byte-size: byte-size,
        creation-height: block-height,
        research-summary: summary,
        topic-tags: tags
      }
    )

    ;; Establish author access rights
    (map-insert permission-matrix
      { manuscript-id: generated-id, scholar: tx-sender }
      { read-authorized: true }
    )

    ;; Update sequence counter
    (var-set manuscript-id-counter generated-id)
    (ok generated-id)
  )
)

;; Manuscript Metadata Modification Protocol
(define-public (modify-manuscript-properties (manuscript-id uint) (updated-name (string-ascii 80)) (updated-size uint) (updated-summary (string-ascii 256)) (updated-tags (list 8 (string-ascii 40))))
  (let
    (
      (current-record (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    ;; Verify manuscript presence in vault
    (asserts! (manuscript-exists-check manuscript-id) ERR_MANUSCRIPT_NOT_FOUND)
    ;; Authenticate creator privileges
    (asserts! (is-eq (get original-creator current-record) tx-sender) ERR_PERMISSION_DENIED)

    ;; Validate modification parameters
    (asserts! (> (len updated-name) u0) ERR_METADATA_INVALID)
    (asserts! (< (len updated-name) u81) ERR_METADATA_INVALID)
    (asserts! (> updated-size u0) ERR_CONTENT_SIZE_BREACH)
    (asserts! (< updated-size u2000000000) ERR_CONTENT_SIZE_BREACH)
    (asserts! (> (len updated-summary) u0) ERR_METADATA_INVALID)
    (asserts! (< (len updated-summary) u257) ERR_METADATA_INVALID)
    (asserts! (validate-topic-tags-list updated-tags) ERR_METADATA_INVALID)

    ;; Execute metadata update while preserving immutable attributes
    (map-set manuscript-repository
      { manuscript-id: manuscript-id }
      (merge current-record { 
        manuscript-name: updated-name, 
        content-byte-size: updated-size, 
        research-summary: updated-summary, 
        topic-tags: updated-tags 
      })
    )
    (ok true)
  )
)

;; Manuscript Removal Protocol
(define-public (purge-manuscript-record (manuscript-id uint))
  (let
    (
      (target-record (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    ;; Confirm manuscript existence
    (asserts! (manuscript-exists-check manuscript-id) ERR_MANUSCRIPT_NOT_FOUND)
    ;; Verify creator authorization
    (asserts! (is-eq (get original-creator target-record) tx-sender) ERR_PERMISSION_DENIED)

    ;; Execute manuscript deletion from vault
    (map-delete manuscript-repository { manuscript-id: manuscript-id })
    (ok true)
  )
)

;; Display Generation Interfaces

;; Constructs formatted manuscript presentation for client interface
(define-public (build-manuscript-display (manuscript-id uint))
  (let
    (
      (record-data (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    ;; Generate client display structure
    (ok {
      display-header: "Quantum Manuscript Details",
      manuscript-name: (get manuscript-name record-data),
      original-creator: (get original-creator record-data),
      research-summary: (get research-summary record-data),
      topic-tags: (get topic-tags record-data)
    })
  )
)

;; Produces structured manuscript view for rendering
(define-public (construct-manuscript-view (manuscript-id uint))
  (let
    (
      (vault-record (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    ;; Build comprehensive view structure
    (ok {
      name: (get manuscript-name vault-record),
      creator: (get original-creator vault-record),
      size: (get content-byte-size vault-record),
      summary: (get research-summary vault-record),
      tags: (get topic-tags vault-record)
    })
  )
)

;; Optimized Data Retrieval Functions

;; Lightweight manuscript information extraction
(define-public (fetch-manuscript-essentials (manuscript-id uint))
  (let
    (
      (vault-data (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    ;; Return core information for efficient processing
    (ok {
      manuscript-name: (get manuscript-name vault-data),
      original-creator: (get original-creator vault-data),
      content-byte-size: (get content-byte-size vault-data)
    })
  )
)
;; Optimized function delivers essential manuscript data with minimal computational overhead

;; Minimal manuscript data retrieval for maximum efficiency
(define-public (fetch-manuscript-core (manuscript-id uint))
  (let
    (
      (core-data (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    ;; Return only critical identification data for performance optimization
    (ok {
      manuscript-name: (get manuscript-name core-data),
      original-creator: (get original-creator core-data)
    })
  )
)
;; High-performance function provides minimal identification details

;; Dedicated summary extraction interface
(define-public (extract-manuscript-summary (manuscript-id uint))
  (let
    (
      (summary-data (unwrap! (map-get? manuscript-repository { manuscript-id: manuscript-id }) ERR_MANUSCRIPT_NOT_FOUND))
    )
    (ok (get research-summary summary-data))
  )
)

;; Manuscript Submission Validation Framework
(define-public (verify-submission-parameters (name (string-ascii 80)) (byte-size uint) (summary (string-ascii 256)) (tags (list 8 (string-ascii 40))))
  (begin
    ;; Validate manuscript name constraints
    (asserts! (> (len name) u0) ERR_METADATA_INVALID)
    (asserts! (< (len name) u81) ERR_METADATA_INVALID)

    ;; Validate content size boundaries
    (asserts! (> byte-size u0) ERR_CONTENT_SIZE_BREACH)
    (asserts! (< byte-size u2000000000) ERR_CONTENT_SIZE_BREACH)

    ;; Validate summary length requirements
    (asserts! (> (len summary) u0) ERR_METADATA_INVALID)
    (asserts! (< (len summary) u257) ERR_METADATA_INVALID)

    ;; Validate topic tags format compliance
    (asserts! (validate-topic-tags-list tags) ERR_METADATA_INVALID)

    ;; All validation checks completed successfully
    (ok true)
  )
)

