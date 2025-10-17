;; title: charity-registry
;; version: 1.0.0
;; summary: Charity registration and verification system for FoodSafe
;; description: Manages charity registration, verification, capacity tracking, and discovery

;; Constants
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_INPUT (err u400))
(define-constant ERR_NOT_VERIFIED (err u403))
(define-constant ERR_ADMIN_REQUIRED (err u402))
(define-constant CONTRACT_OWNER tx-sender)

;; Verification status constants
(define-constant STATUS_PENDING u1)
(define-constant STATUS_VERIFIED u2)
(define-constant STATUS_REJECTED u3)
(define-constant STATUS_SUSPENDED u4)

;; Capacity level constants
(define-constant CAPACITY_LOW u1)    ;; 0-25%
(define-constant CAPACITY_MEDIUM u2) ;; 26-75%
(define-constant CAPACITY_HIGH u3)   ;; 76-100%

;; Data Variables
(define-data-var total-registered-charities uint u0)
(define-data-var total-verified-charities uint u0)
(define-data-var total-donations-received uint u0)
(define-data-var admin-address principal tx-sender)

;; Data Maps

;; Main charity registry
(define-map charities
  principal
  {
    name: (string-ascii 100),
    organization-type: (string-ascii 50), ;; food-bank, soup-kitchen, shelter, etc.
    registration-number: (string-ascii 50), ;; official charity registration
    location: (string-ascii 200),
    service-area: (string-ascii 200),
    contact-person: (string-ascii 100),
    phone: (string-ascii 20),
    email: (string-ascii 100),
    website: (string-ascii 100),
    description: (string-ascii 500),
    capacity-level: uint,
    max-daily-capacity: uint, ;; in pounds or servings
    current-capacity-used: uint,
    verification-status: uint,
    registration-block: uint,
    verification-block: (optional uint),
    last-capacity-update: uint,
    total-donations-claimed: uint,
    reputation-score: uint,
    active: bool
  }
)

;; Admin addresses for verification
(define-map admins
  principal
  bool
)

;; Charity verification requests
(define-map verification-requests
  principal
  {
    requested-block: uint,
    documents-hash: (string-ascii 64), ;; hash of verification documents
    notes: (string-ascii 500)
  }
)

;; Location-based charity index for discovery
(define-map location-charities
  (string-ascii 100) ;; simplified location key
  (list 50 principal) ;; list of charity principals
)

;; Track charity capacity updates
(define-map capacity-updates
  { charity: principal, block: uint }
  {
    old-capacity: uint,
    new-capacity: uint,
    capacity-used: uint
  }
)

;; Public Functions

;; Register a new charity
(define-public (register-charity
  (name (string-ascii 100))
  (organization-type (string-ascii 50))
  (registration-number (string-ascii 50))
  (location (string-ascii 200))
  (service-area (string-ascii 200))
  (contact-person (string-ascii 100))
  (phone (string-ascii 20))
  (email (string-ascii 100))
  (website (string-ascii 100))
  (description (string-ascii 500))
  (max-daily-capacity uint))
  (begin
    ;; Check if charity already exists
    (asserts! (is-none (map-get? charities tx-sender)) ERR_ALREADY_EXISTS)
    
    ;; Validate required fields
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    (asserts! (> (len organization-type) u0) ERR_INVALID_INPUT)
    (asserts! (> (len location) u0) ERR_INVALID_INPUT)
    (asserts! (> (len contact-person) u0) ERR_INVALID_INPUT)
    (asserts! (> max-daily-capacity u0) ERR_INVALID_INPUT)
    
    ;; Create charity profile
    (map-set charities tx-sender {
      name: name,
      organization-type: organization-type,
      registration-number: registration-number,
      location: location,
      service-area: service-area,
      contact-person: contact-person,
      phone: phone,
      email: email,
      website: website,
      description: description,
      capacity-level: CAPACITY_HIGH, ;; Start with high capacity
      max-daily-capacity: max-daily-capacity,
      current-capacity-used: u0,
      verification-status: STATUS_PENDING,
      registration-block: stacks-block-height,
      verification-block: none,
      last-capacity-update: stacks-block-height,
      total-donations-claimed: u0,
      reputation-score: u100,
      active: true
    })
    
    ;; Update global statistics
    (var-set total-registered-charities (+ (var-get total-registered-charities) u1))
    
    (ok true)
  )
)

;; Admin function to verify a charity
(define-public (verify-charity (charity-address principal) (approved bool))
  (let 
    (
      (charity-info (unwrap! (map-get? charities charity-address) ERR_NOT_FOUND))
    )
    
    ;; Only admin can verify
    (asserts! (is-eq tx-sender (var-get admin-address)) ERR_ADMIN_REQUIRED)
    
    ;; Can only verify pending charities
    (asserts! (is-eq (get verification-status charity-info) STATUS_PENDING) ERR_INVALID_INPUT)
    
    ;; Update verification status
    (map-set charities charity-address (merge charity-info {
      verification-status: (if approved STATUS_VERIFIED STATUS_REJECTED),
      verification-block: (some stacks-block-height)
    }))
    
    ;; Update verified charities count if approved
    (if approved
      (var-set total-verified-charities (+ (var-get total-verified-charities) u1))
      true
    )
    
    (ok approved)
  )
)

