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
(define-constant REPUTATION_PREMIUM_BONUS u10)
(define-constant REPUTATION_VOTE_BONUS u5)
(define-constant REPUTATION_INACTIVITY_PENALTY u3)
(define-constant REPUTATION_REWARD_THRESHOLD u100)
(define-constant ERR_REPUTATION_INSUFFICIENT (err u111))

(define-constant INACTIVITY_THRESHOLD u100)
(define-constant REACTIVATION_FEE_MULTIPLIER u2)
(define-constant ERR_MEMBER_SUSPENDED (err u114))
(define-constant ERR_REACTIVATION_FEE_REQUIRED (err u115))

(define-constant EMERGENCY_FUND_THRESHOLD u5000000)
(define-constant MIN_EMERGENCY_CONTRIBUTION u100000)
(define-constant ERR_EMERGENCY_THRESHOLD_NOT_MET (err u112))
(define-constant ERR_INSUFFICIENT_EMERGENCY_FUNDS (err u113))

(define-data-var emergency-fund-total uint u0)
(define-data-var emergency-claim-counter uint u0)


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


(define-map member-reputation
  { pool-id: uint, member: principal }
  {
    score: uint,
    premium-streak: uint,
    votes-cast: uint,
    last-activity: uint,
    total-rewards: uint
  }
)

(define-private (update-reputation (pool-id uint) (member principal) (action (string-ascii 20)))
  (let
    (
      (current-rep (default-to 
        { score: u0, premium-streak: u0, votes-cast: u0, last-activity: u0, total-rewards: u0 }
        (map-get? member-reputation { pool-id: pool-id, member: member })
      ))
      (new-score (if (is-eq action "premium")
        (+ (get score current-rep) REPUTATION_PREMIUM_BONUS)
        (if (is-eq action "vote")
          (+ (get score current-rep) REPUTATION_VOTE_BONUS)
          (get score current-rep)
        )
      ))
      (new-streak (if (is-eq action "premium")
        (+ (get premium-streak current-rep) u1)
        (get premium-streak current-rep)
      ))
      (new-votes (if (is-eq action "vote")
        (+ (get votes-cast current-rep) u1)
        (get votes-cast current-rep)
      ))
    )
    (map-set member-reputation
      { pool-id: pool-id, member: member }
      {
        score: new-score,
        premium-streak: new-streak,
        votes-cast: new-votes,
        last-activity: stacks-block-height,
        total-rewards: (get total-rewards current-rep)
      }
    )
    (ok new-score)
  )
)

(define-public (claim-reputation-reward (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
      (reputation (unwrap! (map-get? member-reputation { pool-id: pool-id, member: tx-sender }) ERR_REPUTATION_INSUFFICIENT))
      (reward-amount (/ (get premium-amount pool) u10))
    )
    (asserts! (get active member-data) ERR_NOT_MEMBER)
    (asserts! (>= (get score reputation) REPUTATION_REWARD_THRESHOLD) ERR_REPUTATION_INSUFFICIENT)
    (asserts! (>= (get total-funds pool) reward-amount) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool { total-funds: (- (get total-funds pool) reward-amount) })
    )
    
    (map-set member-reputation
      { pool-id: pool-id, member: tx-sender }
      (merge reputation {
        score: (- (get score reputation) REPUTATION_REWARD_THRESHOLD),
        total-rewards: (+ (get total-rewards reputation) reward-amount)
      })
    )
    
    (ok reward-amount)
  )
)

(define-read-only (get-member-reputation (pool-id uint) (member principal))
  (map-get? member-reputation { pool-id: pool-id, member: member })
)

(define-read-only (get-reputation-leaderboard (pool-id uint))
  (ok "Use off-chain indexing for leaderboard functionality")
)


(define-map emergency-fund-contributions
  { pool-id: uint }
  { amount: uint, contributed-at: uint }
)

(define-map emergency-claims
  { emergency-claim-id: uint }
  {
    pool-id: uint,
    claimant: principal,
    amount: uint,
    description: (string-ascii 200),
    approved: bool,
    processed: bool,
    created-at: uint
  }
)

