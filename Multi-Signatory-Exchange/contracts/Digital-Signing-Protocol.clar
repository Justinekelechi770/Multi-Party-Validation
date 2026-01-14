;; Multi-Party Digital Agreement Contract
;; A comprehensive blockchain-based platform for creating, managing, and executing
;; legally-binding digital agreements with multiple signatories. Features include
;; automated escrow services, complete version control with audit trails, flexible
;; participant management, and state-based workflow enforcement for secure business transactions.

;; The contract owner principal is established at deployment time
(define-constant contract-administrator tx-sender)

;; Business logic and operational constraints
(define-constant maximum-allowed-signatories u10)
(define-constant minimum-agreement-duration-in-blocks u86400)
(define-constant maximum-platform-fee-in-basis-points u1000)
(define-constant minimum-administrative-duration-blocks u3600)

;; Authorization and state management error codes
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u102))
(define-constant ERR-INVALID-STATE (err u103))
(define-constant ERR-ALREADY-SIGNED (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-AGREEMENT-EXPIRED (err u106))
(define-constant ERR-INSUFFICIENT-BALANCE (err u107))
(define-constant ERR-INVALID-PARTICIPANT (err u108))
(define-constant ERR-AGREEMENT-FINALIZED (err u109))
(define-constant ERR-INVALID-REVISION (err u110))

;; Input validation error codes
(define-constant ERR-INVALID-TITLE (err u400))
(define-constant ERR-INVALID-PARTICIPANTS-COUNT (err u401))
(define-constant ERR-TOO-MANY-PARTICIPANTS (err u402))
(define-constant ERR-INVALID-REQUIRED-SIGNATURES (err u403))
(define-constant ERR-SIGNATURES-EXCEED-PARTICIPANTS (err u404))
(define-constant ERR-DURATION-TOO-SHORT (err u405))
(define-constant ERR-FEE-TOO-HIGH (err u500))
(define-constant ERR-DURATION-TOO-SHORT-ADMIN (err u501))
(define-constant ERR-INVALID-DESCRIPTION (err u502))
(define-constant ERR-INVALID-TERMS (err u503))
(define-constant ERR-INVALID-SIGNATURE (err u504))
(define-constant ERR-INVALID-CHANGE-DESCRIPTION (err u505))

;; Agreement lifecycle state constants
(define-constant agreement-state-draft u1)
(define-constant agreement-state-negotiating u2)
(define-constant agreement-state-awaiting-signatures u3)
(define-constant agreement-state-partially-executed u4)
(define-constant agreement-state-fully-executed u5)
(define-constant agreement-state-fulfilled u6)
(define-constant agreement-state-cancelled u7)
(define-constant agreement-state-expired u8)

;; Global platform configuration state variables
(define-data-var total-agreements-created uint u0)
(define-data-var current-platform-fee-basis-points uint u250)
(define-data-var minimum-agreement-duration uint minimum-agreement-duration-in-blocks)

;; Primary agreement storage mapping containing all core agreement metadata
(define-map agreements
  uint
  {
    originator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    signatories: (list 10 principal),
    signatures-required: uint,
    signatures-collected: uint,
    lifecycle-state: uint,
    total-value: uint,
    created-at-block: uint,
    expires-at-block: uint,
    current-version: uint,
    execution-deadline: uint
  }
)

;; Participant metadata and authorization tracking for each agreement
(define-map agreement-participants
  { agreement-id: uint, participant: principal }
  {
    has-signed: bool,
    signed-at-block: uint,
    role-description: (string-ascii 50),
    can-edit: bool
  }
)

;; Legal document content repository indexed by agreement identifier
(define-map legal-documents
  uint
  {
    content-hash: (buff 32),
    terms-text: (string-ascii 1000),
    author: principal,
    created-at-block: uint,
    is-current: bool
  }
)

;; Complete version control history for document revisions
(define-map document-revisions
  { agreement-id: uint, version: uint }
  {
    content-hash: (buff 32),
    revised-by: principal,
    revised-at-block: uint,
    change-description: (string-ascii 200),
    approved-by: (list 10 principal)
  }
)

;; Cryptographic signature storage for participant authentication
(define-map participant-signatures
  { agreement-id: uint, signatory: principal }
  {
    signature-bytes: (buff 64),
    timestamp: uint,
    document-version: uint
  }
)

;; Escrow balance tracking per participant per agreement
(define-map escrow-balances
  { agreement-id: uint, depositor: principal }
  uint
)

;; Platform-wide analytics and metrics collection
(define-map usage-statistics
  (string-ascii 30)
  uint
)

;; Validates that description text meets minimum and maximum length requirements
(define-private (validate-description-length (text (string-ascii 500)))
  (and (> (len text) u0) (<= (len text) u500))
)

;; Ensures monetary values are non-negative and within acceptable bounds
(define-private (validate-monetary-value (amount uint))
  (and (>= amount u0) (<= amount u340282366920938463463374607431768211455))
)

;; Validates legal terms text format and length constraints
(define-private (validate-terms-content (terms (string-ascii 1000)))
  (and (> (len terms) u0) (<= (len terms) u1000))
)

;; Ensures revision change summaries are properly formatted and within bounds
(define-private (validate-change-summary (summary (string-ascii 200)))
  (and (> (len summary) u0) (<= (len summary) u200))
)

;; Validates cryptographic signature data format requirements
(define-private (validate-signature-format (signature (buff 64)))
  (is-eq (len signature) u64)
)

;; Confirms payment amounts are positive and within acceptable limits
(define-private (validate-payment-amount (amount uint))
  (and (> amount u0) (<= amount u340282366920938463463374607431768211455))
)

;; Verifies that transaction sender is the agreement creator
(define-private (is-creator (agreement-id uint))
  (match (map-get? agreements agreement-id)
    agreement (is-eq tx-sender (get originator agreement))
    false
  )
)

;; Confirms that given address is registered as agreement participant
(define-private (is-registered-participant (agreement-id uint) (address principal))
  (is-some (map-get? agreement-participants { agreement-id: agreement-id, participant: address }))
)

;; Checks if sender has modification privileges for the agreement
(define-private (has-edit-permission (agreement-id uint))
  (match (map-get? agreement-participants { agreement-id: agreement-id, participant: tx-sender })
    participant (get can-edit participant)
    false
  )
)

;; Returns the current blockchain block height for timestamping
(define-private (get-current-block)
  block-height
)

;; Determines if agreement has exceeded its expiration deadline
(define-private (has-expired (agreement-id uint))
  (match (map-get? agreements agreement-id)
    agreement (> (get-current-block) (get expires-at-block agreement))
    false
  )
)

;; Computes platform service fee based on configured basis points
(define-private (compute-service-fee (base-value uint))
  (/ (* base-value (var-get current-platform-fee-basis-points)) u10000)
)

;; Updates platform analytics counter by specified increment
(define-private (update-metric (metric-key (string-ascii 30)) (increment uint))
  (let ((current-count (default-to u0 (map-get? usage-statistics metric-key))))
    (map-set usage-statistics metric-key (+ current-count increment))
  )
)

;; Initializes a new multi-party agreement with complete validation and setup
(define-public (initiate-agreement 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (participant-addresses (list 10 principal))
  (required-signature-count uint)
  (monetary-value uint)
  (duration-in-blocks uint)
  (legal-terms (string-ascii 1000))
)
  (let 
    (
      (new-agreement-id (+ (var-get total-agreements-created) u1))
      (creation-block (get-current-block))
      (expiration-block (+ creation-block duration-in-blocks))
      (document-hash (sha256 (unwrap-panic (to-consensus-buff? legal-terms))))
      (total-participants (len participant-addresses))
    )
    ;; Comprehensive input validation
    (asserts! (> (len title) u0) ERR-INVALID-TITLE)
    (asserts! (validate-description-length description) ERR-INVALID-DESCRIPTION)
    (asserts! (> total-participants u0) ERR-INVALID-PARTICIPANTS-COUNT)
    (asserts! (<= total-participants maximum-allowed-signatories) ERR-TOO-MANY-PARTICIPANTS)
    (asserts! (> required-signature-count u0) ERR-INVALID-REQUIRED-SIGNATURES)
    (asserts! (<= required-signature-count total-participants) ERR-SIGNATURES-EXCEED-PARTICIPANTS)
    (asserts! (>= duration-in-blocks (var-get minimum-agreement-duration)) ERR-DURATION-TOO-SHORT)
    (asserts! (validate-monetary-value monetary-value) ERR-INVALID-AMOUNT)
    (asserts! (validate-terms-content legal-terms) ERR-INVALID-TERMS)
    
    ;; Create primary agreement record
    (map-set agreements new-agreement-id
      {
        originator: tx-sender,
        title: title,
        description: description,
        signatories: participant-addresses,
        signatures-required: required-signature-count,
        signatures-collected: u0,
        lifecycle-state: agreement-state-draft,
        total-value: monetary-value,
        created-at-block: creation-block,
        expires-at-block: expiration-block,
        current-version: u0,
        execution-deadline: (+ expiration-block u86400)
      }
    )
    
    ;; Store initial legal document version
    (map-set legal-documents new-agreement-id
      {
        content-hash: document-hash,
        terms-text: legal-terms,
        author: tx-sender,
        created-at-block: creation-block,
        is-current: true
      }
    )
    
    ;; Register all participants with initial permissions
    (try! (fold initialize-participant participant-addresses (ok new-agreement-id)))
    
    ;; Update global state counters
    (var-set total-agreements-created new-agreement-id)
    (update-metric "total-agreements" u1)
    
    (ok new-agreement-id)
  )
)

;; Creates participant record with appropriate permissions for agreement
(define-private (initialize-participant (address principal) (result (response uint uint)))
  (match result
    agreement-id
    (begin
      (map-set agreement-participants 
        { agreement-id: agreement-id, participant: address }
        {
          has-signed: false,
          signed-at-block: u0,
          role-description: "participant",
          can-edit: (is-eq address tx-sender)
        }
      )
      (ok agreement-id)
    )
    error-code (err error-code)
  )
)

;; Updates the lifecycle state of an agreement with validation
(define-public (transition-state (agreement-id uint) (new-state uint))
  (let ((agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND)))
    (asserts! (is-creator agreement-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-state u8) ERR-INVALID-STATE)
    
    (map-set agreements agreement-id
      (merge agreement { lifecycle-state: new-state })
    )
    (ok true)
  )
)

