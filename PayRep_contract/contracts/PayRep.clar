;; title: PayRep
;; version: 1.0.0
;; summary: On-chain reputation scoring protocol for payment processing addresses
;; description: A protocol that mints reputation scores for payment processors,
;;              leveraging oracle data to assess service reliability.

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-REGISTERED (err u101))
(define-constant ERR-NOT-REGISTERED (err u102))
(define-constant ERR-INVALID-SCORE (err u103))
(define-constant ERR-ORACLE-NOT-AUTHORIZED (err u104))
(define-constant ERR-INVALID-PROCESSOR (err u105))
(define-constant ERR-COOLDOWN-ACTIVE (err u106))
(define-constant ERR-SCORE-LOCKED (err u107))

;; Score boundaries
(define-constant MIN-SCORE u0)
(define-constant MAX-SCORE u1000)
(define-constant INITIAL-SCORE u500)

;; Time constants (in blocks)
(define-constant UPDATE-COOLDOWN u144) ;; ~24 hours at 10 min blocks
(define-constant SCORE-LOCK-PERIOD u1008) ;; ~7 days

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Oracle fee for score updates
(define-data-var oracle-fee uint u100000) ;; 0.1 STX in microSTX

;; Total registered processors
(define-data-var total-processors uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Authorized oracles that can submit reputation data
(define-map authorized-oracles principal bool)

;; Payment processor registration and reputation data
(define-map processor-reputation
  principal
  {
    score: uint,
    total-transactions: uint,
    successful-transactions: uint,
    last-update-block: uint,
    registration-block: uint,
    is-active: bool,
    locked-until: uint
  }
)

;; Historical score records for audit trail
(define-map score-history
  { processor: principal, update-id: uint }
  {
    old-score: uint,
    new-score: uint,
    oracle: principal,
    block-height: uint,
    reason: (string-ascii 64)
  }
)

;; Track number of score updates per processor
(define-map processor-update-count principal uint)

;; Reputation badges/tiers
(define-map processor-badges
  principal
  {
    tier: (string-ascii 20),
    earned-at-block: uint
  }
)

;; ============================================
;; AUTHORIZATION FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is authorized oracle
(define-private (is-authorized-oracle (oracle principal))
  (default-to false (map-get? authorized-oracles oracle))
)

;; ============================================
;; ADMIN FUNCTIONS
;; ============================================

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Add authorized oracle
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set authorized-oracles oracle true)
    (print { event: "oracle-added", oracle: oracle })
    (ok true)
  )
)

;; Remove authorized oracle
(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-delete authorized-oracles oracle)
    (print { event: "oracle-removed", oracle: oracle })
    (ok true)
  )
)

;; Update oracle fee
(define-public (set-oracle-fee (new-fee uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set oracle-fee new-fee)
    (print { event: "fee-updated", new-fee: new-fee })
    (ok true)
  )
)

;; ============================================
;; PROCESSOR REGISTRATION
;; ============================================

;; Register a new payment processor
(define-public (register-processor)
  (let
    (
      (caller tx-sender)
      (current-count (var-get total-processors))
    )
    (asserts! (is-none (map-get? processor-reputation caller)) ERR-ALREADY-REGISTERED)
    (map-set processor-reputation caller
      {
        score: INITIAL-SCORE,
        total-transactions: u0,
        successful-transactions: u0,
        last-update-block: stacks-block-height,
        registration-block: stacks-block-height,
        is-active: true,
        locked-until: u0
      }
    )
    (map-set processor-update-count caller u0)
    (var-set total-processors (+ current-count u1))
    (print {
      event: "processor-registered",
      processor: caller,
      initial-score: INITIAL-SCORE,
      block: stacks-block-height
    })
    (ok INITIAL-SCORE)
  )
)

;; Deactivate processor (self or admin)
(define-public (deactivate-processor (processor principal))
  (let
    (
      (rep-data (unwrap! (map-get? processor-reputation processor) ERR-NOT-REGISTERED))
    )
    (asserts! (or (is-eq tx-sender processor) (is-contract-owner)) ERR-NOT-AUTHORIZED)
    (map-set processor-reputation processor
      (merge rep-data { is-active: false })
    )
    (print { event: "processor-deactivated", processor: processor })
    (ok true)
  )
)

;; Reactivate processor (admin only)
(define-public (reactivate-processor (processor principal))
  (let
    (
      (rep-data (unwrap! (map-get? processor-reputation processor) ERR-NOT-REGISTERED))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set processor-reputation processor
      (merge rep-data { is-active: true })
    )
    (print { event: "processor-reactivated", processor: processor })
    (ok true)
  )
)

;; ============================================
;; ORACLE SCORE UPDATES
;; ============================================

