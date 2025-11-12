(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-state (err u103))
(define-constant err-insufficient-balance (err u104))

(define-constant err-stake-too-low (err u105))
(define-constant err-already-staked (err u106))
(define-constant err-no-stake (err u107))
(define-constant min-stake-amount u10)

(define-data-var debate-counter uint u0)
(define-data-var argument-counter uint u0)
(define-data-var base-reward uint u100)

(define-map debates
  uint
  {
    title: (string-ascii 256),
    description: (string-ascii 512),
    creator: principal,
    created-at: uint,
    ends-at: uint,
    status: (string-ascii 10),
    total-arguments: uint
  })

(define-map arguments
  uint
  {
    debate-id: uint,
    author: principal,
    content: (string-ascii 1024),
    position: (string-ascii 10),
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    reward-claimed: bool
  })

(define-map user-votes
  {voter: principal, argument-id: uint}
  {support: bool, voted-at: uint})

(define-map user-balances
  principal
  uint)

(define-map debate-participants
  {debate-id: uint, participant: principal}
  bool)

(define-private (get-balance (user principal))
  (default-to u0 (map-get? user-balances user)))

(define-private (add-balance (user principal) (amount uint))
  (map-set user-balances user (+ (get-balance user) amount)))

(define-private (subtract-balance (user principal) (amount uint))
  (let ((current-balance (get-balance user)))
    (if (>= current-balance amount)
      (begin
        (map-set user-balances user (- current-balance amount))
        (ok true))
      err-insufficient-balance)))

(define-public (create-debate (title (string-ascii 256)) (description (string-ascii 512)) (duration uint))
  (let ((debate-id (+ (var-get debate-counter) u1))
        (current-block stacks-block-height)
        (end-block (+ current-block duration)))
    (map-set debates debate-id
      {
        title: title,
        description: description,
        creator: tx-sender,
        created-at: current-block,
        ends-at: end-block,
        status: "active",
        total-arguments: u0
      })
    (map-set debate-participants {debate-id: debate-id, participant: tx-sender} true)
    (var-set debate-counter debate-id)
    (ok debate-id)))

