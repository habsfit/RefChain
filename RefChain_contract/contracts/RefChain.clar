;; title: RefChain - Public Referendum Infrastructure
;; version: 1.0.0
;; summary: Decentralized referendum system with oracle-verified eligibility and on-chain execution
;; description: This contract enables the creation and management of public referendums with
;;              oracle-based voter eligibility verification and automatic on-chain execution
;;              of approved ballot measures.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-not-eligible (err u106))
(define-constant err-referendum-closed (err u107))
(define-constant err-referendum-active (err u108))
(define-constant err-not-oracle (err u109))
(define-constant err-quorum-not-met (err u110))
(define-constant err-execution-failed (err u111))

;; Referendum status constants
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-closed u2)
(define-constant status-executed u3)
(define-constant status-rejected u4)

;; data vars
;;
(define-data-var referendum-nonce uint u0)
(define-data-var oracle-address (optional principal) none)

;; data maps
;;

;; Store referendum data
(define-map referendums
  { referendum-id: uint }
  {
    title: (string-ascii 256),
    description: (string-ascii 1024),
    proposer: principal,
    created-at: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    yes-votes: uint,
    no-votes: uint,
    quorum-threshold: uint,
    execution-payload: (optional (buff 1024))
  }
)

;; Track voter eligibility (oracle-verified)
(define-map voter-eligibility
  { voter: principal, referendum-id: uint }
  { eligible: bool, verified-at: uint }
)

;; Track votes cast
(define-map votes
  { voter: principal, referendum-id: uint }
  { vote: bool, voted-at: uint }
)

;; Track oracle verifiers
(define-map authorized-oracles
  { oracle: principal }
  { authorized: bool, added-at: uint }
)

;; public functions
;;

;; Create a new referendum
(define-public (create-referendum
    (title (string-ascii 256))
    (description (string-ascii 1024))
    (start-block uint)
    (end-block uint)
    (quorum-threshold uint)
    (execution-payload (optional (buff 1024))))
  (let
    (
      (referendum-id (var-get referendum-nonce))
    )
    ;; Validation checks
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (> start-block stacks-block-height) err-invalid-params)
    (asserts! (> end-block start-block) err-invalid-params)
    (asserts! (and (>= quorum-threshold u1) (<= quorum-threshold u100)) err-invalid-params)

    ;; Store referendum
    (map-set referendums
      { referendum-id: referendum-id }
      {
        title: title,
        description: description,
        proposer: tx-sender,
        created-at: stacks-block-height,
        start-block: start-block,
        end-block: end-block,
        status: status-pending,
        yes-votes: u0,
        no-votes: u0,
        quorum-threshold: quorum-threshold,
        execution-payload: execution-payload
      }
    )

    ;; Increment nonce
    (var-set referendum-nonce (+ referendum-id u1))

    (ok referendum-id)
  )
)

;; Oracle verifies voter eligibility for a referendum
(define-public (verify-voter-eligibility
    (voter principal)
    (referendum-id uint)
    (eligible bool))
  (let
    (
      (oracle-status (default-to { authorized: false, added-at: u0 }
                      (map-get? authorized-oracles { oracle: tx-sender })))
    )
    ;; Check if caller is authorized oracle
    (asserts! (get authorized oracle-status) err-not-oracle)

    ;; Check referendum exists
    (asserts! (is-some (map-get? referendums { referendum-id: referendum-id })) err-not-found)

    ;; Set voter eligibility
    (map-set voter-eligibility
      { voter: voter, referendum-id: referendum-id }
      { eligible: eligible, verified-at: stacks-block-height }
    )

    (ok true)
  )
)

;; Batch verify multiple voters for efficiency
(define-public (batch-verify-voters
    (voters (list 100 { voter: principal, referendum-id: uint, eligible: bool })))
  (let
    (
      (oracle-status (default-to { authorized: false, added-at: u0 }
                      (map-get? authorized-oracles { oracle: tx-sender })))
    )
    ;; Check if caller is authorized oracle
    (asserts! (get authorized oracle-status) err-not-oracle)

    ;; Process each voter
    (ok (map process-voter-verification voters))
  )
)

;; Cast a vote on a referendum
(define-public (cast-vote (referendum-id uint) (vote-yes bool))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) err-not-found))
      (eligibility (default-to { eligible: false, verified-at: u0 }
                    (map-get? voter-eligibility { voter: tx-sender, referendum-id: referendum-id })))
      (existing-vote (map-get? votes { voter: tx-sender, referendum-id: referendum-id }))
    )
    ;; Check voter is eligible
    (asserts! (get eligible eligibility) err-not-eligible)

    ;; Check hasn't already voted
    (asserts! (is-none existing-vote) err-already-voted)

    ;; Check referendum is active
    (asserts! (>= stacks-block-height (get start-block referendum)) err-referendum-closed)
    (asserts! (< stacks-block-height (get end-block referendum)) err-referendum-closed)
    (asserts! (is-eq (get status referendum) status-active) err-referendum-closed)

    ;; Record vote
    (map-set votes
      { voter: tx-sender, referendum-id: referendum-id }
      { vote: vote-yes, voted-at: stacks-block-height }
    )

    ;; Update vote counts
    (map-set referendums
      { referendum-id: referendum-id }
      (merge referendum {
        yes-votes: (if vote-yes (+ (get yes-votes referendum) u1) (get yes-votes referendum)),
        no-votes: (if vote-yes (get no-votes referendum) (+ (get no-votes referendum) u1))
      })
    )

    (ok true)
  )
)