;; Creates new document revision with change tracking and validation
(define-public (create-revision 
  (agreement-id uint)
  (updated-terms (string-ascii 1000))
  (change-notes (string-ascii 200))
)
  (let 
    (
      (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
      (current-doc-version (get current-version agreement))
      (next-version (+ current-doc-version u1))
      (new-content-hash (sha256 (unwrap-panic (to-consensus-buff? updated-terms))))
    )
    (asserts! (has-edit-permission agreement-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (has-expired agreement-id)) ERR-AGREEMENT-EXPIRED)
    (asserts! (< (get lifecycle-state agreement) agreement-state-fully-executed) ERR-AGREEMENT-FINALIZED)
    (asserts! (validate-terms-content updated-terms) ERR-INVALID-TERMS)
    (asserts! (validate-change-summary change-notes) ERR-INVALID-CHANGE-DESCRIPTION)
    
    ;; Record revision in version history
    (map-set document-revisions 
      { agreement-id: agreement-id, version: next-version }
      {
        content-hash: new-content-hash,
        revised-by: tx-sender,
        revised-at-block: (get-current-block),
        change-description: change-notes,
        approved-by: (list tx-sender)
      }
    )
    
    ;; Update agreement metadata with new version
    (map-set agreements agreement-id
      (merge agreement 
        { 
          current-version: next-version,
          signatures-collected: u0,
          lifecycle-state: agreement-state-negotiating
        }
      )
    )
    
    ;; Update legal document storage
    (map-set legal-documents agreement-id
      {
        content-hash: new-content-hash,
        terms-text: updated-terms,
        author: tx-sender,
        created-at-block: (get-current-block),
        is-current: true
      }
    )
    
    ;; Reset signature status for all participants
    (try! (fold clear-participant-signature (get signatories agreement) (ok agreement-id)))
    
    (ok next-version)
  )
)

;; Clears signature status for participant when document is revised
(define-private (clear-participant-signature (address principal) (result (response uint uint)))
  (match result
    agreement-id
    (begin
      (map-set agreement-participants 
        { agreement-id: agreement-id, participant: address }
        (merge 
          (default-to 
            { has-signed: false, signed-at-block: u0, role-description: "participant", can-edit: false }
            (map-get? agreement-participants { agreement-id: agreement-id, participant: address })
          )
          { has-signed: false, signed-at-block: u0 }
        )
      )
      (ok agreement-id)
    )
    error-code (err error-code)
  )
)

;; Records cryptographic signature from authorized participant
(define-public (add-signature (agreement-id uint) (signature (buff 64)))
  (let 
    (
      (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
      (participant (unwrap! 
        (map-get? agreement-participants { agreement-id: agreement-id, participant: tx-sender })
        ERR-INVALID-PARTICIPANT
      ))
      (current-signatures (get signatures-collected agreement))
      (required-signatures (get signatures-required agreement))
    )
    (asserts! (not (get has-signed participant)) ERR-ALREADY-SIGNED)
    (asserts! (not (has-expired agreement-id)) ERR-AGREEMENT-EXPIRED)
    (asserts! (>= (get lifecycle-state agreement) agreement-state-awaiting-signatures) ERR-INVALID-STATE)
    (asserts! (validate-signature-format signature) ERR-INVALID-SIGNATURE)
    
    ;; Store cryptographic signature with metadata
    (map-set participant-signatures
      { agreement-id: agreement-id, signatory: tx-sender }
      {
        signature-bytes: signature,
        timestamp: (get-current-block),
        document-version: (get current-version agreement)
      }
    )
    
    ;; Update participant signing status
    (map-set agreement-participants
      { agreement-id: agreement-id, participant: tx-sender }
      (merge participant 
        { 
          has-signed: true, 
          signed-at-block: (get-current-block) 
        }
      )
    )
    
    ;; Update agreement with new signature count and state
    (let ((new-signature-count (+ current-signatures u1)))
      (map-set agreements agreement-id
        (merge agreement 
          { 
            signatures-collected: new-signature-count,
            lifecycle-state: (if (>= new-signature-count required-signatures)
                       agreement-state-fully-executed
                       agreement-state-partially-executed)
          }
        )
      )
      
      (update-metric "total-signatures" u1)
      
      (ok new-signature-count)
    )
  )
)

;; Deposits funds into secure escrow for agreement execution
(define-public (deposit-to-escrow (agreement-id uint))
  (let 
    (
      (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
      (deposit-amount (get total-value agreement))
    )
    (asserts! (is-registered-participant agreement-id tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> deposit-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get lifecycle-state agreement) agreement-state-fully-executed) ERR-INVALID-STATE)
    
    ;; Execute fund transfer to contract
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    
    ;; Record escrow deposit for participant
    (map-set escrow-balances
      { agreement-id: agreement-id, depositor: tx-sender }
      deposit-amount
    )
    
    (update-metric "escrow-deposits" u1)
    (ok true)
  )
)

;; Completes agreement execution and distributes escrowed funds
(define-public (execute-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND)))
    (asserts! (is-creator agreement-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get lifecycle-state agreement) agreement-state-fully-executed) ERR-INVALID-STATE)
    (asserts! (not (has-expired agreement-id)) ERR-AGREEMENT-EXPIRED)
    
    ;; Process payment distribution with fee deduction
    (let 
      (
        (gross-amount (get total-value agreement))
        (service-fee (compute-service-fee gross-amount))
        (net-payment (- gross-amount service-fee))
      )
      (and (> service-fee u0)
           (try! (as-contract (stx-transfer? service-fee tx-sender contract-administrator))))
      
      ;; Transfer net proceeds to agreement originator
      (and (> net-payment u0)
           (try! (as-contract (stx-transfer? net-payment tx-sender (get originator agreement)))))
    )
    
    ;; Update agreement to fulfilled state
    (map-set agreements agreement-id
      (merge agreement { lifecycle-state: agreement-state-fulfilled })
    )
    
    (update-metric "completed-agreements" u1)
    (ok true)
  )
)

