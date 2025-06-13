(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_POOL_NOT_FOUND (err u101))
(define-constant ERR_INSUFFICIENT_FUNDS (err u102))
(define-constant ERR_ALREADY_MEMBER (err u103))
(define-constant ERR_NOT_MEMBER (err u104))
(define-constant ERR_CLAIM_NOT_FOUND (err u105))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u106))
(define-constant ERR_INSUFFICIENT_VOTES (err u107))
(define-constant ERR_ALREADY_VOTED (err u108))
(define-constant ERR_INVALID_AMOUNT (err u109))
(define-constant ERR_POOL_INACTIVE (err u110))

(define-data-var pool-counter uint u0)
(define-data-var claim-counter uint u0)

(define-map pools
  { pool-id: uint }
  {
    name: (string-ascii 50),
    admin: principal,
    premium-amount: uint,
    total-funds: uint,
    member-count: uint,
    active: bool,
    created-at: uint
  }
)

(define-map pool-members
  { pool-id: uint, member: principal }
  {
    joined-at: uint,
    premium-paid: uint,
    last-payment: uint,
    active: bool
  }
)

(define-map claims
  { claim-id: uint }
  {
    pool-id: uint,
    claimant: principal,
    amount: uint,
    description: (string-ascii 200),
    status: (string-ascii 20),
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    processed-at: (optional uint)
  }
)

(define-map claim-votes
  { claim-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

(define-public (create-pool (name (string-ascii 50)) (premium-amount uint))
  (let
    (
      (new-pool-id (+ (var-get pool-counter) u1))
    )
    (asserts! (> premium-amount u0) ERR_INVALID_AMOUNT)
    (map-set pools
      { pool-id: new-pool-id }
      {
        name: name,
        admin: tx-sender,
        premium-amount: premium-amount,
        total-funds: u0,
        member-count: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    (var-set pool-counter new-pool-id)
    (ok new-pool-id)
  )
)

(define-public (join-pool (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (premium (get premium-amount pool))
    )
    (asserts! (get active pool) ERR_POOL_INACTIVE)
    (asserts! (is-none (map-get? pool-members { pool-id: pool-id, member: tx-sender })) ERR_ALREADY_MEMBER)
    (asserts! (>= (stx-get-balance tx-sender) premium) ERR_INSUFFICIENT_FUNDS)
    
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    (map-set pool-members
      { pool-id: pool-id, member: tx-sender }
      {
        joined-at: stacks-block-height,
        premium-paid: premium,
        last-payment: stacks-block-height,
        active: true
      }
    )
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        total-funds: (+ (get total-funds pool) premium),
        member-count: (+ (get member-count pool) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (pay-premium (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
      (premium (get premium-amount pool))
    )
    (asserts! (get active pool) ERR_POOL_INACTIVE)
    (asserts! (get active member-data) ERR_NOT_MEMBER)
    (asserts! (>= (stx-get-balance tx-sender) premium) ERR_INSUFFICIENT_FUNDS)
    
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    (map-set pool-members
      { pool-id: pool-id, member: tx-sender }
      (merge member-data {
        premium-paid: (+ (get premium-paid member-data) premium),
        last-payment: stacks-block-height
      })
    )
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        total-funds: (+ (get total-funds pool) premium)
      })
    )
    
    (ok true)
  )
)

(define-public (submit-claim (pool-id uint) (amount uint) (description (string-ascii 200)))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
      (new-claim-id (+ (var-get claim-counter) u1))
    )
    (asserts! (get active pool) ERR_POOL_INACTIVE)
    (asserts! (get active member-data) ERR_NOT_MEMBER)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (get total-funds pool)) ERR_INSUFFICIENT_FUNDS)
    
    (map-set claims
      { claim-id: new-claim-id }
      {
        pool-id: pool-id,
        claimant: tx-sender,
        amount: amount,
        description: description,
        status: "pending",
        votes-for: u0,
        votes-against: u0,
        created-at: stacks-block-height,
        processed-at: none
      }
    )
    
    (var-set claim-counter new-claim-id)
    (ok new-claim-id)
  )
)

(define-public (vote-on-claim (claim-id uint) (vote bool))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_CLAIM_NOT_FOUND))
      (pool-id (get pool-id claim))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
    )
    (asserts! (get active member-data) ERR_NOT_MEMBER)
    (asserts! (is-eq (get status claim) "pending") ERR_CLAIM_ALREADY_PROCESSED)
    (asserts! (is-none (map-get? claim-votes { claim-id: claim-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    
    (map-set claim-votes
      { claim-id: claim-id, voter: tx-sender }
      { vote: vote, voted-at: stacks-block-height }
    )
    
    (if vote
      (map-set claims
        { claim-id: claim-id }
        (merge claim { votes-for: (+ (get votes-for claim) u1) })
      )
      (map-set claims
        { claim-id: claim-id }
        (merge claim { votes-against: (+ (get votes-against claim) u1) })
      )
    )
    
    (ok true)
  )
)

(define-public (process-claim (claim-id uint))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_CLAIM_NOT_FOUND))
      (pool-id (get pool-id claim))
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (total-votes (+ (get votes-for claim) (get votes-against claim)))
      (required-votes (/ (get member-count pool) u2))
    )
    (asserts! (is-eq (get status claim) "pending") ERR_CLAIM_ALREADY_PROCESSED)
    (asserts! (>= total-votes required-votes) ERR_INSUFFICIENT_VOTES)
    
    (if (> (get votes-for claim) (get votes-against claim))
      (begin
        (try! (as-contract (stx-transfer? (get amount claim) tx-sender (get claimant claim))))
        (map-set pools
          { pool-id: pool-id }
          (merge pool { total-funds: (- (get total-funds pool) (get amount claim)) })
        )
        (map-set claims
          { claim-id: claim-id }
          (merge claim {
            status: "approved",
            processed-at: (some stacks-block-height)
          })
        )
      )
      (map-set claims
        { claim-id: claim-id }
        (merge claim {
          status: "rejected",
          processed-at: (some stacks-block-height)
        })
      )
    )
    
    (ok true)
  )
)

(define-read-only (get-pool (pool-id uint))
  (map-get? pools { pool-id: pool-id })
)

(define-read-only (get-member-info (pool-id uint) (member principal))
  (map-get? pool-members { pool-id: pool-id, member: member })
)

(define-read-only (get-claim (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

(define-read-only (get-claim-vote (claim-id uint) (voter principal))
  (map-get? claim-votes { claim-id: claim-id, voter: voter })
)

(define-read-only (get-pool-count)
  (var-get pool-counter)
)

(define-read-only (get-claim-count)
  (var-get claim-counter)
)
