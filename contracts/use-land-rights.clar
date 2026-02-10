;; UseLand - Tokenized Land Use Rights Contract
;; Enables property owners to create temporary development leases for their land parcels

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-lease-active (err u105))
(define-constant err-lease-expired (err u106))
(define-constant err-insufficient-payment (err u107))
(define-constant err-property-leased (err u108))
(define-constant err-invalid-dates (err u109))
(define-constant err-payment-overdue (err u110))

;; Data Variables
(define-data-var property-nonce uint u0)
(define-data-var lease-nonce uint u0)
(define-data-var total-properties-registered uint u0)
(define-data-var total-leases-created uint u0)
(define-data-var total-payments-processed uint u0)

;; Data Maps

;; Property registry with detailed information
(define-map properties
  { property-id: uint }
  {
    owner: principal,
    location: (string-ascii 256),
    size-sqm: uint,
    zoning-type: (string-ascii 64),
    registered-at: uint,
    is-active: bool,
    total-leases: uint
  }
)

;; Lease agreements with comprehensive terms
(define-map leases
  { lease-id: uint }
  {
    property-id: uint,
    lessor: principal,
    lessee: principal,
    start-block: uint,
    end-block: uint,
    monthly-payment: uint,
    deposit-amount: uint,
    usage-type: (string-ascii 128),
    is-active: bool,
    created-at: uint,
    last-payment-block: uint,
    total-paid: uint,
    auto-renew: bool
  }
)

;; Track active lease for each property to prevent double-booking
(define-map property-active-lease
  { property-id: uint }
  { lease-id: uint, expires-at: uint }
)

;; Payment history tracking
(define-map payment-records
  { lease-id: uint, payment-number: uint }
  {
    amount: uint,
    paid-by: principal,
    paid-at: uint,
    block-height: uint
  }
)

;; Lease payment counter
(define-map lease-payment-count
  { lease-id: uint }
  { count: uint }
)

;; Property ownership verification
(define-map owner-properties
  { owner: principal, property-id: uint }
  { exists: bool }
)

;; Lessee active leases
(define-map lessee-leases
  { lessee: principal, lease-id: uint }
  { is-active: bool }
)

;; Deposit escrow
(define-map lease-deposits
  { lease-id: uint }
  { amount: uint, refunded: bool }
)

;; Read-only functions

(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-property-active-lease (property-id uint))
  (map-get? property-active-lease { property-id: property-id })
)

(define-read-only (get-payment-record (lease-id uint) (payment-number uint))
  (map-get? payment-records { lease-id: lease-id, payment-number: payment-number })
)

(define-read-only (get-lease-payment-count (lease-id uint))
  (default-to { count: u0 } (map-get? lease-payment-count { lease-id: lease-id }))
)

(define-read-only (get-total-properties)
  (var-get total-properties-registered)
)

(define-read-only (get-total-leases)
  (var-get total-leases-created)
)

(define-read-only (get-total-payments)
  (var-get total-payments-processed)
)

(define-read-only (is-property-owner (property-id uint) (address principal))
  (match (get-property property-id)
    property (is-eq (get owner property) address)
    false
  )
)

(define-read-only (is-lease-active (lease-id uint) (current-height uint))
  (match (get-lease lease-id)
    lease-data
      (and 
        (get is-active lease-data)
        (>= current-height (get start-block lease-data))
        (<= current-height (get end-block lease-data))
      )
    false
  )
)

(define-read-only (calculate-months-between-blocks (start-block uint) (end-block uint))
  (let
    (
      (block-diff (- end-block start-block))
      (blocks-per-month u4320) ;; Approximately 30 days at 10-minute blocks
    )
    (/ block-diff blocks-per-month)
  )
)

(define-read-only (get-lease-deposit (lease-id uint))
  (map-get? lease-deposits { lease-id: lease-id })
)

(define-read-only (is-payment-overdue (lease-id uint) (current-height uint))
  (match (get-lease lease-id)
    lease-data
      (let
        (
          (blocks-per-month u4320)
          (last-payment (get last-payment-block lease-data))
          (blocks-since-payment (- current-height last-payment))
        )
        (> blocks-since-payment blocks-per-month)
      )
    false
  )
)