;; Cancels agreement before full execution with validation
(define-public (terminate-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND)))
    (asserts! (is-creator agreement-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (< (get lifecycle-state agreement) agreement-state-fully-executed) ERR-AGREEMENT-FINALIZED)
    
    (map-set agreements agreement-id
      (merge agreement { lifecycle-state: agreement-state-cancelled })
    )
    
    (ok true)
  )
)

;; Retrieves complete agreement metadata and status
(define-read-only (fetch-agreement (agreement-id uint))
  (map-get? agreements agreement-id)
)

;; Retrieves legal document content for agreement
(define-read-only (fetch-legal-document (agreement-id uint))
  (map-get? legal-documents agreement-id)
)

;; Retrieves participant metadata and signing status
(define-read-only (fetch-participant-info (agreement-id uint) (address principal))
  (map-get? agreement-participants { agreement-id: agreement-id, participant: address })
)

;; Retrieves stored cryptographic signature for participant
(define-read-only (fetch-signature (agreement-id uint) (address principal))
  (map-get? participant-signatures { agreement-id: agreement-id, signatory: address })
)

;; Retrieves specific document revision from version history
(define-read-only (fetch-revision (agreement-id uint) (version uint))
  (map-get? document-revisions { agreement-id: agreement-id, version: version })
)