;; Activate a referendum when start-block is reached
(define-public (activate-referendum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) err-not-found))
    )
    ;; Check referendum is pending
    (asserts! (is-eq (get status referendum) status-pending) err-invalid-params)

    ;; Check start block has been reached
    (asserts! (>= stacks-block-height (get start-block referendum)) err-invalid-params)

    ;; Activate referendum
    (map-set referendums
      { referendum-id: referendum-id }
      (merge referendum { status: status-active })
    )

    (ok true)
  )
)

;; Close a referendum after end-block
(define-public (close-referendum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) err-not-found))
      (total-votes (+ (get yes-votes referendum) (get no-votes referendum)))
      (yes-percentage (if (> total-votes u0)
                        (/ (* (get yes-votes referendum) u100) total-votes)
                        u0))
    )
    ;; Check referendum is active
    (asserts! (is-eq (get status referendum) status-active) err-referendum-active)

    ;; Check end block has been reached
    (asserts! (>= stacks-block-height (get end-block referendum)) err-invalid-params)

    ;; Determine if quorum was met and vote passed
    (let
      (
        (new-status (if (and (>= yes-percentage (get quorum-threshold referendum)) (> total-votes u0))
                      status-closed
                      status-rejected))
      )
      ;; Update referendum status
      (map-set referendums
        { referendum-id: referendum-id }
        (merge referendum { status: new-status })
      )

      (ok { passed: (is-eq new-status status-closed), total-votes: total-votes, yes-votes: (get yes-votes referendum) })
    )
  )
)

;; Execute approved referendum with payload
(define-public (execute-referendum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) err-not-found))
    )
    ;; Check referendum is closed and approved
    (asserts! (is-eq (get status referendum) status-closed) err-invalid-params)

    ;; Check execution payload exists
    (asserts! (is-some (get execution-payload referendum)) err-invalid-params)

    ;; Mark as executed
    (map-set referendums
      { referendum-id: referendum-id }
      (merge referendum { status: status-executed })
    )

    ;; Note: Actual execution logic would depend on the payload format
    ;; This could trigger other contract calls, parameter updates, etc.
    (ok true)
  )
)

;; Admin: Add authorized oracle
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set authorized-oracles
      { oracle: oracle }
      { authorized: true, added-at: stacks-block-height }
    )

    (ok true)
  )
)

;; Admin: Remove oracle authorization
(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set authorized-oracles
      { oracle: oracle }
      { authorized: false, added-at: stacks-block-height }
    )

    (ok true)
  )
)

;; read only functions
;;

;; Get referendum details
(define-read-only (get-referendum (referendum-id uint))
  (ok (map-get? referendums { referendum-id: referendum-id }))
)

;; Get voter eligibility status
(define-read-only (get-voter-eligibility (voter principal) (referendum-id uint))
  (ok (map-get? voter-eligibility { voter: voter, referendum-id: referendum-id }))
)

;; Get vote record
(define-read-only (get-vote (voter principal) (referendum-id uint))
  (ok (map-get? votes { voter: voter, referendum-id: referendum-id }))
)

;; Check if address is authorized oracle
(define-read-only (is-authorized-oracle (oracle principal))
  (ok (default-to false (get authorized (map-get? authorized-oracles { oracle: oracle }))))
)

;; Get current referendum count
(define-read-only (get-referendum-count)
  (ok (var-get referendum-nonce))
)

;; Get referendum results
(define-read-only (get-referendum-results (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) err-not-found))
      (total-votes (+ (get yes-votes referendum) (get no-votes referendum)))
      (yes-percentage (if (> total-votes u0)
                        (/ (* (get yes-votes referendum) u100) total-votes)
                        u0))
    )
    (ok {
      yes-votes: (get yes-votes referendum),
      no-votes: (get no-votes referendum),
      total-votes: total-votes,
      yes-percentage: yes-percentage,
      quorum-met: (>= yes-percentage (get quorum-threshold referendum)),
      status: (get status referendum)
    })
  )
)

;; private functions
;;

;; Helper function for batch verification
(define-private (process-voter-verification (voter-data { voter: principal, referendum-id: uint, eligible: bool }))
  (begin
    (map-set voter-eligibility
      { voter: (get voter voter-data), referendum-id: (get referendum-id voter-data) }
      { eligible: (get eligible voter-data), verified-at: stacks-block-height }
    )
    true
  )
)
