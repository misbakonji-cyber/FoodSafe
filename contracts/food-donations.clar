;; title: food-donations
;; version: 1.0.0
;; summary: Main contract for FoodSafe food donation management system
;; description: Handles donor registration, donation creation, claiming, and tracking

;; Constants
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_INPUT (err u400))
(define-constant ERR_DONATION_EXPIRED (err u410))
(define-constant ERR_DONATION_CLAIMED (err u411))
(define-constant ERR_INSUFFICIENT_QUANTITY (err u412))
(define-constant CONTRACT_OWNER tx-sender)

;; Status constants
(define-constant STATUS_AVAILABLE u1)
(define-constant STATUS_CLAIMED u2)
(define-constant STATUS_COMPLETED u3)
(define-constant STATUS_EXPIRED u4)

;; Data Variables
(define-data-var next-donation-id uint u1)
(define-data-var total-donations-created uint u0)
(define-data-var total-donations-completed uint u0)
(define-data-var total-food-donated uint u0)

;; Data Maps

;; Donor registry with business information
(define-map donors
  principal
  {
    name: (string-ascii 100),
    business-type: (string-ascii 50),
    location: (string-ascii 200),
    phone: (string-ascii 20),
    email: (string-ascii 100),
    reputation-score: uint,
    total-donations: uint,
    registration-block: uint,
    active: bool
  }
)

;; Main donations registry
(define-map donations
  uint ;; donation-id
  {
    donor: principal,
    food-type: (string-ascii 100),
    description: (string-ascii 500),
    quantity: uint, ;; in pounds or units
    expiry-block: uint,
    pickup-location: (string-ascii 200),
    contact-info: (string-ascii 100),
    created-block: uint,
    status: uint,
    claimed-by: (optional principal),
    claimed-block: (optional uint),
    completed-block: (optional uint),
    urgency-level: uint ;; 1=low, 2=medium, 3=high
  }
)

;; Track donations by donor for easy querying
(define-map donor-donations
  { donor: principal, donation-id: uint }
  bool
)

;; Track available donations for efficient lookup
(define-map available-donations
  uint ;; donation-id
  bool ;; true if available
)

;; Public Functions

;; Register a new donor (food business)
(define-public (register-donor 
  (name (string-ascii 100))
  (business-type (string-ascii 50))
  (location (string-ascii 200))
  (phone (string-ascii 20))
  (email (string-ascii 100)))
  (begin
    ;; Check if donor already exists
    (asserts! (is-none (map-get? donors tx-sender)) ERR_ALREADY_EXISTS)
    
    ;; Validate required fields
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    (asserts! (> (len business-type) u0) ERR_INVALID_INPUT)
    (asserts! (> (len location) u0) ERR_INVALID_INPUT)
    
    ;; Create donor profile
    (map-set donors tx-sender {
      name: name,
      business-type: business-type,
      location: location,
      phone: phone,
      email: email,
      reputation-score: u100, ;; Start with perfect score
      total-donations: u0,
      registration-block: stacks-block-height,
      active: true
    })
    
    (ok true)
  )
)

;; Create a new food donation
(define-public (create-donation
  (food-type (string-ascii 100))
  (description (string-ascii 500))
  (quantity uint)
  (expiry-blocks uint) ;; blocks until expiry
  (pickup-location (string-ascii 200))
  (contact-info (string-ascii 100))
  (urgency-level uint))
  (let 
    (
      (donation-id (var-get next-donation-id))
      (donor-info (unwrap! (map-get? donors tx-sender) ERR_UNAUTHORIZED))
    )
    
    ;; Validate donor is registered and active
    (asserts! (get active donor-info) ERR_UNAUTHORIZED)
    
    ;; Validate input parameters
    (asserts! (> (len food-type) u0) ERR_INVALID_INPUT)
    (asserts! (> quantity u0) ERR_INVALID_INPUT)
    (asserts! (> expiry-blocks u0) ERR_INVALID_INPUT)
    (asserts! (<= urgency-level u3) ERR_INVALID_INPUT)
    (asserts! (>= urgency-level u1) ERR_INVALID_INPUT)
    
    ;; Create the donation record
    (map-set donations donation-id {
      donor: tx-sender,
      food-type: food-type,
      description: description,
      quantity: quantity,
      expiry-block: (+ stacks-block-height expiry-blocks),
      pickup-location: pickup-location,
      contact-info: contact-info,
      created-block: stacks-block-height,
      status: STATUS_AVAILABLE,
      claimed-by: none,
      claimed-block: none,
      completed-block: none,
      urgency-level: urgency-level
    })
    
    ;; Track donation for donor
    (map-set donor-donations { donor: tx-sender, donation-id: donation-id } true)
    
    ;; Mark as available
    (map-set available-donations donation-id true)
    
    ;; Update donor stats
    (map-set donors tx-sender (merge donor-info { 
      total-donations: (+ (get total-donations donor-info) u1) 
    }))
    
    ;; Update global stats
    (var-set next-donation-id (+ donation-id u1))
    (var-set total-donations-created (+ (var-get total-donations-created) u1))
    
    (ok donation-id)
  )
)

