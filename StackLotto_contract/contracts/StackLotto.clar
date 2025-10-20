;; title: StackLotto
;; version: 1.0.0
;; summary: A weekly lottery draw system with ticket NFTs and verifiable random number generation
;; description: StackLotto allows users to purchase lottery tickets as NFTs, participate in weekly draws,
;;              and win prizes through verifiable random number generation.

;; traits
;; Note: NFT trait can be implemented if needed by uncommenting below
;; (impl-trait 'SP2PABAF9FTAJYNFZH93XENAJ8FVY99RRM50D2JG9.nft-trait.nft-trait)

;; token definitions
(define-non-fungible-token lottery-ticket uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-ticket (err u103))
(define-constant err-draw-not-active (err u104))
(define-constant err-draw-not-ended (err u105))
(define-constant err-already-drawn (err u106))
(define-constant err-insufficient-payment (err u107))
(define-constant err-no-tickets (err u108))
(define-constant err-transfer-failed (err u109))

;; Ticket price in microSTX (1 STX = 1,000,000 microSTX)
(define-constant ticket-price u1000000)

;; data vars
(define-data-var current-draw-id uint u0)
(define-data-var next-ticket-id uint u1)
(define-data-var contract-balance uint u0)

;; data maps

;; Draw information
(define-map draws
  uint
  {
    start-block: uint,
    end-block: uint,
    prize-pool: uint,
    total-tickets: uint,
    is-drawn: bool,
    winner-ticket-id: (optional uint),
    random-seed: (optional uint)
  }
)

;; Ticket information
(define-map ticket-info
  uint
  {
    draw-id: uint,
    owner: principal,
    purchase-block: uint
  }
)

;; Tickets by draw (mapping draw-id to list of ticket-ids)
(define-map draw-tickets
  uint
  (list 1000 uint)
)

;; User ticket count per draw
(define-map user-draw-tickets
  { user: principal, draw-id: uint }
  uint
)

;; NFT trait implementation
(define-read-only (get-last-token-id)
  (ok (- (var-get next-ticket-id) u1))
)

(define-read-only (get-token-uri (token-id uint))
  (ok (some "ipfs://QmStackLottoTicket"))
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? lottery-ticket token-id))
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-owner-only)
    (nft-transfer? lottery-ticket token-id sender recipient)
  )
)

;; public functions

;; Initialize a new draw
(define-public (start-new-draw (duration-blocks uint))
  (let
    (
      (new-draw-id (+ (var-get current-draw-id) u1))
      (start-block block-height)
      (end-block (+ block-height duration-blocks))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set draws new-draw-id {
      start-block: start-block,
      end-block: end-block,
      prize-pool: u0,
      total-tickets: u0,
      is-drawn: false,
      winner-ticket-id: none,
      random-seed: none
    })

    (var-set current-draw-id new-draw-id)
    (ok new-draw-id)
  )
)

;; Purchase a lottery ticket
(define-public (buy-ticket)
  (let
    (
      (draw-id (var-get current-draw-id))
      (ticket-id (var-get next-ticket-id))
      (draw-data (unwrap! (map-get? draws draw-id) err-not-found))
      (current-tickets (default-to (list) (map-get? draw-tickets draw-id)))
      (user-tickets (default-to u0 (map-get? user-draw-tickets { user: tx-sender, draw-id: draw-id })))
    )
    ;; Check if draw is active
    (asserts! (and
      (>= block-height (get start-block draw-data))
      (< block-height (get end-block draw-data))
      (is-eq (get is-drawn draw-data) false)
    ) err-draw-not-active)

    ;; Transfer payment from buyer to contract
    (unwrap! (stx-transfer? ticket-price tx-sender (as-contract tx-sender)) err-transfer-failed)

    ;; Mint NFT ticket
    (try! (nft-mint? lottery-ticket ticket-id tx-sender))

    ;; Store ticket information
    (map-set ticket-info ticket-id {
      draw-id: draw-id,
      owner: tx-sender,
      purchase-block: block-height
    })

    ;; Update draw tickets list
    (map-set draw-tickets draw-id (unwrap! (as-max-len? (append current-tickets ticket-id) u1000) err-no-tickets))

    ;; Update user ticket count
    (map-set user-draw-tickets
      { user: tx-sender, draw-id: draw-id }
      (+ user-tickets u1)
    )

    ;; Update draw data
    (map-set draws draw-id (merge draw-data {
      prize-pool: (+ (get prize-pool draw-data) ticket-price),
      total-tickets: (+ (get total-tickets draw-data) u1)
    }))

    ;; Update contract balance
    (var-set contract-balance (+ (var-get contract-balance) ticket-price))

    ;; Increment ticket ID
    (var-set next-ticket-id (+ ticket-id u1))

    (ok ticket-id)
  )
)

