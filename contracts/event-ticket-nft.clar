;; NFT Event Ticket with Refund Logic
;; A smart contract that manages event tickets as NFTs with automated refund capabilities

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-event-not-found (err u101))
(define-constant err-ticket-not-found (err u102))
(define-constant err-event-full (err u103))
(define-constant err-incorrect-payment (err u104))
(define-constant err-already-refunded (err u105))
(define-constant err-event-not-canceled (err u106))
(define-constant err-not-ticket-owner (err u107))
(define-constant err-invalid-params (err u108))

;; Data Variables
(define-data-var last-event-id uint u0)
(define-data-var last-ticket-id uint u0)

;; Data Maps

;; Event storage
(define-map events
  { event-id: uint }
  {
    organizer: principal,
    event-name: (string-ascii 100),
    event-description: (string-ascii 500),
    ticket-price: uint,
    max-capacity: uint,
    tickets-sold: uint,
    is-canceled: bool,
    total-revenue: uint,
    refunds-processed: uint
  }
)

;; Ticket (NFT) storage
(define-map tickets
  { ticket-id: uint }
  {
    event-id: uint,
    owner: principal,
    ticket-number: uint,
    purchase-price: uint,
    is-refunded: bool
  }
)

;; Track tickets by owner for enumeration
(define-map owner-tickets
  { owner: principal, ticket-id: uint }
  { owned: bool }
)

;; Track ticket count per owner
(define-map owner-ticket-count
  { owner: principal }
  { count: uint }
)

;; NFT metadata
(define-non-fungible-token event-ticket uint)

;; Read-only functions

(define-read-only (get-last-event-id)
  (ok (var-get last-event-id))
)

(define-read-only (get-last-ticket-id)
  (ok (var-get last-ticket-id))
)

(define-read-only (get-event (event-id uint))
  (ok (map-get? events { event-id: event-id }))
)

(define-read-only (get-ticket (ticket-id uint))
  (ok (map-get? tickets { ticket-id: ticket-id }))
)

(define-read-only (get-ticket-owner (ticket-id uint))
  (ok (nft-get-owner? event-ticket ticket-id))
)

(define-read-only (get-owner-ticket-count (owner principal))
  (ok (default-to { count: u0 } (map-get? owner-ticket-count { owner: owner })))
)