(define-public (contribute-to-emergency-fund (pool-id uint) (amount uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
    )
    (asserts! (is-eq (get admin pool) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (>= amount MIN_EMERGENCY_CONTRIBUTION) ERR_INVALID_AMOUNT)
    (asserts! (>= (get total-funds pool) amount) ERR_INSUFFICIENT_FUNDS)
    
    (map-set emergency-fund-contributions
      { pool-id: pool-id }
      { amount: amount, contributed-at: stacks-block-height }
    )
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool { total-funds: (- (get total-funds pool) amount) })
    )
    
    (var-set emergency-fund-total (+ (var-get emergency-fund-total) amount))
    (ok amount)
  )
)

(define-public (submit-emergency-claim (pool-id uint) (amount uint) (description (string-ascii 200)))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
      (new-emergency-claim-id (+ (var-get emergency-claim-counter) u1))
    )
    (asserts! (get active member-data) ERR_NOT_MEMBER)
    (asserts! (>= amount EMERGENCY_FUND_THRESHOLD) ERR_EMERGENCY_THRESHOLD_NOT_MET)
    (asserts! (>= (var-get emergency-fund-total) amount) ERR_INSUFFICIENT_EMERGENCY_FUNDS)
    
    (map-set emergency-claims
      { emergency-claim-id: new-emergency-claim-id }
      {
        pool-id: pool-id,
        claimant: tx-sender,
        amount: amount,
        description: description,
        approved: false,
        processed: false,
        created-at: stacks-block-height
      }
    )
    
    (var-set emergency-claim-counter new-emergency-claim-id)
    (ok new-emergency-claim-id)
  )
)