;; Perform the draw and select winner
(define-public (execute-draw (draw-id uint))
  (let
    (
      (draw-data (unwrap! (map-get? draws draw-id) err-not-found))
      (tickets (unwrap! (map-get? draw-tickets draw-id) err-no-tickets))
      (total-tickets (get total-tickets draw-data))
    )
    ;; Only owner can execute draw
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    ;; Check if draw period has ended
    (asserts! (>= block-height (get end-block draw-data)) err-draw-not-ended)

    ;; Check if draw hasn't been executed yet
    (asserts! (is-eq (get is-drawn draw-data) false) err-already-drawn)

    ;; Check if there are tickets
    (asserts! (> total-tickets u0) err-no-tickets)

    ;; Generate random seed using VRF-like mechanism (block height + hash)
    (let
      (
        (random-seed (generate-random-seed draw-id))
        (winner-index (mod random-seed total-tickets))
        (winner-ticket-id (unwrap! (element-at tickets winner-index) err-invalid-ticket))
      )
      ;; Update draw with winner information
      (map-set draws draw-id (merge draw-data {
        is-drawn: true,
        winner-ticket-id: (some winner-ticket-id),
        random-seed: (some random-seed)
      }))

      (ok winner-ticket-id)
    )
  )
)

;; Claim prize (winner claims their prize)
(define-public (claim-prize (draw-id uint))
  (let
    (
      (draw-data (unwrap! (map-get? draws draw-id) err-not-found))
      (winner-ticket-id (unwrap! (get winner-ticket-id draw-data) err-not-found))
      (ticket-data (unwrap! (map-get? ticket-info winner-ticket-id) err-invalid-ticket))
      (prize-amount (get prize-pool draw-data))
    )
    ;; Verify draw has been executed
    (asserts! (get is-drawn draw-data) err-draw-not-active)

    ;; Verify caller owns the winning ticket
    (asserts! (is-eq tx-sender (get owner ticket-data)) err-owner-only)

    ;; Transfer prize to winner
    (try! (as-contract (stx-transfer? prize-amount tx-sender (get owner ticket-data))))

    ;; Update contract balance
    (var-set contract-balance (- (var-get contract-balance) prize-amount))

    ;; Mark prize as claimed by setting prize-pool to 0
    (map-set draws draw-id (merge draw-data {
      prize-pool: u0
    }))

    (ok prize-amount)
  )
)

;; read only functions

;; Get current draw information
(define-read-only (get-current-draw)
  (let
    (
      (draw-id (var-get current-draw-id))
    )
    (map-get? draws draw-id)
  )
)

;; Get specific draw information
(define-read-only (get-draw (draw-id uint))
  (map-get? draws draw-id)
)

;; Get ticket information
(define-read-only (get-ticket-info (ticket-id uint))
  (map-get? ticket-info ticket-id)
)

;; Get all tickets for a draw
(define-read-only (get-draw-tickets (draw-id uint))
  (map-get? draw-tickets draw-id)
)

;; Get user's ticket count for a draw
(define-read-only (get-user-tickets (user principal) (draw-id uint))
  (default-to u0 (map-get? user-draw-tickets { user: user, draw-id: draw-id }))
)

;; Get current ticket price
(define-read-only (get-ticket-price)
  (ok ticket-price)
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (ok (var-get contract-balance))
)

;; Get current draw ID
(define-read-only (get-current-draw-id)
  (ok (var-get current-draw-id))
)

;; Check if a draw is active
(define-read-only (is-draw-active (draw-id uint))
  (match (map-get? draws draw-id)
    draw-data (ok (and
      (>= block-height (get start-block draw-data))
      (< block-height (get end-block draw-data))
      (is-eq (get is-drawn draw-data) false)
    ))
    (ok false)
  )
)

;; private functions

;; Generate pseudo-random seed using block data
(define-private (generate-random-seed (draw-id uint))
  (let
    (
      (block-hash (unwrap-panic (get-block-info? id-header-hash (- block-height u1))))
      (vrf-seed (unwrap-panic (get-block-info? vrf-seed (- block-height u1))))
      ;; Take first 16 bytes of each 32-byte buffer and cast to buff 16
      (block-hash-slice (unwrap-panic (as-max-len? (unwrap-panic (slice? block-hash u0 u16)) u16)))
      (vrf-seed-slice (unwrap-panic (as-max-len? (unwrap-panic (slice? vrf-seed u0 u16)) u16)))
    )
    ;; Combine block hash, VRF seed, draw-id and current block height for randomness
    (+
      (convert-buff-to-uint block-hash-slice)
      (convert-buff-to-uint vrf-seed-slice)
      draw-id
      block-height
    )
  )
)

;; Helper function to convert buffer to uint (big-endian)
(define-private (convert-buff-to-uint (input (buff 16)))
  (fold process-byte-be input u0)
)

;; Helper to add byte value in big-endian
(define-private (process-byte-be (byte (buff 1)) (acc uint))
  (+ (* acc u256) (convert-byte byte))
)

;; Convert single byte buffer to uint
(define-private (convert-byte (byte (buff 1)))
  (unwrap-panic (index-of 0x000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff byte))
)
