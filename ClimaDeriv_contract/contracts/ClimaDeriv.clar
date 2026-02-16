;; title: ClimaDeriv
;; version: 1.0.0
;; summary: Decentralized derivatives tracking climate events, precipitation levels, and catastrophe risk premiums
;; description: A smart contract for creating and managing climate-based derivative contracts with oracle support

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
(define-constant err-invalid-params (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-contract-expired (err u105))
(define-constant err-contract-not-expired (err u106))
(define-constant err-insufficient-collateral (err u107))
(define-constant err-already-settled (err u108))
(define-constant err-not-oracle (err u109))

;; Event types
(define-constant EVENT-PRECIPITATION u1)
(define-constant EVENT-TEMPERATURE u2)
(define-constant EVENT-CATASTROPHE u3)

;; Contract status
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-EXPIRED u2)
(define-constant STATUS-SETTLED u3)

;; data vars
;;
(define-data-var contract-nonce uint u0)
(define-data-var oracle-address principal contract-owner)
(define-data-var platform-fee-percentage uint u100) ;; 1% = 100 basis points

;; data maps
;;

;; Climate derivative contracts
(define-map derivative-contracts
  uint
  {
    creator: principal,
    counterparty: (optional principal),
    event-type: uint,
    strike-value: uint,
    payout-amount: uint,
    premium: uint,
    collateral: uint,
    expiry-block: uint,
    status: uint,
    location-id: (string-ascii 50),
    created-at: uint
  }
)

;; Climate event data reported by oracle
(define-map climate-events
  {contract-id: uint, block-height: uint}
  {
    event-type: uint,
    measured-value: uint,
    location-id: (string-ascii 50),
    reported-by: principal,
    timestamp: uint
  }
)

;; Settlement records
(define-map settlements
  uint
  {
    contract-id: uint,
    winner: principal,
    payout: uint,
    settled-at: uint,
    final-value: uint
  }
)

;; Authorized oracles
(define-map authorized-oracles
  principal
  bool
)

;; Risk premiums by event type and location
(define-map risk-premiums
  {event-type: uint, location-id: (string-ascii 50)}
  {
    base-premium: uint,
    risk-multiplier: uint,
    last-updated: uint
  }
)

;; User balances for collateral
(define-map user-balances
  principal
  uint
)

;; public functions
;;

;; Initialize oracle
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-oracles contract-owner true)
    (ok true)
  )
)

;; Add authorized oracle
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles oracle true))
  )
)

;; Remove oracle
(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-oracles oracle))
  )
)

;; Update risk premium for a location and event type
(define-public (update-risk-premium (event-type uint) (location (string-ascii 50)) (base-premium uint) (risk-multiplier uint))
  (begin
    (asserts! (is-authorized-oracle tx-sender) err-not-oracle)
    (ok (map-set risk-premiums
      {event-type: event-type, location-id: location}
      {
        base-premium: base-premium,
        risk-multiplier: risk-multiplier,
        last-updated: burn-block-height
      }
    ))
  )
)

;; Deposit collateral
(define-public (deposit-collateral (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? user-balances tx-sender)))
    )
    (ok (map-set user-balances tx-sender (+ current-balance amount)))
  )
)

;; Withdraw collateral
(define-public (withdraw-collateral (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? user-balances tx-sender)))
    )
    (asserts! (>= current-balance amount) err-insufficient-collateral)
    (ok (map-set user-balances tx-sender (- current-balance amount)))
  )
)

;; Create a new derivative contract
(define-public (create-derivative
    (event-type uint)
    (strike-value uint)
    (payout-amount uint)
    (premium uint)
    (collateral uint)
    (expiry-block uint)
    (location (string-ascii 50)))
  (let
    (
      (contract-id (var-get contract-nonce))
      (user-balance (default-to u0 (map-get? user-balances tx-sender)))
    )
    (asserts! (> payout-amount u0) err-invalid-params)
    (asserts! (> expiry-block burn-block-height) err-invalid-params)
    (asserts! (>= user-balance collateral) err-insufficient-collateral)

    ;; Deduct collateral from user balance
    (map-set user-balances tx-sender (- user-balance collateral))

    ;; Create the derivative contract
    (map-set derivative-contracts contract-id
      {
        creator: tx-sender,
        counterparty: none,
        event-type: event-type,
        strike-value: strike-value,
        payout-amount: payout-amount,
        premium: premium,
        collateral: collateral,
        expiry-block: expiry-block,
        status: STATUS-ACTIVE,
        location-id: location,
        created-at: burn-block-height
      }
    )

    (var-set contract-nonce (+ contract-id u1))
    (ok contract-id)
  )
)