;; Submit reputation score update from oracle
(define-public (submit-score-update
    (processor principal)
    (new-score uint)
    (transactions-processed uint)
    (successful-count uint)
    (reason (string-ascii 64)))
  (let
    (
      (oracle tx-sender)
      (rep-data (unwrap! (map-get? processor-reputation processor) ERR-NOT-REGISTERED))
      (current-score (get score rep-data))
      (last-update (get last-update-block rep-data))
      (update-count (default-to u0 (map-get? processor-update-count processor)))
      (locked-until (get locked-until rep-data))
    )
    ;; Verify oracle is authorized
    (asserts! (is-authorized-oracle oracle) ERR-ORACLE-NOT-AUTHORIZED)
    ;; Verify score is within valid range
    (asserts! (and (>= new-score MIN-SCORE) (<= new-score MAX-SCORE)) ERR-INVALID-SCORE)
    ;; Check cooldown period
    (asserts! (>= stacks-block-height (+ last-update UPDATE-COOLDOWN)) ERR-COOLDOWN-ACTIVE)
    ;; Check if score is locked
    (asserts! (>= stacks-block-height locked-until) ERR-SCORE-LOCKED)

    ;; Record score history
    (map-set score-history
      { processor: processor, update-id: update-count }
      {
        old-score: current-score,
        new-score: new-score,
        oracle: oracle,
        block-height: stacks-block-height,
        reason: reason
      }
    )

    ;; Update processor reputation
    (map-set processor-reputation processor
      (merge rep-data {
        score: new-score,
        total-transactions: (+ (get total-transactions rep-data) transactions-processed),
        successful-transactions: (+ (get successful-transactions rep-data) successful-count),
        last-update-block: stacks-block-height
      })
    )

    ;; Increment update count
    (map-set processor-update-count processor (+ update-count u1))

    ;; Update badge tier
    (update-badge-tier processor new-score)

    (print {
      event: "score-updated",
      processor: processor,
      oracle: oracle,
      old-score: current-score,
      new-score: new-score,
      reason: reason
    })
    (ok new-score)
  )
)

;; Lock a processor's score (admin function for disputes)
(define-public (lock-score (processor principal) (lock-blocks uint))
  (let
    (
      (rep-data (unwrap! (map-get? processor-reputation processor) ERR-NOT-REGISTERED))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set processor-reputation processor
      (merge rep-data { locked-until: (+ stacks-block-height lock-blocks) })
    )
    (print {
      event: "score-locked",
      processor: processor,
      locked-until: (+ stacks-block-height lock-blocks)
    })
    (ok true)
  )
)

;; ============================================
;; BADGE/TIER MANAGEMENT
;; ============================================

;; Private function to update badge tier based on score
(define-private (update-badge-tier (processor principal) (score uint))
  (let
    (
      (tier (calculate-tier score))
    )
    (map-set processor-badges processor
      {
        tier: tier,
        earned-at-block: stacks-block-height
      }
    )
    tier
  )
)

;; Calculate tier from score
(define-private (calculate-tier (score uint))
  (if (>= score u900)
    "PLATINUM"
    (if (>= score u750)
      "GOLD"
      (if (>= score u500)
        "SILVER"
        (if (>= score u250)
          "BRONZE"
          "UNRANKED"
        )
      )
    )
  )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get processor reputation data
(define-read-only (get-processor-reputation (processor principal))
  (map-get? processor-reputation processor)
)

;; Get processor score only
(define-read-only (get-score (processor principal))
  (match (map-get? processor-reputation processor)
    rep-data (some (get score rep-data))
    none
  )
)

;; Get processor badge/tier
(define-read-only (get-processor-badge (processor principal))
  (map-get? processor-badges processor)
)

;; Get score history entry
(define-read-only (get-score-history (processor principal) (update-id uint))
  (map-get? score-history { processor: processor, update-id: update-id })
)

;; Get processor update count
(define-read-only (get-update-count (processor principal))
  (default-to u0 (map-get? processor-update-count processor))
)

;; Check if oracle is authorized
(define-read-only (is-oracle-authorized (oracle principal))
  (is-authorized-oracle oracle)
)

;; Get current oracle fee
(define-read-only (get-oracle-fee)
  (var-get oracle-fee)
)

;; Get total registered processors
(define-read-only (get-total-processors)
  (var-get total-processors)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Check if processor is registered and active
(define-read-only (is-processor-active (processor principal))
  (match (map-get? processor-reputation processor)
    rep-data (get is-active rep-data)
    false
  )
)

;; Calculate success rate (returns percentage * 100 for precision)
(define-read-only (get-success-rate (processor principal))
  (match (map-get? processor-reputation processor)
    rep-data
    (let
      (
        (total (get total-transactions rep-data))
        (successful (get successful-transactions rep-data))
      )
      (if (> total u0)
        (some (/ (* successful u10000) total))
        (some u0)
      )
    )
    none
  )
)

;; Check if score update is allowed (cooldown expired)
(define-read-only (can-update-score (processor principal))
  (match (map-get? processor-reputation processor)
    rep-data
    (and
      (>= stacks-block-height (+ (get last-update-block rep-data) UPDATE-COOLDOWN))
      (>= stacks-block-height (get locked-until rep-data))
    )
    false
  )
)

;; Get tier thresholds
(define-read-only (get-tier-thresholds)
  {
    platinum: u900,
    gold: u750,
    silver: u500,
    bronze: u250
  }
)
