;; Fitness NFT Access - Token-Gated Community Fitness Centers
;; A decentralized membership system for gyms and fitness facilities

;; Define NFT trait
(define-non-fungible-token membership-pass uint)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-tier (err u104))
(define-constant err-membership-expired (err u105))
(define-constant err-class-full (err u106))
(define-constant err-already-booked (err u107))
(define-constant err-facility-closed (err u108))
(define-constant err-insufficient-tier (err u109))
(define-constant err-invalid-input (err u110))
(define-constant err-checkin-cooldown (err u111))
(define-constant err-membership-suspended (err u112))

;; Membership tier constants
(define-constant tier-basic u1)
(define-constant tier-premium u2)
(define-constant tier-elite u3)

;; Time constants (in blocks, assuming ~10 min per block)
(define-constant blocks-per-day u144)
(define-constant blocks-per-month u4320)
(define-constant blocks-per-year u52560)
(define-constant checkin-cooldown-blocks u6) ;; ~1 hour

;; Data Variables
(define-data-var last-token-id uint u0)
(define-data-var last-facility-id uint u0)
(define-data-var last-class-id uint u0)
(define-data-var total-memberships uint u0)
(define-data-var total-facilities uint u0)
(define-data-var total-classes uint u0)

;; Data Maps

;; Membership pass data
(define-map memberships
  uint
  {
    owner: principal,
    tier: uint,
    activated-at: uint,
    expires-at: uint,
    is-active: bool,
    total-checkins: uint,
    classes-attended: uint
  }
)

;; Facility information
(define-map facilities
  uint
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    required-tier: uint,
    capacity: uint,
    is-open: bool,
    total-checkins: uint
  }
)

;; Class schedules
(define-map classes
  uint
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    facility-id: uint,
    instructor: (string-ascii 50),
    scheduled-time: uint,
    duration-blocks: uint,
    capacity: uint,
    enrolled-count: uint,
    required-tier: uint,
    is-active: bool
  }
)

;; Check-in logs
(define-map checkin-history
  { member-id: uint, facility-id: uint, block-height: uint }
  { timestamp: uint }
)

;; Class bookings
(define-map class-bookings
  { member-id: uint, class-id: uint }
  { booked-at: uint, attended: bool }
)

;; Member's last check-in per facility
(define-map last-checkin
  { member-id: uint, facility-id: uint }
  { block-height: uint }
)

;; Tier pricing configuration
(define-map tier-prices
  uint
  { price: uint, duration-blocks: uint }
)

;; Member metadata
(define-map member-profiles
  principal
  {
    member-since: uint,
    total-tokens: uint,
    referral-count: uint
  }
)

;; Initialize tier pricing
(map-set tier-prices tier-basic { price: u50000000, duration-blocks: blocks-per-month })
(map-set tier-prices tier-premium { price: u100000000, duration-blocks: blocks-per-month })
(map-set tier-prices tier-elite { price: u200000000, duration-blocks: blocks-per-month })

;; Private Functions

(define-private (is-valid-tier (tier uint))
  (or (is-eq tier tier-basic)
      (or (is-eq tier tier-premium)
          (is-eq tier tier-elite)))
)

(define-private (get-current-block)
  stacks-block-height
)

;; Public Functions - Membership Management

;; Mint new membership pass
(define-public (mint-membership (recipient principal) (tier uint) (duration-months uint))
  (let
    (
      (token-id (+ (var-get last-token-id) u1))
      (current-block (get-current-block))
      (duration-in-blocks (* duration-months blocks-per-month))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (> duration-months u0) err-invalid-input)
    
    (try! (nft-mint? membership-pass token-id recipient))
    
    (map-set memberships token-id {
      owner: recipient,
      tier: tier,
      activated-at: current-block,
      expires-at: (+ current-block duration-in-blocks),
      is-active: true,
      total-checkins: u0,
      classes-attended: u0
    })
    
    ;; Update member profile
    (match (map-get? member-profiles recipient)
      profile (map-set member-profiles recipient {
        member-since: (get member-since profile),
        total-tokens: (+ (get total-tokens profile) u1),
        referral-count: (get referral-count profile)
      })
      (map-set member-profiles recipient {
        member-since: current-block,
        total-tokens: u1,
        referral-count: u0
      })
    )
    
    (var-set last-token-id token-id)
    (var-set total-memberships (+ (var-get total-memberships) u1))
    (ok token-id)
  )
)