(define-read-only (is-event-canceled (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data (ok (get is-canceled event-data))
    err-event-not-found
  )
)

(define-read-only (get-event-tickets-sold (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data (ok (get tickets-sold event-data))
    err-event-not-found
  )
)

(define-read-only (get-event-organizer (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data (ok (get organizer event-data))
    err-event-not-found
  )
)

(define-read-only (check-ticket-refund-status (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data (ok (get is-refunded ticket-data))
    err-ticket-not-found
  )
)

(define-read-only (get-event-revenue (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data (ok (get total-revenue event-data))
    err-event-not-found
  )
)

(define-read-only (calculate-refund-amount (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data
      (if (get is-refunded ticket-data)
        (ok u0)
        (ok (get purchase-price ticket-data))
      )
    err-ticket-not-found
  )
)

;; Private functions

(define-private (increment-owner-count (owner principal))
  (let
    (
      (current-count (get count (default-to { count: u0 } (map-get? owner-ticket-count { owner: owner }))))
    )
    (map-set owner-ticket-count
      { owner: owner }
      { count: (+ current-count u1) }
    )
  )
)

(define-private (decrement-owner-count (owner principal))
  (let
    (
      (current-count (get count (default-to { count: u0 } (map-get? owner-ticket-count { owner: owner }))))
    )
    (if (> current-count u0)
      (map-set owner-ticket-count
        { owner: owner }
        { count: (- current-count u1) }
      )
      true
    )
  )
)

;; Public functions

;; Create a new event
(define-public (create-event 
    (event-name (string-ascii 100))
    (event-description (string-ascii 500))
    (ticket-price uint)
    (max-capacity uint)
  )
  (let
    (
      (new-event-id (+ (var-get last-event-id) u1))
    )
    (asserts! (> max-capacity u0) err-invalid-params)
    (asserts! (> ticket-price u0) err-invalid-params)
    
    (map-set events
      { event-id: new-event-id }
      {
        organizer: tx-sender,
        event-name: event-name,
        event-description: event-description,
        ticket-price: ticket-price,
        max-capacity: max-capacity,
        tickets-sold: u0,
        is-canceled: false,
        total-revenue: u0,
        refunds-processed: u0
      }
    )
    
    (var-set last-event-id new-event-id)
    (ok new-event-id)
  )
)

;; Purchase a ticket (mint NFT)
(define-public (purchase-ticket (event-id uint))
  (let
    (
      (event-data (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
      (ticket-price (get ticket-price event-data))
      (tickets-sold (get tickets-sold event-data))
      (max-capacity (get max-capacity event-data))
      (new-ticket-id (+ (var-get last-ticket-id) u1))
      (new-ticket-number (+ tickets-sold u1))
    )
    
    ;; Validate event is not canceled and has capacity
    (asserts! (not (get is-canceled event-data)) err-event-not-canceled)
    (asserts! (< tickets-sold max-capacity) err-event-full)
    
    ;; Transfer payment from buyer to contract
    (try! (stx-transfer? ticket-price tx-sender (as-contract tx-sender)))
    
    ;; Mint the NFT ticket
    (try! (nft-mint? event-ticket new-ticket-id tx-sender))
    
    ;; Store ticket data
    (map-set tickets
      { ticket-id: new-ticket-id }
      {
        event-id: event-id,
        owner: tx-sender,
        ticket-number: new-ticket-number,
        purchase-price: ticket-price,
        is-refunded: false
      }
    )
    
    ;; Update owner tracking
    (map-set owner-tickets
      { owner: tx-sender, ticket-id: new-ticket-id }
      { owned: true }
    )
    (increment-owner-count tx-sender)
    
    ;; Update event data
    (map-set events
      { event-id: event-id }
      (merge event-data {
        tickets-sold: new-ticket-number,
        total-revenue: (+ (get total-revenue event-data) ticket-price)
      })
    )
    
    (var-set last-ticket-id new-ticket-id)
    (ok new-ticket-id)
  )
)

;; Transfer ticket to another user
(define-public (transfer-ticket (ticket-id uint) (recipient principal))
  (let
    (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
      (current-owner (unwrap! (nft-get-owner? event-ticket ticket-id) err-ticket-not-found))
    )
    
    ;; Verify sender is current owner
    (asserts! (is-eq tx-sender current-owner) err-not-ticket-owner)
    
    ;; Prevent transfer of refunded tickets
    (asserts! (not (get is-refunded ticket-data)) err-already-refunded)
    
    ;; Transfer NFT
    (try! (nft-transfer? event-ticket ticket-id tx-sender recipient))
    
    ;; Update ticket owner
    (map-set tickets
      { ticket-id: ticket-id }
      (merge ticket-data { owner: recipient })
    )
    
    ;; Update owner tracking
    (map-delete owner-tickets { owner: tx-sender, ticket-id: ticket-id })
    (map-set owner-tickets
      { owner: recipient, ticket-id: ticket-id }
      { owned: true }
    )
    
    (decrement-owner-count tx-sender)
    (increment-owner-count recipient)
    
    (ok true)
  )
)

;; Cancel an event (only organizer)
(define-public (cancel-event (event-id uint))
  (let
    (
      (event-data (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
    )
    
    ;; Only organizer can cancel
    (asserts! (is-eq tx-sender (get organizer event-data)) err-unauthorized)
    
    ;; Can't cancel an already canceled event
    (asserts! (not (get is-canceled event-data)) err-invalid-params)
    
    ;; Mark event as canceled
    (map-set events
      { event-id: event-id }
      (merge event-data { is-canceled: true })
    )
    
    (ok true)
  )
)

;; Claim refund for a ticket (when event is canceled)
(define-public (claim-refund (ticket-id uint))
  (let
    (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
      (event-id (get event-id ticket-data))
      (event-data (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
      (ticket-owner (unwrap! (nft-get-owner? event-ticket ticket-id) err-ticket-not-found))
      (refund-amount (get purchase-price ticket-data))
    )
    
    ;; Verify caller is ticket owner
    (asserts! (is-eq tx-sender ticket-owner) err-not-ticket-owner)
    
    ;; Verify event is canceled
    (asserts! (get is-canceled event-data) err-event-not-canceled)
    
    ;; Verify ticket hasn't been refunded already
    (asserts! (not (get is-refunded ticket-data)) err-already-refunded)
    
    ;; Process refund from contract to ticket owner
    (try! (as-contract (stx-transfer? refund-amount tx-sender ticket-owner)))
    
    ;; Mark ticket as refunded
    (map-set tickets
      { ticket-id: ticket-id }
      (merge ticket-data { is-refunded: true })
    )
    
    ;; Update event refund tracking
    (map-set events
      { event-id: event-id }
      (merge event-data {
        refunds-processed: (+ (get refunds-processed event-data) u1)
      })
    )
    
    (ok refund-amount)
  )
)

;; Get event details (formatted response)
(define-read-only (get-event-details (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data
      (ok {
        event-id: event-id,
        organizer: (get organizer event-data),
        event-name: (get event-name event-data),
        event-description: (get event-description event-data),
        ticket-price: (get ticket-price event-data),
        max-capacity: (get max-capacity event-data),
        tickets-sold: (get tickets-sold event-data),
        is-canceled: (get is-canceled event-data),
        total-revenue: (get total-revenue event-data),
        refunds-processed: (get refunds-processed event-data),
        available-tickets: (- (get max-capacity event-data) (get tickets-sold event-data))
      })
    err-event-not-found
  )
)

;; Get ticket details (formatted response)
(define-read-only (get-ticket-details (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data
      (ok {
        ticket-id: ticket-id,
        event-id: (get event-id ticket-data),
        owner: (get owner ticket-data),
        ticket-number: (get ticket-number ticket-data),
        purchase-price: (get purchase-price ticket-data),
        is-refunded: (get is-refunded ticket-data)
      })
    err-ticket-not-found
  )
)

;; Batch purchase tickets
(define-public (batch-purchase-tickets (event-id uint) (quantity uint))
  (let
    (
      (event-data (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
      (available (- (get max-capacity event-data) (get tickets-sold event-data)))
    )
    
    ;; Validate quantity
    (asserts! (> quantity u0) err-invalid-params)
    (asserts! (<= quantity available) err-event-full)
    (asserts! (not (get is-canceled event-data)) err-event-not-canceled)
    
    ;; Purchase tickets one by one
    (fold purchase-ticket-fold
      (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)
      { event-id: event-id, count: quantity, purchased: u0, last-id: u0 }
    )
    
    (ok true)
  )
)

;; Helper for batch purchase
(define-private (purchase-ticket-fold (index uint) (state { event-id: uint, count: uint, purchased: uint, last-id: uint }))
  (if (< (get purchased state) (get count state))
    (match (purchase-ticket (get event-id state))
      success
        {
          event-id: (get event-id state),
          count: (get count state),
          purchased: (+ (get purchased state) u1),
          last-id: success
        }
      error state
    )
    state
  )
)

;; Withdraw contract balance (only owner, for emergencies)
(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (ok true)
  )
)

;; title: event-ticket-nft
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