;; Retrieves escrow balance for specific depositor
(define-read-only (fetch-escrow-balance (agreement-id uint) (address principal))
  (map-get? escrow-balances { agreement-id: agreement-id, depositor: address })
)

;; Retrieves platform usage statistic by metric name
(define-read-only (fetch-usage-metric (metric (string-ascii 30)))
  (map-get? usage-statistics metric)
)

;; Returns total count of agreements created on platform
(define-read-only (get-total-agreements)
  (var-get total-agreements-created)
)

;; Determines if agreement meets all criteria for execution
(define-read-only (is-executable (agreement-id uint))
  (match (map-get? agreements agreement-id)
    agreement
    (and 
      (is-eq (get lifecycle-state agreement) agreement-state-fully-executed)
      (not (has-expired agreement-id))
    )
    false
  )
)

;; Updates platform service fee percentage (administrator only)
(define-public (set-platform-fee (new-fee-basis-points uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-OWNER-ONLY)
    (asserts! (<= new-fee-basis-points maximum-platform-fee-in-basis-points) ERR-FEE-TOO-HIGH)
    (var-set current-platform-fee-basis-points new-fee-basis-points)
    (ok true)
  )
)

;; Updates minimum agreement duration requirement (administrator only)
(define-public (set-minimum-duration (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-OWNER-ONLY)
    (asserts! (>= new-minimum minimum-administrative-duration-blocks) ERR-DURATION-TOO-SHORT-ADMIN)
    (var-set minimum-agreement-duration new-minimum)
    (ok true)
  )
)

;; Withdraws accumulated platform service fees (administrator only)
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-OWNER-ONLY)
    (asserts! (validate-payment-amount amount) ERR-INVALID-AMOUNT)
    (as-contract (stx-transfer? amount tx-sender contract-administrator))
  )
)

;; Emergency termination override function (administrator only)
(define-public (force-cancel (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender contract-administrator) ERR-OWNER-ONLY)
    (asserts! (> agreement-id u0) ERR-INVALID-STATE)
    (asserts! (<= agreement-id (var-get total-agreements-created)) ERR-NOT-FOUND)
    
    (map-set agreements agreement-id
      (merge agreement { lifecycle-state: agreement-state-cancelled })
    )
    (ok true)
  )
)