;; Renew membership
(define-public (renew-membership (token-id uint) (additional-months uint))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
      (current-block (get-current-block))
      (additional-blocks (* additional-months blocks-per-month))
      (new-expiry (if (> (get expires-at membership) current-block)
                      (+ (get expires-at membership) additional-blocks)
                      (+ current-block additional-blocks)))
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-unauthorized)
    (asserts! (> additional-months u0) err-invalid-input)
    
    (map-set memberships token-id (merge membership {
      expires-at: new-expiry,
      is-active: true
    }))
    (ok new-expiry)
  )
)

;; Transfer membership
(define-public (transfer-membership (token-id uint) (sender principal) (recipient principal))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
    )
    (asserts! (is-eq (get owner membership) sender) err-unauthorized)
    (asserts! (is-eq tx-sender sender) err-unauthorized)
    
    (try! (nft-transfer? membership-pass token-id sender recipient))
    
    (map-set memberships token-id (merge membership { owner: recipient }))
    (ok true)
  )
)

;; Suspend membership (admin only)
(define-public (suspend-membership (token-id uint))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set memberships token-id (merge membership { is-active: false }))
    (ok true)
  )
)

;; Reactivate membership (admin only)
(define-public (reactivate-membership (token-id uint))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
      (current-block (get-current-block))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (get expires-at membership) current-block) err-membership-expired)
    
    (map-set memberships token-id (merge membership { is-active: true }))
    (ok true)
  )
)

;; Public Functions - Facility Management

;; Create new facility
(define-public (create-facility (name (string-ascii 50)) (description (string-ascii 200)) 
                                (required-tier uint) (capacity uint))
  (let
    (
      (facility-id (+ (var-get last-facility-id) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-tier required-tier) err-invalid-tier)
    (asserts! (> capacity u0) err-invalid-input)
    
    (map-set facilities facility-id {
      name: name,
      description: description,
      required-tier: required-tier,
      capacity: capacity,
      is-open: true,
      total-checkins: u0
    })
    
    (var-set last-facility-id facility-id)
    (var-set total-facilities (+ (var-get total-facilities) u1))
    (ok facility-id)
  )
)

;; Update facility status
(define-public (toggle-facility-status (facility-id uint))
  (let
    (
      (facility (unwrap! (map-get? facilities facility-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set facilities facility-id (merge facility { 
      is-open: (not (get is-open facility)) 
    }))
    (ok true)
  )
)

;; Check into facility
(define-public (checkin-facility (token-id uint) (facility-id uint))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
      (facility (unwrap! (map-get? facilities facility-id) err-not-found))
      (current-block (get-current-block))
      (last-checkin-data (map-get? last-checkin { member-id: token-id, facility-id: facility-id }))
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-unauthorized)
    (asserts! (get is-active membership) err-membership-suspended)
    (asserts! (> (get expires-at membership) current-block) err-membership-expired)
    (asserts! (get is-open facility) err-facility-closed)
    (asserts! (>= (get tier membership) (get required-tier facility)) err-insufficient-tier)
    
    ;; Check cooldown period
    (match last-checkin-data
      prev-checkin (asserts! 
        (>= (- current-block (get block-height prev-checkin)) checkin-cooldown-blocks)
        err-checkin-cooldown)
      true
    )
    
    ;; Record check-in
    (map-set checkin-history 
      { member-id: token-id, facility-id: facility-id, block-height: current-block }
      { timestamp: current-block }
    )
    
    (map-set last-checkin
      { member-id: token-id, facility-id: facility-id }
      { block-height: current-block }
    )
    
    ;; Update counters
    (map-set memberships token-id (merge membership {
      total-checkins: (+ (get total-checkins membership) u1)
    }))
    
    (map-set facilities facility-id (merge facility {
      total-checkins: (+ (get total-checkins facility) u1)
    }))
    
    (ok true)
  )
)

;; Public Functions - Class Management

;; Create fitness class
(define-public (create-class (name (string-ascii 50)) (description (string-ascii 200))
                            (facility-id uint) (instructor (string-ascii 50))
                            (scheduled-time uint) (duration-blocks uint)
                            (capacity uint) (required-tier uint))
  (let
    (
      (class-id (+ (var-get last-class-id) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? facilities facility-id)) err-not-found)
    (asserts! (is-valid-tier required-tier) err-invalid-tier)
    (asserts! (> capacity u0) err-invalid-input)
    (asserts! (> duration-blocks u0) err-invalid-input)
    
    (map-set classes class-id {
      name: name,
      description: description,
      facility-id: facility-id,
      instructor: instructor,
      scheduled-time: scheduled-time,
      duration-blocks: duration-blocks,
      capacity: capacity,
      enrolled-count: u0,
      required-tier: required-tier,
      is-active: true
    })
    
    (var-set last-class-id class-id)
    (var-set total-classes (+ (var-get total-classes) u1))
    (ok class-id)
  )
)

;; Book a class
(define-public (book-class (token-id uint) (class-id uint))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
      (class-data (unwrap! (map-get? classes class-id) err-not-found))
      (current-block (get-current-block))
      (booking-key { member-id: token-id, class-id: class-id })
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-unauthorized)
    (asserts! (get is-active membership) err-membership-suspended)
    (asserts! (> (get expires-at membership) current-block) err-membership-expired)
    (asserts! (get is-active class-data) err-not-found)
    (asserts! (>= (get tier membership) (get required-tier class-data)) err-insufficient-tier)
    (asserts! (< (get enrolled-count class-data) (get capacity class-data)) err-class-full)
    (asserts! (is-none (map-get? class-bookings booking-key)) err-already-booked)
    
    (map-set class-bookings booking-key {
      booked-at: current-block,
      attended: false
    })
    
    (map-set classes class-id (merge class-data {
      enrolled-count: (+ (get enrolled-count class-data) u1)
    }))
    
    (ok true)
  )
)