;; Public functions

;; Register a new property
(define-public (register-property 
    (location (string-ascii 256))
    (size-sqm uint)
    (zoning-type (string-ascii 64))
  )
  (let
    (
      (property-id (+ (var-get property-nonce) u1))
    )
    (asserts! (> size-sqm u0) err-invalid-params)
    (asserts! (> (len location) u0) err-invalid-params)
    (asserts! (> (len zoning-type) u0) err-invalid-params)
    
    (map-set properties
      { property-id: property-id }
      {
        owner: tx-sender,
        location: location,
        size-sqm: size-sqm,
        zoning-type: zoning-type,
        registered-at: stacks-block-height,
        is-active: true,
        total-leases: u0
      }
    )
    
    (map-set owner-properties
      { owner: tx-sender, property-id: property-id }
      { exists: true }
    )
    
    (var-set property-nonce property-id)
    (var-set total-properties-registered (+ (var-get total-properties-registered) u1))
    
    (ok property-id)
  )
)

;; Create a new lease agreement
(define-public (create-lease
    (property-id uint)
    (lessee principal)
    (start-block uint)
    (end-block uint)
    (monthly-payment uint)
    (deposit-amount uint)
    (usage-type (string-ascii 128))
    (auto-renew bool)
  )
  (let
    (
      (property (unwrap! (get-property property-id) err-not-found))
      (lease-id (+ (var-get lease-nonce) u1))
      (active-lease (get-property-active-lease property-id))
    )
    ;; Validations
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (get is-active property) err-not-found)
    (asserts! (< start-block end-block) err-invalid-dates)
    (asserts! (>= start-block stacks-block-height) err-invalid-params)
    (asserts! (> monthly-payment u0) err-invalid-params)
    (asserts! (not (is-eq lessee tx-sender)) err-invalid-params)
    
    ;; Check if property already has active lease
    (match active-lease
      existing-lease
        (asserts! (< (get expires-at existing-lease) start-block) err-property-leased)
      true
    )
    
    ;; Create lease
    (map-set leases
      { lease-id: lease-id }
      {
        property-id: property-id,
        lessor: tx-sender,
        lessee: lessee,
        start-block: start-block,
        end-block: end-block,
        monthly-payment: monthly-payment,
        deposit-amount: deposit-amount,
        usage-type: usage-type,
        is-active: true,
        created-at: stacks-block-height,
        last-payment-block: start-block,
        total-paid: u0,
        auto-renew: auto-renew
      }
    )
    
    ;; Mark property as leased
    (map-set property-active-lease
      { property-id: property-id }
      { lease-id: lease-id, expires-at: end-block }
    )
    
    ;; Track lessee lease
    (map-set lessee-leases
      { lessee: lessee, lease-id: lease-id }
      { is-active: true }
    )
    
    ;; Initialize deposit tracking
    (map-set lease-deposits
      { lease-id: lease-id }
      { amount: deposit-amount, refunded: false }
    )
    
    ;; Update counters
    (map-set properties
      { property-id: property-id }
      (merge property { total-leases: (+ (get total-leases property) u1) })
    )
    
    (var-set lease-nonce lease-id)
    (var-set total-leases-created (+ (var-get total-leases-created) u1))
    
    (ok lease-id)
  )
)

;; Make a lease payment
(define-public (make-payment (lease-id uint) (amount uint))
  (let
    (
      (lease-data (unwrap! (get-lease lease-id) err-not-found))
      (payment-count (get count (get-lease-payment-count lease-id)))
      (new-payment-number (+ payment-count u1))
    )
    ;; Validations
    (asserts! (is-eq tx-sender (get lessee lease-data)) err-unauthorized)
    (asserts! (get is-active lease-data) err-lease-expired)
    (asserts! (>= stacks-block-height (get start-block lease-data)) err-invalid-params)
    (asserts! (<= stacks-block-height (get end-block lease-data)) err-lease-expired)
    (asserts! (>= amount (get monthly-payment lease-data)) err-insufficient-payment)
    
    ;; Record payment
    (map-set payment-records
      { lease-id: lease-id, payment-number: new-payment-number }
      {
        amount: amount,
        paid-by: tx-sender,
        paid-at: stacks-block-height,
        block-height: stacks-block-height
      }
    )
    
    ;; Update payment counter
    (map-set lease-payment-count
      { lease-id: lease-id }
      { count: new-payment-number }
    )
    
    ;; Update lease
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data {
        last-payment-block: stacks-block-height,
        total-paid: (+ (get total-paid lease-data) amount)
      })
    )
    
    (var-set total-payments-processed (+ (var-get total-payments-processed) u1))
    
    (ok true)
  )
)