;; Update charity capacity information
(define-public (update-capacity (current-used uint))
  (let 
    (
      (charity-info (unwrap! (map-get? charities tx-sender) ERR_NOT_FOUND))
      (max-capacity (get max-daily-capacity charity-info))
    )
    
    ;; Only verified charities can update capacity
    (asserts! (is-eq (get verification-status charity-info) STATUS_VERIFIED) ERR_NOT_VERIFIED)
    (asserts! (get active charity-info) ERR_UNAUTHORIZED)
    
    ;; Validate capacity doesn't exceed maximum
    (asserts! (<= current-used max-capacity) ERR_INVALID_INPUT)
    
    ;; Calculate capacity level
    (let 
      (
        (capacity-percentage (/ (* current-used u100) max-capacity))
        (new-capacity-level 
          (if (<= capacity-percentage u25)
            CAPACITY_HIGH
            (if (<= capacity-percentage u75)
              CAPACITY_MEDIUM
              CAPACITY_LOW
            )
          )
        )
      )
      
      ;; Record capacity update
      (map-set capacity-updates 
        { charity: tx-sender, block: stacks-block-height }
        {
          old-capacity: (get current-capacity-used charity-info),
          new-capacity: current-used,
          capacity-used: current-used
        }
      )
      
      ;; Update charity information
      (map-set charities tx-sender (merge charity-info {
        current-capacity-used: current-used,
        capacity-level: new-capacity-level,
        last-capacity-update: stacks-block-height
      }))
      
      (ok new-capacity-level)
    )
  )
)

;; Increment donations claimed by charity (called from donations contract)
(define-public (record-donation-claimed (charity-address principal))
  (let 
    (
      (charity-info (unwrap! (map-get? charities charity-address) ERR_NOT_FOUND))
    )
    
    ;; Only verified and active charities
    (asserts! (is-eq (get verification-status charity-info) STATUS_VERIFIED) ERR_NOT_VERIFIED)
    (asserts! (get active charity-info) ERR_UNAUTHORIZED)
    
    ;; Update donation count and reputation
    (map-set charities charity-address (merge charity-info {
      total-donations-claimed: (+ (get total-donations-claimed charity-info) u1),
      reputation-score: (if (< (get reputation-score charity-info) u150) 
                          (+ (get reputation-score charity-info) u1) 
                          u150)
    }))
    
    ;; Update global count
    (var-set total-donations-received (+ (var-get total-donations-received) u1))
    
    (ok true)
  )
)

;; Submit verification request with documents
(define-public (submit-verification-request 
  (documents-hash (string-ascii 64))
  (notes (string-ascii 500)))
  (let 
    (
      (charity-info (unwrap! (map-get? charities tx-sender) ERR_NOT_FOUND))
    )
    
    ;; Must be registered charity
    (asserts! (is-eq (get verification-status charity-info) STATUS_PENDING) ERR_INVALID_INPUT)
    
    ;; Record verification request
    (map-set verification-requests tx-sender {
      requested-block: stacks-block-height,
      documents-hash: documents-hash,
      notes: notes
    })
    
    (ok true)
  )
)

;; Deactivate charity (self or admin)
(define-public (deactivate-charity (charity-address principal))
  (let 
    (
      (charity-info (unwrap! (map-get? charities charity-address) ERR_NOT_FOUND))
    )
    
    ;; Only charity itself or admin can deactivate
    (asserts! 
      (or 
        (is-eq tx-sender charity-address)
        (is-eq tx-sender (var-get admin-address))
      )
      ERR_UNAUTHORIZED
    )
    
    ;; Update status
    (map-set charities charity-address (merge charity-info {
      active: false
    }))
    
    (ok true)
  )
)

;; Admin function to change admin address
(define-public (set-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin-address)) ERR_ADMIN_REQUIRED)
    (var-set admin-address new-admin)
    (ok true)
  )
)

;; Read-only Functions

;; Get charity information
(define-read-only (get-charity-info (charity-address principal))
  (map-get? charities charity-address)
)

;; Check if charity is verified
(define-read-only (is-charity-verified (charity-address principal))
  (match (map-get? charities charity-address)
    charity-info (is-eq (get verification-status charity-info) STATUS_VERIFIED)
    false
  )
)

;; Get charity verification request
(define-read-only (get-verification-request (charity-address principal))
  (map-get? verification-requests charity-address)
)

;; Get charity capacity status
(define-read-only (get-charity-capacity (charity-address principal))
  (match (map-get? charities charity-address)
    charity-info 
      (some {
        max-capacity: (get max-daily-capacity charity-info),
        current-used: (get current-capacity-used charity-info),
        capacity-level: (get capacity-level charity-info),
        last-update: (get last-capacity-update charity-info)
      })
    none
  )
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-registered: (var-get total-registered-charities),
    total-verified: (var-get total-verified-charities),
    total-donations-received: (var-get total-donations-received),
    admin-address: (var-get admin-address)
  }
)

;; Get capacity update history
(define-read-only (get-capacity-update (charity-address principal) (block-number uint))
  (map-get? capacity-updates { charity: charity-address, block: block-number })
)

;; Check admin status
(define-read-only (is-admin (address principal))
  (is-eq address (var-get admin-address))
)

;; Get current block height
(define-read-only (get-current-block)
  stacks-block-height
)

;; Private/Helper Functions

;; Helper to validate charity status for operations
(define-private (validate-charity-status (charity-address principal))
  (match (map-get? charities charity-address)
    charity-info
      (and
        (get active charity-info)
        (is-eq (get verification-status charity-info) STATUS_VERIFIED)
      )
    false
  )
)

;; Calculate capacity utilization percentage
(define-private (calculate-capacity-percentage (current uint) (maximum uint))
  (if (is-eq maximum u0)
    u0
    (/ (* current u100) maximum)
  )
)