;; Mark class attendance
(define-public (mark-class-attendance (token-id uint) (class-id uint))
  (let
    (
      (booking-key { member-id: token-id, class-id: class-id })
      (booking (unwrap! (map-get? class-bookings booking-key) err-not-found))
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set class-bookings booking-key (merge booking { attended: true }))
    
    (map-set memberships token-id (merge membership {
      classes-attended: (+ (get classes-attended membership) u1)
    }))
    
    (ok true)
  )
)

;; Cancel class booking
(define-public (cancel-booking (token-id uint) (class-id uint))
  (let
    (
      (membership (unwrap! (map-get? memberships token-id) err-not-found))
      (class-data (unwrap! (map-get? classes class-id) err-not-found))
      (booking-key { member-id: token-id, class-id: class-id })
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? class-bookings booking-key)) err-not-found)
    
    (map-delete class-bookings booking-key)
    
    (map-set classes class-id (merge class-data {
      enrolled-count: (- (get enrolled-count class-data) u1)
    }))
    
    (ok true)
  )
)

;; Update tier pricing
(define-public (update-tier-price (tier uint) (new-price uint) (duration-blocks uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (> new-price u0) err-invalid-input)
    (asserts! (> duration-blocks u0) err-invalid-input)
    
    (map-set tier-prices tier { price: new-price, duration-blocks: duration-blocks })
    (ok true)
  )
)

;; Read-only Functions

;; Get membership details
(define-read-only (get-membership (token-id uint))
  (map-get? memberships token-id)
)

;; Get facility details
(define-read-only (get-facility (facility-id uint))
  (map-get? facilities facility-id)
)

;; Get class details
(define-read-only (get-class (class-id uint))
  (map-get? classes class-id)
)

;; Check if membership is valid
(define-read-only (is-membership-valid (token-id uint))
  (match (map-get? memberships token-id)
    membership (and 
      (get is-active membership)
      (> (get expires-at membership) stacks-block-height)
    )
    false
  )
)

;; Get member profile
(define-read-only (get-member-profile (member principal))
  (map-get? member-profiles member)
)

;; Get tier pricing
(define-read-only (get-tier-price (tier uint))
  (map-get? tier-prices tier)
)

;; Get class booking status
(define-read-only (get-booking-status (token-id uint) (class-id uint))
  (map-get? class-bookings { member-id: token-id, class-id: class-id })
)

;; Get total statistics
(define-read-only (get-contract-stats)
  {
    total-memberships: (var-get total-memberships),
    total-facilities: (var-get total-facilities),
    total-classes: (var-get total-classes),
    last-token-id: (var-get last-token-id)
  }
)

;; Get NFT owner
(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? membership-pass token-id))
)

;; Get last token ID
(define-read-only (get-last-token-id)
  (ok (var-get last-token-id))
)

;; Get token URI (placeholder)
(define-read-only (get-token-uri (token-id uint))
  (ok none)
)

;; Check facility access eligibility
(define-read-only (can-access-facility (token-id uint) (facility-id uint))
  (match (map-get? memberships token-id)
    membership
      (match (map-get? facilities facility-id)
        facility
          (ok (and
            (get is-active membership)
            (> (get expires-at membership) stacks-block-height)
            (>= (get tier membership) (get required-tier facility))
            (get is-open facility)
          ))
        (ok false)
      )
    (ok false)
  )
)

;; title: fitness-membership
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