(define-public (approve-emergency-claim (emergency-claim-id uint))
  (let
    (
      (emergency-claim (unwrap! (map-get? emergency-claims { emergency-claim-id: emergency-claim-id }) ERR_CLAIM_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (get processed emergency-claim)) ERR_CLAIM_ALREADY_PROCESSED)
    
    (try! (as-contract (stx-transfer? (get amount emergency-claim) tx-sender (get claimant emergency-claim))))
    
    (var-set emergency-fund-total (- (var-get emergency-fund-total) (get amount emergency-claim)))
    
    (map-set emergency-claims
      { emergency-claim-id: emergency-claim-id }
      (merge emergency-claim { approved: true, processed: true })
    )
    
    (ok true)
  )
)

(define-read-only (get-emergency-fund-total)
  (var-get emergency-fund-total)
)

(define-read-only (get-emergency-claim (emergency-claim-id uint))
  (map-get? emergency-claims { emergency-claim-id: emergency-claim-id })
)

(define-read-only (get-pool-emergency-contribution (pool-id uint))
  (map-get? emergency-fund-contributions { pool-id: pool-id })
)

(define-map member-activity
  { pool-id: uint, member: principal }
  { last-premium-block: uint, last-vote-block: uint, suspended: bool }
)

(define-private (check-member-activity (pool-id uint) (member principal))
  (let
    (
      (activity-data (default-to 
        { last-premium-block: u0, last-vote-block: u0, suspended: false }
        (map-get? member-activity { pool-id: pool-id, member: member })
      ))
      (current-block stacks-block-height)
      (is-inactive (and 
        (> (- current-block (get last-premium-block activity-data)) INACTIVITY_THRESHOLD)
        (> (- current-block (get last-vote-block activity-data)) INACTIVITY_THRESHOLD)
      ))
    )
    (if is-inactive
      (begin
        (map-set member-activity
          { pool-id: pool-id, member: member }
          (merge activity-data { suspended: true })
        )
        true
      )
      false
    )
    (get suspended (default-to activity-data 
      (map-get? member-activity { pool-id: pool-id, member: member })
    ))
  )
)

(define-private (update-member-activity (pool-id uint) (member principal) (activity-type (string-ascii 20)))
  (let
    (
      (current-activity (default-to 
        { last-premium-block: u0, last-vote-block: u0, suspended: false }
        (map-get? member-activity { pool-id: pool-id, member: member })
      ))
      (new-premium-block (if (is-eq activity-type "premium") 
        stacks-block-height 
        (get last-premium-block current-activity)
      ))
      (new-vote-block (if (is-eq activity-type "vote") 
        stacks-block-height 
        (get last-vote-block current-activity)
      ))
    )
    (map-set member-activity
      { pool-id: pool-id, member: member }
      {
        last-premium-block: new-premium-block,
        last-vote-block: new-vote-block,
        suspended: false
      }
    )
    (ok true)
  )
)

(define-public (reactivate-membership (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (member-data (unwrap! (map-get? pool-members { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
      (activity-data (unwrap! (map-get? member-activity { pool-id: pool-id, member: tx-sender }) ERR_NOT_MEMBER))
      (reactivation-fee (* (get premium-amount pool) REACTIVATION_FEE_MULTIPLIER))
    )
    (asserts! (get suspended activity-data) (ok true))
    (asserts! (>= (stx-get-balance tx-sender) reactivation-fee) ERR_REACTIVATION_FEE_REQUIRED)
    
    (try! (stx-transfer? reactivation-fee tx-sender (as-contract tx-sender)))
    (unwrap! (update-member-activity pool-id tx-sender "premium") ERR_UNAUTHORIZED)
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool { total-funds: (+ (get total-funds pool) reactivation-fee) })
    )
    
    (ok true)
  )
)

(define-read-only (get-member-activity (pool-id uint) (member principal))
  (map-get? member-activity { pool-id: pool-id, member: member })
)

(define-read-only (is-member-active (pool-id uint) (member principal))
  (let
    ((activity-data (default-to 
      { last-premium-block: u0, last-vote-block: u0, suspended: false }
      (map-get? member-activity { pool-id: pool-id, member: member })
    )))
    (not (get suspended activity-data))
  )
)

(define-map pool-health-metrics
  { pool-id: uint }
  {
    total-claims-submitted: uint,
    total-claims-approved: uint,
    total-claims-value: uint,
    claim-to-premium-ratio: uint,
    average-claim-size: uint,
    risk-score: uint,
    last-calculated: uint
  }
)


(define-private (calculate-pool-health (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (current-metrics (default-to
        { 
          total-claims-submitted: u0,
          total-claims-approved: u0,
          total-claims-value: u0,
          claim-to-premium-ratio: u0,
          average-claim-size: u0,
          risk-score: u0,
          last-calculated: u0
        }
        (map-get? pool-health-metrics { pool-id: pool-id })
      ))
      (total-premiums-collected (* (get member-count pool) (get premium-amount pool)))
      (total-claims (get total-claims-value current-metrics))
      (ratio (if (> total-premiums-collected u0)
        (/ (* total-claims u100) total-premiums-collected)
        u0
      ))
      (avg-claim (if (> (get total-claims-approved current-metrics) u0)
        (/ total-claims (get total-claims-approved current-metrics))
        u0
      ))
      (risk (if (> ratio u80) u3
        (if (> ratio u50) u2 u1)
      ))
    )
    (map-set pool-health-metrics
      { pool-id: pool-id }
      {
        total-claims-submitted: (get total-claims-submitted current-metrics),
        total-claims-approved: (get total-claims-approved current-metrics),
        total-claims-value: total-claims,
        claim-to-premium-ratio: ratio,
        average-claim-size: avg-claim,
        risk-score: risk,
        last-calculated: stacks-block-height
      }
    )
    (ok ratio)
  )
)

(define-public (update-pool-metrics (pool-id uint) (claim-id uint) (approved bool))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_CLAIM_NOT_FOUND))
      (current-metrics (default-to
        { total-claims-submitted: u0, total-claims-approved: u0, total-claims-value: u0, claim-to-premium-ratio: u0, average-claim-size: u0, risk-score: u0, last-calculated: u0 }
        (map-get? pool-health-metrics { pool-id: pool-id })
      ))
    )
    (asserts! (is-eq pool-id (get pool-id claim)) ERR_POOL_NOT_FOUND)
    
    (map-set pool-health-metrics
      { pool-id: pool-id }
      (merge current-metrics {
        total-claims-submitted: (+ (get total-claims-submitted current-metrics) u1),
        total-claims-approved: (if approved (+ (get total-claims-approved current-metrics) u1) (get total-claims-approved current-metrics)),
        total-claims-value: (if approved (+ (get total-claims-value current-metrics) (get amount claim)) (get total-claims-value current-metrics))
      })
    )
    (calculate-pool-health pool-id)
  )
)