;; Claim a donation (for charities)
(define-public (claim-donation (donation-id uint))
  (let 
    (
      (donation-info (unwrap! (map-get? donations donation-id) ERR_NOT_FOUND))
    )
    
    ;; Validate donation is available
    (asserts! (is-eq (get status donation-info) STATUS_AVAILABLE) ERR_DONATION_CLAIMED)
    
    ;; Check if donation has expired
    (asserts! (< stacks-block-height (get expiry-block donation-info)) ERR_DONATION_EXPIRED)
    
    ;; Update donation status
    (map-set donations donation-id (merge donation-info {
      status: STATUS_CLAIMED,
      claimed-by: (some tx-sender),
      claimed-block: (some stacks-block-height)
    }))
    
    ;; Remove from available donations
    (map-delete available-donations donation-id)
    
    (ok true)
  )
)

;; Complete a donation (mark as transferred)
(define-public (complete-donation (donation-id uint))
  (let 
    (
      (donation-info (unwrap! (map-get? donations donation-id) ERR_NOT_FOUND))
    )
    
    ;; Only the claimer can complete the donation
    (asserts! 
      (is-eq (some tx-sender) (get claimed-by donation-info)) 
      ERR_UNAUTHORIZED
    )
    
    ;; Validate donation is in claimed status
    (asserts! (is-eq (get status donation-info) STATUS_CLAIMED) ERR_INVALID_INPUT)
    
    ;; Update donation status
    (map-set donations donation-id (merge donation-info {
      status: STATUS_COMPLETED,
      completed-block: (some stacks-block-height)
    }))
    
    ;; Update global statistics
    (var-set total-donations-completed (+ (var-get total-donations-completed) u1))
    (var-set total-food-donated (+ (var-get total-food-donated) (get quantity donation-info)))
    
    ;; Update donor reputation (successful completion)
    (let 
      (
        (donor (get donor donation-info))
        (donor-info (unwrap! (map-get? donors donor) ERR_NOT_FOUND))
      )
      (map-set donors donor (merge donor-info {
        reputation-score: (if (< (get reputation-score donor-info) u150) 
                            (+ (get reputation-score donor-info) u1) 
                            u150)
      }))
    )
    
    (ok true)
  )
)

;; Cancel a donation (donor only)
(define-public (cancel-donation (donation-id uint))
  (let 
    (
      (donation-info (unwrap! (map-get? donations donation-id) ERR_NOT_FOUND))
    )
    
    ;; Only donor can cancel their donation
    (asserts! (is-eq tx-sender (get donor donation-info)) ERR_UNAUTHORIZED)
    
    ;; Can only cancel available donations
    (asserts! (is-eq (get status donation-info) STATUS_AVAILABLE) ERR_INVALID_INPUT)
    
    ;; Update status to expired (reusing expired status for cancelled)
    (map-set donations donation-id (merge donation-info {
      status: STATUS_EXPIRED
    }))
    
    ;; Remove from available donations
    (map-delete available-donations donation-id)
    
    (ok true)
  )
)

;; Read-only functions

;; Get donor information
(define-read-only (get-donor-info (donor principal))
  (map-get? donors donor)
)

;; Get donation details
(define-read-only (get-donation-details (donation-id uint))
  (map-get? donations donation-id)
)

;; Check if donation is available
(define-read-only (is-donation-available (donation-id uint))
  (default-to false (map-get? available-donations donation-id))
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-donations-created: (var-get total-donations-created),
    total-donations-completed: (var-get total-donations-completed),
    total-food-donated: (var-get total-food-donated),
    next-donation-id: (var-get next-donation-id)
  }
)

;; Get current block height (utility function)
(define-read-only (get-current-block)
  stacks-block-height
)

;; Check if donation has expired
(define-read-only (is-donation-expired (donation-id uint))
  (match (map-get? donations donation-id)
    donation-info (>= stacks-block-height (get expiry-block donation-info))
    false
  )
)

;; Private Functions

;; Cleanup expired donations (can be called by anyone)
(define-public (cleanup-expired-donations (donation-ids (list 20 uint)))
  (begin
    (map cleanup-single-expired donation-ids)
    (ok true)
  )
)

;; Helper function to cleanup a single expired donation
(define-private (cleanup-single-expired (donation-id uint))
  (match (map-get? donations donation-id)
    donation-info
      (if (and 
            (is-eq (get status donation-info) STATUS_AVAILABLE)
            (>= stacks-block-height (get expiry-block donation-info))
          )
          (begin
            (map-set donations donation-id (merge donation-info {
              status: STATUS_EXPIRED
            }))
            (map-delete available-donations donation-id)
            true
          )
          false
      )
    false
  )
)