(define-public (submit-argument (debate-id uint) (content (string-ascii 1024)) (position (string-ascii 10)))
  (let ((debate (unwrap! (map-get? debates debate-id) err-not-found))
        (argument-id (+ (var-get argument-counter) u1))
        (current-block stacks-block-height))
    (asserts! (< current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (map-set arguments argument-id
      {
        debate-id: debate-id,
        author: tx-sender,
        content: content,
        position: position,
        votes-for: u0,
        votes-against: u0,
        created-at: current-block,
        reward-claimed: false
      })
    (map-set debate-participants {debate-id: debate-id, participant: tx-sender} true)
    (map-set debates debate-id (merge debate {total-arguments: (+ (get total-arguments debate) u1)}))
    (var-set argument-counter argument-id)
    (ok argument-id)))

(define-public (vote-on-argument (argument-id uint) (support bool))
  (let ((argument (unwrap! (map-get? arguments argument-id) err-not-found))
        (debate (unwrap! (map-get? debates (get debate-id argument)) err-not-found))
        (current-block stacks-block-height))
    (asserts! (< current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (asserts! (not (is-eq tx-sender (get author argument))) err-unauthorized)
    (map-set user-votes {voter: tx-sender, argument-id: argument-id}
      {support: support, voted-at: current-block})
    (if support
      (map-set arguments argument-id (merge argument {votes-for: (+ (get votes-for argument) u1)}))
      (map-set arguments argument-id (merge argument {votes-against: (+ (get votes-against argument) u1)})))
    (ok true)))

(define-public (finalize-debate (debate-id uint))
  (let ((debate (unwrap! (map-get? debates debate-id) err-not-found))
        (current-block stacks-block-height))
    (asserts! (>= current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (map-set debates debate-id (merge debate {status: "finalized"}))
    (ok true)))

(define-public (claim-reward (argument-id uint))
  (let ((argument (unwrap! (map-get? arguments argument-id) err-not-found))
        (debate (unwrap! (map-get? debates (get debate-id argument)) err-not-found)))
    (asserts! (is-eq tx-sender (get author argument)) err-unauthorized)
    (asserts! (is-eq (get status debate) "finalized") err-invalid-state)
    (asserts! (not (get reward-claimed argument)) err-invalid-state)
    (let ((net-votes (- (get votes-for argument) (get votes-against argument)))
          (reward-amount (* (var-get base-reward) (if (> net-votes u0) net-votes u0))))
      (map-set arguments argument-id (merge argument {reward-claimed: true}))
      (add-balance tx-sender reward-amount)
      (ok reward-amount))))

(define-read-only (get-debate (debate-id uint))
  (map-get? debates debate-id))

(define-read-only (get-argument (argument-id uint))
  (map-get? arguments argument-id))

(define-read-only (get-user-balance (user principal))
  (get-balance user))

(define-read-only (get-vote (voter principal) (argument-id uint))
  (map-get? user-votes {voter: voter, argument-id: argument-id}))

(define-read-only (is-participant (debate-id uint) (user principal))
  (default-to false (map-get? debate-participants {debate-id: debate-id, participant: user})))

(define-public (set-base-reward (new-reward uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set base-reward new-reward)
    (ok true)))

(define-read-only (get-base-reward)
  (var-get base-reward))

(define-read-only (get-debate-count)
  (var-get debate-counter))

(define-read-only (get-argument-count)
  (var-get argument-counter))


(define-map user-stats
  principal
  {
    debates-created: uint,
    arguments-submitted: uint,
    votes-cast: uint,
    total-votes-received: uint,
    achievements-unlocked: (list 10 (string-ascii 20)),
    highest-single-argument-score: uint,
    participation-streak: uint,
    last-activity-block: uint
  })

(define-private (get-user-stats (user principal))
  (default-to {
    debates-created: u0,
    arguments-submitted: u0,
    votes-cast: u0,
    total-votes-received: u0,
    achievements-unlocked: (list),
    highest-single-argument-score: u0,
    participation-streak: u0,
    last-activity-block: u0
  } (map-get? user-stats user)))

(define-private (update-user-stats (user principal) (new-stats {debates-created: uint, arguments-submitted: uint, votes-cast: uint, total-votes-received: uint, achievements-unlocked: (list 10 (string-ascii 20)), highest-single-argument-score: uint, participation-streak: uint, last-activity-block: uint}))
  (map-set user-stats user new-stats))

(define-private (check-and-unlock-achievements (user principal) (stats {debates-created: uint, arguments-submitted: uint, votes-cast: uint, total-votes-received: uint, achievements-unlocked: (list 10 (string-ascii 20)), highest-single-argument-score: uint, participation-streak: uint, last-activity-block: uint}))
  (let ((current-achievements (get achievements-unlocked stats))
        (new-achievements (list)))
    (let ((final-achievements
      (if (and (>= (get debates-created stats) u1) (is-none (index-of current-achievements "debate-starter")))
        (unwrap-panic (as-max-len? (append current-achievements "debate-starter") u10))
        current-achievements)))
      (let ((final-achievements-2 
        (if (and (>= (get arguments-submitted stats) u10) (is-none (index-of final-achievements "prolific-arguer")))
          (unwrap-panic (as-max-len? (append final-achievements "prolific-arguer") u10))
          final-achievements)))
        (let ((final-achievements-3
          (if (and (>= (get votes-cast stats) u50) (is-none (index-of final-achievements-2 "active-voter")))
            (unwrap-panic (as-max-len? (append final-achievements-2 "active-voter") u10))
            final-achievements-2)))
          final-achievements-3)))))

(define-public (update-debate-creator-stats (user principal))
  (let ((current-stats (get-user-stats user))
        (updated-stats (merge current-stats {
          debates-created: (+ (get debates-created current-stats) u1),
          last-activity-block: stacks-block-height
        })))
    (let ((final-stats (merge updated-stats {achievements-unlocked: (check-and-unlock-achievements user updated-stats)})))
      (update-user-stats user final-stats)
      (ok true))))

(define-public (update-argument-stats (author principal) (votes-received uint))
  (let ((current-stats (get-user-stats author))
        (new-score (if (> votes-received (get highest-single-argument-score current-stats)) votes-received (get highest-single-argument-score current-stats)))
        (updated-stats (merge current-stats {
          arguments-submitted: (+ (get arguments-submitted current-stats) u1),
          total-votes-received: (+ (get total-votes-received current-stats) votes-received),
          highest-single-argument-score: new-score,
          last-activity-block: stacks-block-height
        })))
    (let ((final-stats (merge updated-stats {achievements-unlocked: (check-and-unlock-achievements author updated-stats)})))
      (update-user-stats author final-stats)
      (ok true))))

(define-public (update-voter-stats (voter principal))
  (let ((current-stats (get-user-stats voter))
        (updated-stats (merge current-stats {
          votes-cast: (+ (get votes-cast current-stats) u1),
          last-activity-block: stacks-block-height
        })))
    (let ((final-stats (merge updated-stats {achievements-unlocked: (check-and-unlock-achievements voter updated-stats)})))
      (update-user-stats voter final-stats)
      (ok true))))

(define-read-only (get-leaderboard-by-debates)
  (ok "Leaderboard functionality - would require off-chain indexing for full implementation"))

(define-read-only (get-user-achievements (user principal))
  (get achievements-unlocked (get-user-stats user)))

(define-read-only (get-user-ranking-score (user principal))
  (let ((stats (get-user-stats user)))
    (+ (* (get debates-created stats) u100)
       (* (get arguments-submitted stats) u50) 
       (* (get votes-cast stats) u10)
       (get total-votes-received stats))))

(define-map delegations
  {delegator: principal, debate-id: uint}
  {delegate: principal, delegated-at: uint})

(define-map delegation-power
  {user: principal, debate-id: uint}
  uint)

(define-private (get-delegation-power (user principal) (debate-id uint))
  (default-to u1 (map-get? delegation-power {user: user, debate-id: debate-id})))

(define-private (increment-delegation-power (user principal) (debate-id uint))
  (let ((current-power (get-delegation-power user debate-id)))
    (map-set delegation-power {user: user, debate-id: debate-id} (+ current-power u1))))

(define-private (decrement-delegation-power (user principal) (debate-id uint))
  (let ((current-power (get-delegation-power user debate-id)))
    (if (> current-power u1)
      (map-set delegation-power {user: user, debate-id: debate-id} (- current-power u1))
      (map-delete delegation-power {user: user, debate-id: debate-id}))))

(define-public (delegate-voting-power (debate-id uint) (delegate principal))
  (let ((debate (unwrap! (map-get? debates debate-id) err-not-found))
        (current-block stacks-block-height))
    (asserts! (< current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (asserts! (not (is-eq tx-sender delegate)) err-unauthorized)
    (match (map-get? delegations {delegator: tx-sender, debate-id: debate-id})
      existing-delegation
        (begin
          (decrement-delegation-power (get delegate existing-delegation) debate-id)
          (increment-delegation-power delegate debate-id)
          (map-set delegations {delegator: tx-sender, debate-id: debate-id}
            {delegate: delegate, delegated-at: current-block})
          (ok true))
      (begin
        (increment-delegation-power delegate debate-id)
        (map-set delegations {delegator: tx-sender, debate-id: debate-id}
          {delegate: delegate, delegated-at: current-block})
        (ok true)))))

(define-public (revoke-delegation (debate-id uint))
  (let ((delegation (unwrap! (map-get? delegations {delegator: tx-sender, debate-id: debate-id}) err-not-found)))
    (decrement-delegation-power (get delegate delegation) debate-id)
    (map-delete delegations {delegator: tx-sender, debate-id: debate-id})
    (ok true)))

(define-public (vote-with-delegation (argument-id uint) (support bool))
  (let ((argument (unwrap! (map-get? arguments argument-id) err-not-found))
        (debate (unwrap! (map-get? debates (get debate-id argument)) err-not-found))
        (current-block stacks-block-height)
        (voting-power (get-delegation-power tx-sender (get debate-id argument))))
    (asserts! (< current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (asserts! (not (is-eq tx-sender (get author argument))) err-unauthorized)
    (map-set user-votes {voter: tx-sender, argument-id: argument-id}
      {support: support, voted-at: current-block})
    (if support
      (map-set arguments argument-id (merge argument {votes-for: (+ (get votes-for argument) voting-power)}))
      (map-set arguments argument-id (merge argument {votes-against: (+ (get votes-against argument) voting-power)})))
    (ok voting-power)))

(define-read-only (get-delegation (delegator principal) (debate-id uint))
  (map-get? delegations {delegator: delegator, debate-id: debate-id}))

(define-read-only (get-voting-power (user principal) (debate-id uint))
  (get-delegation-power user debate-id))

(define-map argument-stakes
  {staker: principal, argument-id: uint}
  {amount: uint, position: bool, staked-at: uint})

(define-map argument-stake-pools
  uint
  {total-for: uint, total-against: uint})

(define-private (get-stake-pool (argument-id uint))
  (default-to {total-for: u0, total-against: u0} 
    (map-get? argument-stake-pools argument-id)))

(define-public (stake-on-argument (argument-id uint) (amount uint) (position bool))
  (let ((argument (unwrap! (map-get? arguments argument-id) err-not-found))
        (debate (unwrap! (map-get? debates (get debate-id argument)) err-not-found))
        (current-block stacks-block-height)
        (pool (get-stake-pool argument-id)))
    (asserts! (< current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (asserts! (>= amount min-stake-amount) err-stake-too-low)
    (asserts! (is-none (map-get? argument-stakes {staker: tx-sender, argument-id: argument-id})) 
      err-already-staked)
    (try! (subtract-balance tx-sender amount))
    (map-set argument-stakes {staker: tx-sender, argument-id: argument-id}
      {amount: amount, position: position, staked-at: current-block})
    (if position
      (map-set argument-stake-pools argument-id 
        (merge pool {total-for: (+ (get total-for pool) amount)}))
      (map-set argument-stake-pools argument-id 
        (merge pool {total-against: (+ (get total-against pool) amount)})))
    (ok true)))

(define-public (withdraw-stake (argument-id uint))
  (let ((stake (unwrap! (map-get? argument-stakes {staker: tx-sender, argument-id: argument-id}) 
          err-no-stake))
        (argument (unwrap! (map-get? arguments argument-id) err-not-found))
        (debate (unwrap! (map-get? debates (get debate-id argument)) err-not-found))
        (current-block stacks-block-height)
        (pool (get-stake-pool argument-id)))
    (asserts! (< current-block (get ends-at debate)) err-invalid-state)
    (asserts! (is-eq (get status debate) "active") err-invalid-state)
    (if (get position stake)
      (map-set argument-stake-pools argument-id 
        (merge pool {total-for: (- (get total-for pool) (get amount stake))}))
      (map-set argument-stake-pools argument-id 
        (merge pool {total-against: (- (get total-against pool) (get amount stake))})))
    (add-balance tx-sender (get amount stake))
    (map-delete argument-stakes {staker: tx-sender, argument-id: argument-id})
    (ok (get amount stake))))

(define-public (claim-stake-reward (argument-id uint))
  (let ((stake (unwrap! (map-get? argument-stakes {staker: tx-sender, argument-id: argument-id}) 
          err-no-stake))
        (argument (unwrap! (map-get? arguments argument-id) err-not-found))
        (debate (unwrap! (map-get? debates (get debate-id argument)) err-not-found))
        (pool (get-stake-pool argument-id)))
    (asserts! (is-eq (get status debate) "finalized") err-invalid-state)
    (let ((net-votes (- (get votes-for argument) (get votes-against argument)))
          (argument-won (> net-votes u0))
          (staker-won (is-eq argument-won (get position stake))))
      (map-delete argument-stakes {staker: tx-sender, argument-id: argument-id})
      (if staker-won
        (let ((winning-pool (if argument-won (get total-for pool) (get total-against pool)))
              (losing-pool (if argument-won (get total-against pool) (get total-for pool)))
              (total-pool (+ winning-pool losing-pool))
              (reward (if (> winning-pool u0)
                        (/ (* (get amount stake) total-pool) winning-pool)
                        (get amount stake))))
          (add-balance tx-sender reward)
          (ok reward))
        (ok u0)))))

(define-read-only (get-stake-info (staker principal) (argument-id uint))
  (map-get? argument-stakes {staker: staker, argument-id: argument-id}))

(define-read-only (get-argument-pool (argument-id uint))
  (get-stake-pool argument-id))