(define-read-only (get-pool-health-metrics (pool-id uint))
  (map-get? pool-health-metrics { pool-id: pool-id })
)

(define-read-only (get-pool-risk-level (pool-id uint))
  (let
    ((metrics (unwrap! (map-get? pool-health-metrics { pool-id: pool-id }) ERR_POOL_NOT_FOUND)))
    (ok (get risk-score metrics))
  )
)

(define-constant ERR_PREMIUM_CALCULATION_FAILED (err u116))

(define-map member-pricing-data
  { pool-id: uint, member: principal }
  {
    claims-filed: uint,
    claims-approved: uint,
    total-claimed-value: uint,
    pricing-multiplier: uint,
    last-recalculated: uint
  }
)

(define-private (calculate-member-multiplier (pool-id uint) (member principal))
  (let
    (
      (pricing-data (default-to 
        { claims-filed: u0, claims-approved: u0, total-claimed-value: u0, pricing-multiplier: u100, last-recalculated: u0 }
        (map-get? member-pricing-data { pool-id: pool-id, member: member })
      ))
      (pool-metrics (default-to
        { total-claims-submitted: u0, total-claims-approved: u0, total-claims-value: u0, claim-to-premium-ratio: u0, average-claim-size: u0, risk-score: u0, last-calculated: u0 }
        (map-get? pool-health-metrics { pool-id: pool-id })
      ))
      (member-rep (default-to 
        { score: u0, premium-streak: u0, votes-cast: u0, last-activity: u0, total-rewards: u0 }
        (map-get? member-reputation { pool-id: pool-id, member: member })
      ))
      (claim-penalty (if (> (get claims-approved pricing-data) u0)
        (* (get claims-approved pricing-data) u15)
        u0
      ))
      (pool-risk-adjustment (* (get risk-score pool-metrics) u10))
      (reputation-discount (if (> (get score member-rep) u50)
        (/ (get score member-rep) u10)
        u0
      ))
      (streak-discount (if (> (get premium-streak member-rep) u5)
        u10
        u0
      ))
      (base-multiplier u100)
      (adjusted-multiplier (+ (+ (- base-multiplier reputation-discount) claim-penalty) pool-risk-adjustment))
      (final-multiplier (- adjusted-multiplier streak-discount))
    )
    (if (< final-multiplier u50) u50 final-multiplier)
  )
)

(define-public (get-member-premium (pool-id uint) (member principal))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (base-premium (get premium-amount pool))
      (multiplier (calculate-member-multiplier pool-id member))
      (adjusted-premium (/ (* base-premium multiplier) u100))
    )
    (ok adjusted-premium)
  )
)

(define-public (update-member-pricing (pool-id uint) (member principal) (claim-approved bool) (claim-value uint))
  (let
    (
      (current-pricing (default-to 
        { claims-filed: u0, claims-approved: u0, total-claimed-value: u0, pricing-multiplier: u100, last-recalculated: u0 }
        (map-get? member-pricing-data { pool-id: pool-id, member: member })
      ))
      (new-multiplier (calculate-member-multiplier pool-id member))
    )
    (map-set member-pricing-data
      { pool-id: pool-id, member: member }
      {
        claims-filed: (+ (get claims-filed current-pricing) u1),
        claims-approved: (if claim-approved (+ (get claims-approved current-pricing) u1) (get claims-approved current-pricing)),
        total-claimed-value: (if claim-approved (+ (get total-claimed-value current-pricing) claim-value) (get total-claimed-value current-pricing)),
        pricing-multiplier: new-multiplier,
        last-recalculated: stacks-block-height
      }
    )
    (ok new-multiplier)
  )
)

(define-read-only (get-member-pricing-data (pool-id uint) (member principal))
  (map-get? member-pricing-data { pool-id: pool-id, member: member })
)