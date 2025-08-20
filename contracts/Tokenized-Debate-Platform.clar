(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-state (err u103))
(define-constant err-insufficient-balance (err u104))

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
