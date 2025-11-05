;; Applicant Registry Contract
;; Whitelist-verified applicants with income proofs, family size, and priority tiers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-applicant-not-found (err u102))
(define-constant err-already-registered (err u103))
(define-constant err-invalid-income (err u104))
(define-constant err-invalid-family-size (err u105))
(define-constant err-invalid-priority (err u106))
(define-constant err-not-eligible (err u107))

;; Priority tier constants
(define-constant priority-emergency u4)
(define-constant priority-high u3)
(define-constant priority-medium u2)
(define-constant priority-low u1)

;; Income thresholds (percentage of AMI - Area Median Income)
(define-constant ami-extremely-low u30)
(define-constant ami-low u50)
(define-constant ami-moderate u80)

;; Data Variables
(define-data-var applicant-counter uint u0)
(define-data-var admin-counter uint u0)

;; Data Maps

;; Admin registry
(define-map admins
  principal
  {
    admin-id: uint,
    authorized: bool,
    added-at: uint
  }
)

;; Applicant records
(define-map applicants
  principal
  {
    applicant-id: uint,
    identity-hash: (buff 32),
    income-level: uint,
    income-proof-hash: (buff 32),
    family-size: uint,
    family-composition-hash: (optional (buff 32)),
    priority-tier: uint,
    registration-date: uint,
    last-updated: uint,
    is-eligible: bool,
    is-active: bool,
    verification-status: (string-ascii 20)
  }
)

;; Applicant history tracking
(define-map applicant-history
  principal
  (list 50 {
    action: (string-ascii 30),
    timestamp: uint,
    details-hash: (optional (buff 32))
  })
)

;; Priority tier assignments by applicant ID
(define-map priority-assignments
  uint
  (list 100 principal)
)

;; Income bracket tracking
(define-map income-brackets
  uint
  (list 200 principal)
)

;; Read-only functions

;; Get applicant details
(define-read-only (get-applicant (applicant principal))
  (map-get? applicants applicant)
)

;; Get applicant history
(define-read-only (get-applicant-history (applicant principal))
  (default-to (list) (map-get? applicant-history applicant))
)

;; Check if admin
(define-read-only (is-admin (address principal))
  (match (map-get? admins address)
    admin-data (get authorized admin-data)
    false
  )
)

;; Get applicants by priority tier
(define-read-only (get-priority-tier-applicants (tier uint))
  (default-to (list) (map-get? priority-assignments tier))
)

;; Get applicants by income bracket
(define-read-only (get-income-bracket-applicants (bracket uint))
  (default-to (list) (map-get? income-brackets bracket))
)

;; Get total applicants
(define-read-only (get-total-applicants)
  (var-get applicant-counter)
)

;; Calculate priority tier based on income and family size
(define-read-only (calculate-priority-tier (income-pct uint) (family-size uint))
  (if (<= income-pct ami-extremely-low)
    priority-high
    (if (<= income-pct ami-low)
      (if (>= family-size u5)
        priority-high
        priority-medium
      )
      (if (<= income-pct ami-moderate)
        priority-low
        u0
      )
    )
  )
)

;; Check eligibility based on income
(define-read-only (is-income-eligible (income-pct uint))
  (<= income-pct ami-moderate)
)

;; Private functions

;; Add entry to applicant history
(define-private (add-to-history 
  (applicant principal)
  (action (string-ascii 30))
  (details-hash (optional (buff 32)))
  )
  (let
    (
      (current-history (get-applicant-history applicant))
      (new-entry {
        action: action,
        timestamp: stacks-block-height,
        details-hash: details-hash
      })
    )
    (map-set applicant-history applicant
      (unwrap-panic (as-max-len?
        (append current-history new-entry)
        u50
      ))
    )
  )
)

;; Public functions

;; Add admin (owner only)
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? admins new-admin)) err-already-registered)
    (let
      (
        (admin-id (+ (var-get admin-counter) u1))
      )
      (map-set admins new-admin {
        admin-id: admin-id,
        authorized: true,
        added-at: stacks-block-height
      })
      (var-set admin-counter admin-id)
      (ok admin-id)
    )
  )
)