;; Take the other side of a derivative contract
(define-public (accept-derivative (contract-id uint))
  (let
    (
      (contract (unwrap! (map-get? derivative-contracts contract-id) err-not-found))
      (user-balance (default-to u0 (map-get? user-balances tx-sender)))
      (required-collateral (get premium contract))
    )
    (asserts! (is-none (get counterparty contract)) err-already-exists)
    (asserts! (is-eq (get status contract) STATUS-ACTIVE) err-invalid-params)
    (asserts! (>= user-balance required-collateral) err-insufficient-collateral)
    (asserts! (not (is-eq tx-sender (get creator contract))) err-invalid-params)

    ;; Deduct premium from counterparty balance
    (map-set user-balances tx-sender (- user-balance required-collateral))

    ;; Update contract with counterparty
    (ok (map-set derivative-contracts contract-id
      (merge contract {counterparty: (some tx-sender)})
    ))
  )
)

;; Oracle reports climate event data
(define-public (report-climate-event
    (contract-id uint)
    (measured-value uint)
    (event-type uint)
    (location (string-ascii 50)))
  (let
    (
      (contract (unwrap! (map-get? derivative-contracts contract-id) err-not-found))
    )
    (asserts! (is-authorized-oracle tx-sender) err-not-oracle)
    (asserts! (>= burn-block-height (get expiry-block contract)) err-contract-not-expired)
    (asserts! (is-eq (get event-type contract) event-type) err-invalid-params)
    (asserts! (is-eq (get location-id contract) location) err-invalid-params)

    (ok (map-set climate-events
      {contract-id: contract-id, block-height: burn-block-height}
      {
        event-type: event-type,
        measured-value: measured-value,
        location-id: location,
        reported-by: tx-sender,
        timestamp: burn-block-height
      }
    ))
  )
)

;; Settle a derivative contract based on oracle data
(define-public (settle-contract (contract-id uint))
  (let
    (
      (contract (unwrap! (map-get? derivative-contracts contract-id) err-not-found))
      (event-data (unwrap! (map-get? climate-events {contract-id: contract-id, block-height: burn-block-height}) err-not-found))
      (measured-value (get measured-value event-data))
      (strike-value (get strike-value contract))
      (payout (get payout-amount contract))
      (collateral (get collateral contract))
      (premium (get premium contract))
      (creator (get creator contract))
      (counterparty-opt (get counterparty contract))
    )
    (asserts! (>= burn-block-height (get expiry-block contract)) err-contract-not-expired)
    (asserts! (is-eq (get status contract) STATUS-ACTIVE) err-already-settled)
    (asserts! (is-some counterparty-opt) err-invalid-params)

    (let
      (
        (counterparty (unwrap-panic counterparty-opt))
        (creator-wins (>= measured-value strike-value))
        (winner (if creator-wins creator counterparty))
        (loser (if creator-wins counterparty creator))
        (platform-fee (/ (* payout (var-get platform-fee-percentage)) u10000))
        (net-payout (- payout platform-fee))
      )

      ;; Update winner's balance
      (map-set user-balances winner
        (+ (default-to u0 (map-get? user-balances winner)) net-payout)
      )

      ;; Return collateral to loser if applicable
      (if (not creator-wins)
        (map-set user-balances creator
          (+ (default-to u0 (map-get? user-balances creator)) collateral)
        )
        true
      )

      ;; Record settlement
      (map-set settlements contract-id
        {
          contract-id: contract-id,
          winner: winner,
          payout: net-payout,
          settled-at: burn-block-height,
          final-value: measured-value
        }
      )

      ;; Mark contract as settled
      (map-set derivative-contracts contract-id
        (merge contract {status: STATUS-SETTLED})
      )

      (ok {winner: winner, payout: net-payout})
    )
  )
)

;; read only functions
;;

;; Check if address is authorized oracle
(define-read-only (is-authorized-oracle (address principal))
  (default-to false (map-get? authorized-oracles address))
)

;; Get derivative contract details
(define-read-only (get-derivative-contract (contract-id uint))
  (ok (map-get? derivative-contracts contract-id))
)

;; Get climate event data
(define-read-only (get-climate-event (contract-id uint) (block uint))
  (ok (map-get? climate-events {contract-id: contract-id, block-height: block}))
)

;; Get settlement details
(define-read-only (get-settlement (contract-id uint))
  (ok (map-get? settlements contract-id))
)

;; Get user balance
(define-read-only (get-user-balance (user principal))
  (ok (default-to u0 (map-get? user-balances user)))
)

;; Get risk premium for location and event type
(define-read-only (get-risk-premium (event-type uint) (location (string-ascii 50)))
  (ok (map-get? risk-premiums {event-type: event-type, location-id: location}))
)

;; Get current contract nonce
(define-read-only (get-contract-nonce)
  (ok (var-get contract-nonce))
)

;; Get platform fee percentage
(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)

;; private functions
;;

;; Calculate catastrophe risk premium
(define-private (calculate-catastrophe-premium (base-premium uint) (risk-multiplier uint))
  (* base-premium risk-multiplier)
)