;; Terminate a lease early
(define-public (terminate-lease (lease-id uint))
  (let
    (
      (lease-data (unwrap! (get-lease lease-id) err-not-found))
    )
    ;; Only lessor can terminate
    (asserts! (is-eq tx-sender (get lessor lease-data)) err-unauthorized)
    (asserts! (get is-active lease-data) err-not-found)
    
    ;; Mark lease as inactive
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { is-active: false })
    )
    
    ;; Update lessee lease status
    (map-set lessee-leases
      { lessee: (get lessee lease-data), lease-id: lease-id }
      { is-active: false }
    )
    
    (ok true)
  )
)

;; Release deposit back to lessee
(define-public (release-deposit (lease-id uint))
  (let
    (
      (lease-data (unwrap! (get-lease lease-id) err-not-found))
      (deposit-info (unwrap! (get-lease-deposit lease-id) err-not-found))
    )
    ;; Only lessor can release deposit
    (asserts! (is-eq tx-sender (get lessor lease-data)) err-unauthorized)
    (asserts! (not (get refunded deposit-info)) err-invalid-params)
    (asserts! (not (get is-active lease-data)) err-lease-active)
    
    ;; Mark deposit as refunded
    (map-set lease-deposits
      { lease-id: lease-id }
      (merge deposit-info { refunded: true })
    )
    
    (ok true)
  )
)

;; Deactivate a property
(define-public (deactivate-property (property-id uint))
  (let
    (
      (property (unwrap! (get-property property-id) err-not-found))
      (active-lease (get-property-active-lease property-id))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (get is-active property) err-not-found)
    
    ;; Ensure no active lease
    (match active-lease
      existing-lease
        (asserts! (< (get expires-at existing-lease) stacks-block-height) err-property-leased)
      true
    )
    
    (map-set properties
      { property-id: property-id }
      (merge property { is-active: false })
    )
    
    (ok true)
  )
)

;; Reactivate a property
(define-public (reactivate-property (property-id uint))
  (let
    (
      (property (unwrap! (get-property property-id) err-not-found))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (not (get is-active property)) err-invalid-params)
    
    (map-set properties
      { property-id: property-id }
      (merge property { is-active: true })
    )
    
    (ok true)
  )
)

;; Update property details
(define-public (update-property-details
    (property-id uint)
    (location (string-ascii 256))
    (zoning-type (string-ascii 64))
  )
  (let
    (
      (property (unwrap! (get-property property-id) err-not-found))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (> (len location) u0) err-invalid-params)
    (asserts! (> (len zoning-type) u0) err-invalid-params)
    
    (map-set properties
      { property-id: property-id }
      (merge property {
        location: location,
        zoning-type: zoning-type
      })
    )
    
    (ok true)
  )
)

;; Transfer property ownership
(define-public (transfer-property (property-id uint) (new-owner principal))
  (let
    (
      (property (unwrap! (get-property property-id) err-not-found))
      (active-lease (get-property-active-lease property-id))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (not (is-eq new-owner tx-sender)) err-invalid-params)
    
    ;; Ensure no active lease during transfer
    (match active-lease
      existing-lease
        (asserts! (< (get expires-at existing-lease) stacks-block-height) err-property-leased)
      true
    )
    
    ;; Update ownership maps
    (map-delete owner-properties
      { owner: tx-sender, property-id: property-id }
    )
    
    (map-set owner-properties
      { owner: new-owner, property-id: property-id }
      { exists: true }
    )
    
    (map-set properties
      { property-id: property-id }
      (merge property { owner: new-owner })
    )
    
    (ok true)
  )
)

;; title: use-land-rights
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

