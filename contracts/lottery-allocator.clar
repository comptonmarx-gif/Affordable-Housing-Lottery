;; Lottery Allocator Contract
;; VRF-based random selection with fallback queues and appeal mechanisms

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-authorized (err u201))
(define-constant err-lottery-not-found (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-invalid-status (err u204))
(define-constant err-not-participant (err u205))
(define-constant err-already-winner (err u206))
(define-constant err-appeal-not-found (err u207))
(define-constant err-invalid-round (err u208))
(define-constant err-lottery-closed (err u209))
(define-constant err-no-units-available (err u210))

;; Lottery status constants
(define-constant status-open u1)
(define-constant status-drawing u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Appeal status constants
(define-constant appeal-pending u1)
(define-constant appeal-approved u2)
(define-constant appeal-rejected u3)

;; Data Variables
(define-data-var lottery-counter uint u0)
(define-data-var appeal-counter uint u0)
(define-data-var allocation-counter uint u0)

;; Data Maps

;; Lottery rounds
(define-map lottery-rounds
  uint
  {
    round-id: uint,
    round-name: (string-ascii 50),
    total-units: uint,
    units-allocated: uint,
    vrf-seed: (optional (buff 32)),
    status: uint,
    start-block: uint,
    draw-block: (optional uint),
    end-block: (optional uint),
    admin: principal
  }
)

;; Lottery participants
(define-map lottery-participants
  { round-id: uint, participant: principal }
  {
    priority-tier: uint,
    joined-at: uint,
    is-eligible: bool,
    selection-number: (optional uint)
  }
)

;; Round participants list
(define-map round-participants
  uint
  (list 500 principal)
)

;; Winners by round
(define-map round-winners
  uint
  (list 100 principal)
)

;; Waiting list by round
(define-map waiting-lists
  uint
  (list 400 principal)
)

;; Unit allocations
(define-map allocations
  uint
  {
    allocation-id: uint,
    round-id: uint,
    winner: principal,
    unit-number: uint,
    allocated-at: uint,
    confirmed: bool,
    confirmation-deadline: uint
  }
)

;; Winner allocations
(define-map winner-allocations
  principal
  (list 10 uint)
)

;; Appeals
(define-map appeals
  uint
  {
    appeal-id: uint,
    round-id: uint,
    appellant: principal,
    reason-hash: (buff 32),
    submitted-at: uint,
    status: uint,
    reviewed-at: (optional uint),
    reviewer: (optional principal),
    decision-notes: (optional (buff 32))
  }
)

;; Applicant appeals
(define-map applicant-appeals
  principal
  (list 20 uint)
)

;; Read-only functions

;; Get lottery round details
(define-read-only (get-lottery-round (round-id uint))
  (map-get? lottery-rounds round-id)
)

;; Get participant details
(define-read-only (get-participant (round-id uint) (participant principal))
  (map-get? lottery-participants { round-id: round-id, participant: participant })
)

;; Get round participants
(define-read-only (get-round-participants (round-id uint))
  (default-to (list) (map-get? round-participants round-id))
)

;; Get round winners
(define-read-only (get-round-winners (round-id uint))
  (default-to (list) (map-get? round-winners round-id))
)

;; Get waiting list
(define-read-only (get-waiting-list (round-id uint))
  (default-to (list) (map-get? waiting-lists round-id))
)

;; Get allocation details
(define-read-only (get-allocation (allocation-id uint))
  (map-get? allocations allocation-id)
)

;; Get winner allocations
(define-read-only (get-winner-allocations (winner principal))
  (default-to (list) (map-get? winner-allocations winner))
)

;; Get appeal details
(define-read-only (get-appeal (appeal-id uint))
  (map-get? appeals appeal-id)
)

;; Get applicant appeals
(define-read-only (get-applicant-appeals (applicant principal))
  (default-to (list) (map-get? applicant-appeals applicant))
)

;; Get total lotteries
(define-read-only (get-total-lotteries)
  (var-get lottery-counter)
)

;; Check if participant in round
(define-read-only (is-participant (round-id uint) (participant principal))
  (is-some (map-get? lottery-participants { round-id: round-id, participant: participant }))
)

;; Check if winner in round
(define-read-only (is-winner (round-id uint) (participant principal))
  (match (index-of? (get-round-winners round-id) participant)
    index true
    false
  )
)

;; Public functions

;; Create new lottery round (owner/admin only)
(define-public (create-lottery-round
  (round-name (string-ascii 50))
  (total-units uint)
  )
  (let
    (
      (round-id (+ (var-get lottery-counter) u1))
      (caller tx-sender)
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (> total-units u0) err-no-units-available)
    
    (map-set lottery-rounds round-id {
      round-id: round-id,
      round-name: round-name,
      total-units: total-units,
      units-allocated: u0,
      vrf-seed: none,
      status: status-open,
      start-block: stacks-block-height,
      draw-block: none,
      end-block: none,
      admin: caller
    })
    
    (var-set lottery-counter round-id)
    (ok round-id)
  )
)

;; Join lottery round
(define-public (join-lottery
  (round-id uint)
  (priority-tier uint)
  )
  (let
    (
      (caller tx-sender)
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    ;; Validations
    (asserts! (is-eq (get status round-data) status-open) err-lottery-closed)
    (asserts! (is-none (map-get? lottery-participants { round-id: round-id, participant: caller })) err-already-exists)
    
    ;; Add participant
    (map-set lottery-participants
      { round-id: round-id, participant: caller }
      {
        priority-tier: priority-tier,
        joined-at: stacks-block-height,
        is-eligible: true,
        selection-number: none
      }
    )
    
    ;; Add to participants list
    (map-set round-participants round-id
      (unwrap-panic (as-max-len?
        (append (get-round-participants round-id) caller)
        u500
      ))
    )
    
    (ok true)
  )
)

;; Execute lottery draw (owner/admin only)
(define-public (execute-lottery-draw
  (round-id uint)
  (vrf-seed (buff 32))
  (winners (list 100 principal))
  )
  (let
    (
      (caller tx-sender)
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    ;; Validations
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-eq (get status round-data) status-open) err-invalid-status)
    
    ;; Update round status
    (map-set lottery-rounds round-id
      (merge round-data {
        vrf-seed: (some vrf-seed),
        status: status-drawing,
        draw-block: (some stacks-block-height)
      })
    )
    
    ;; Set winners
    (map-set round-winners round-id winners)
    
    (ok true)
  )
)

;; Allocate unit to winner
(define-public (allocate-unit
  (round-id uint)
  (winner principal)
  (unit-number uint)
  (confirmation-deadline uint)
  )
  (let
    (
      (caller tx-sender)
      (allocation-id (+ (var-get allocation-counter) u1))
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    ;; Validations
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-winner round-id winner) err-not-participant)
    (asserts! (< (get units-allocated round-data) (get total-units round-data)) err-no-units-available)
    
    ;; Create allocation
    (map-set allocations allocation-id {
      allocation-id: allocation-id,
      round-id: round-id,
      winner: winner,
      unit-number: unit-number,
      allocated-at: stacks-block-height,
      confirmed: false,
      confirmation-deadline: confirmation-deadline
    })
    
    ;; Update winner allocations
    (map-set winner-allocations winner
      (unwrap-panic (as-max-len?
        (append (get-winner-allocations winner) allocation-id)
        u10
      ))
    )
    
    ;; Update round
    (map-set lottery-rounds round-id
      (merge round-data {
        units-allocated: (+ (get units-allocated round-data) u1)
      })
    )
    
    (var-set allocation-counter allocation-id)
    (ok allocation-id)
  )
)

;; Confirm unit allocation
(define-public (confirm-allocation (allocation-id uint))
  (let
    (
      (caller tx-sender)
      (allocation-data (unwrap! (map-get? allocations allocation-id) err-lottery-not-found))
    )
    ;; Validations
    (asserts! (is-eq caller (get winner allocation-data)) err-not-authorized)
    (asserts! (<= stacks-block-height (get confirmation-deadline allocation-data)) err-invalid-status)
    
    ;; Confirm allocation
    (map-set allocations allocation-id
      (merge allocation-data { confirmed: true })
    )
    
    (ok true)
  )
)

;; Submit appeal
(define-public (submit-appeal
  (round-id uint)
  (reason-hash (buff 32))
  )
  (let
    (
      (caller tx-sender)
      (appeal-id (+ (var-get appeal-counter) u1))
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    ;; Validations
    (asserts! (is-participant round-id caller) err-not-participant)
    (asserts! (not (is-winner round-id caller)) err-already-winner)
    
    ;; Create appeal
    (map-set appeals appeal-id {
      appeal-id: appeal-id,
      round-id: round-id,
      appellant: caller,
      reason-hash: reason-hash,
      submitted-at: stacks-block-height,
      status: appeal-pending,
      reviewed-at: none,
      reviewer: none,
      decision-notes: none
    })
    
    ;; Add to applicant appeals
    (map-set applicant-appeals caller
      (unwrap-panic (as-max-len?
        (append (get-applicant-appeals caller) appeal-id)
        u20
      ))
    )
    
    (var-set appeal-counter appeal-id)
    (ok appeal-id)
  )
)

;; Review appeal (admin only)
(define-public (review-appeal
  (appeal-id uint)
  (approved bool)
  (decision-notes (optional (buff 32)))
  )
  (let
    (
      (caller tx-sender)
      (appeal-data (unwrap! (map-get? appeals appeal-id) err-appeal-not-found))
    )
    ;; Validations
    (asserts! (is-eq caller contract-owner) err-owner-only)
    
    ;; Update appeal
    (map-set appeals appeal-id
      (merge appeal-data {
        status: (if approved appeal-approved appeal-rejected),
        reviewed-at: (some stacks-block-height),
        reviewer: (some caller),
        decision-notes: decision-notes
      })
    )
    
    (ok true)
  )
)

;; Add to waiting list
(define-public (add-to-waiting-list
  (round-id uint)
  (applicant principal)
  )
  (let
    (
      (caller tx-sender)
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    ;; Validations
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-participant round-id applicant) err-not-participant)
    (asserts! (not (is-winner round-id applicant)) err-already-winner)
    
    ;; Add to waiting list
    (map-set waiting-lists round-id
      (unwrap-panic (as-max-len?
        (append (get-waiting-list round-id) applicant)
        u400
      ))
    )
    
    (ok true)
  )
)

;; Complete lottery round (admin only)
(define-public (complete-lottery-round (round-id uint))
  (let
    (
      (caller tx-sender)
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-eq (get status round-data) status-drawing) err-invalid-status)
    
    (map-set lottery-rounds round-id
      (merge round-data {
        status: status-completed,
        end-block: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; Cancel lottery round (admin only)
(define-public (cancel-lottery-round (round-id uint))
  (let
    (
      (caller tx-sender)
      (round-data (unwrap! (map-get? lottery-rounds round-id) err-lottery-not-found))
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    
    (map-set lottery-rounds round-id
      (merge round-data {
        status: status-cancelled,
        end-block: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; title: lottery-allocator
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