;; Register new applicant
(define-public (register-applicant
  (identity-hash (buff 32))
  (income-level uint)
  (income-proof-hash (buff 32))
  (family-size uint)
  (family-composition-hash (optional (buff 32)))
  )
  (let
    (
      (applicant-id (+ (var-get applicant-counter) u1))
      (caller tx-sender)
      (priority (calculate-priority-tier income-level family-size))
      (eligible (is-income-eligible income-level))
    )
    ;; Validations
    (asserts! (is-none (map-get? applicants caller)) err-already-registered)
    (asserts! (> income-level u0) err-invalid-income)
    (asserts! (> family-size u0) err-invalid-family-size)
    (asserts! eligible err-not-eligible)
    
    ;; Create applicant record
    (map-set applicants caller {
      applicant-id: applicant-id,
      identity-hash: identity-hash,
      income-level: income-level,
      income-proof-hash: income-proof-hash,
      family-size: family-size,
      family-composition-hash: family-composition-hash,
      priority-tier: priority,
      registration-date: stacks-block-height,
      last-updated: stacks-block-height,
      is-eligible: true,
      is-active: true,
      verification-status: "pending"
    })
    
    ;; Add to priority tier list
    (map-set priority-assignments priority
      (unwrap-panic (as-max-len?
        (append (get-priority-tier-applicants priority) caller)
        u100
      ))
    )
    
    ;; Add to income bracket list
    (let
      (
        (bracket (if (<= income-level ami-extremely-low)
                   u1
                   (if (<= income-level ami-low)
                     u2
                     u3
                   )
                 ))
      )
      (map-set income-brackets bracket
        (unwrap-panic (as-max-len?
          (append (get-income-bracket-applicants bracket) caller)
          u200
        ))
      )
    )
    
    ;; Add to history
    (add-to-history caller "registration" (some identity-hash))
    
    (var-set applicant-counter applicant-id)
    (ok applicant-id)
  )
)

;; Update applicant information
(define-public (update-applicant-info
  (income-level uint)
  (income-proof-hash (buff 32))
  (family-size uint)
  (family-composition-hash (optional (buff 32)))
  )
  (let
    (
      (caller tx-sender)
      (applicant-data (unwrap! (map-get? applicants caller) err-applicant-not-found))
      (new-priority (calculate-priority-tier income-level family-size))
      (eligible (is-income-eligible income-level))
    )
    ;; Validations
    (asserts! (> income-level u0) err-invalid-income)
    (asserts! (> family-size u0) err-invalid-family-size)
    (asserts! eligible err-not-eligible)
    
    ;; Update applicant record
    (map-set applicants caller
      (merge applicant-data {
        income-level: income-level,
        income-proof-hash: income-proof-hash,
        family-size: family-size,
        family-composition-hash: family-composition-hash,
        priority-tier: new-priority,
        last-updated: stacks-block-height
      })
    )
    
    ;; Add to history
    (add-to-history caller "update-info" (some income-proof-hash))
    
    (ok true)
  )
)

;; Verify applicant (admin only)
(define-public (verify-applicant (applicant principal) (approved bool))
  (let
    (
      (caller tx-sender)
      (applicant-data (unwrap! (map-get? applicants applicant) err-applicant-not-found))
    )
    (asserts! (is-admin caller) err-not-authorized)
    
    (map-set applicants applicant
      (merge applicant-data {
        verification-status: (if approved "verified" "rejected"),
        is-eligible: approved,
        last-updated: stacks-block-height
      })
    )
    
    ;; Add to history
    (add-to-history applicant 
      (if approved "verified" "rejected")
      none
    )
    
    (ok true)
  )
)

;; Update priority tier (admin only)
(define-public (update-priority-tier (applicant principal) (new-tier uint))
  (let
    (
      (caller tx-sender)
      (applicant-data (unwrap! (map-get? applicants applicant) err-applicant-not-found))
    )
    (asserts! (is-admin caller) err-not-authorized)
    (asserts! (and (>= new-tier u1) (<= new-tier u4)) err-invalid-priority)
    
    (map-set applicants applicant
      (merge applicant-data {
        priority-tier: new-tier,
        last-updated: stacks-block-height
      })
    )
    
    ;; Add to history
    (add-to-history applicant "priority-update" none)
    
    (ok true)
  )
)

;; Deactivate applicant (admin only)
(define-public (deactivate-applicant (applicant principal))
  (let
    (
      (caller tx-sender)
      (applicant-data (unwrap! (map-get? applicants applicant) err-applicant-not-found))
    )
    (asserts! (is-admin caller) err-not-authorized)
    
    (map-set applicants applicant
      (merge applicant-data {
        is-active: false,
        last-updated: stacks-block-height
      })
    )
    
    ;; Add to history
    (add-to-history applicant "deactivated" none)
    
    (ok true)
  )
)

;; Reactivate applicant (admin only)
(define-public (reactivate-applicant (applicant principal))
  (let
    (
      (caller tx-sender)
      (applicant-data (unwrap! (map-get? applicants applicant) err-applicant-not-found))
    )
    (asserts! (is-admin caller) err-not-authorized)
    
    (map-set applicants applicant
      (merge applicant-data {
        is-active: true,
        last-updated: stacks-block-height
      })
    )
    
    ;; Add to history
    (add-to-history applicant "reactivated" none)
    
    (ok true)
  )
)

;; title: applicant-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

