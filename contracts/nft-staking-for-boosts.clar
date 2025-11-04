(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_STAKED (err u102))
(define-constant ERR_NOT_STAKED (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))
(define-constant ERR_TRANSFER_FAILED (err u106))
(define-constant ERR_CONTRACT_PAUSED (err u107))
(define-constant ERR_INVALID_TOKEN_ID (err u108))
(define-constant ERR_NOT_OWNER (err u109))
(define-constant ERR_INVALID_COLLECTION (err u110))
(define-constant ERR_STILL_LOCKED (err u111))
(define-constant ERR_INVALID_LOCK_PERIOD (err u112))
(define-constant ERR_REFERRER_ALREADY_SET (err u113))
(define-constant ERR_CANNOT_REFER_SELF (err u114))

(define-fungible-token boost-token)

(define-map staked-nfts 
  { token-id: uint, owner: principal }
  { 
    staked-at: uint,
    boost-multiplier: uint,
    rewards-earned: uint,
    last-claim: uint
  }
)

(define-map user-stakes
  principal
  {
    total-staked: uint,
    last-claim: uint,
    total-rewards: uint
  }
)

(define-map nft-boost-rates
  uint
  uint
)

(define-map nft-owners
  uint
  principal
)

(define-map nft-collections
  uint
  (string-ascii 50)
)

(define-map collection-bonus-rates
  (string-ascii 50)
  uint
)

(define-map user-collection-stakes
  { user: principal, collection: (string-ascii 50) }
  uint
)

(define-map lock-period-multipliers
  uint
  uint
)

(define-map nft-lock-info
  { token-id: uint, owner: principal }
  {
    lock-period: uint,
    lock-end-block: uint
  }
)

(define-map user-referrers
  principal
  principal
)

(define-map referral-stats
  principal
  {
    total-referrals: uint,
    total-referral-rewards: uint
  }
)

(define-map reward-destinations
  principal
  principal
)

(define-data-var base-reward-rate uint u10)
(define-data-var total-staked-count uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-rewards-distributed uint u0)
(define-data-var referral-bonus-rate uint u10)

(define-private (get-boost-multiplier (token-id uint))
  (default-to u100 (map-get? nft-boost-rates token-id))
)

(define-private (get-collection-bonus (user principal) (collection (string-ascii 50)))
  (let (
    (user-collection-count (default-to u0 (map-get? user-collection-stakes { user: user, collection: collection })))
    (collection-bonus-rate (default-to u0 (map-get? collection-bonus-rates collection)))
  )
    (if (>= user-collection-count u3)
      collection-bonus-rate
      u0
    )
  )
)

(define-private (get-lock-multiplier (token-id uint) (owner principal))
  (let (
    (lock-info (map-get? nft-lock-info { token-id: token-id, owner: owner }))
  )
    (match lock-info
      some-lock (default-to u100 (map-get? lock-period-multipliers (get lock-period some-lock)))
      u100
    )
  )
)

(define-private (resolve-reward-recipient (user principal))
  (let (
    (dest (map-get? reward-destinations user))
  )
    (match dest
      some-dest some-dest
      user
    )
  )
)

(define-private (is-lock-expired (token-id uint) (owner principal))
  (let (
    (lock-info (map-get? nft-lock-info { token-id: token-id, owner: owner }))
  )
    (match lock-info
      some-lock (>= stacks-block-height (get lock-end-block some-lock))
      true
    )
  )
)

(define-private (calculate-rewards (staked-at uint) (boost-multiplier uint) (last-claim uint))
  (let (
    (blocks-since-claim (- stacks-block-height last-claim))
    (base-rewards (* blocks-since-claim (var-get base-reward-rate)))
  )
    (/ (* base-rewards boost-multiplier) u100)
  )
)

(define-private (calculate-rewards-with-collection (token-id uint) (owner principal) (staked-at uint) (boost-multiplier uint) (last-claim uint))
  (let (
    (base-rewards (calculate-rewards staked-at boost-multiplier last-claim))
    (collection (map-get? nft-collections token-id))
    (lock-multiplier (get-lock-multiplier token-id owner))
  )
    (let (
      (rewards-with-lock (/ (* base-rewards lock-multiplier) u100))
    )
      (match collection
        some-collection (let (
          (collection-bonus (get-collection-bonus owner some-collection))
        )
          (+ rewards-with-lock (/ (* rewards-with-lock collection-bonus) u100))
        )
        rewards-with-lock
      )
    )
  )
)

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-nft-owner (token-id uint) (owner principal))
  (is-eq owner (default-to tx-sender (map-get? nft-owners token-id)))
)

(define-private (update-user-stake (user principal) (token-count-change int))
  (let (
    (current-stake (default-to 
      { total-staked: u0, last-claim: stacks-block-height, total-rewards: u0 }
      (map-get? user-stakes user)
    ))
    (new-total (if (> token-count-change 0)
      (+ (get total-staked current-stake) (to-uint token-count-change))
      (- (get total-staked current-stake) (to-uint (* token-count-change -1)))
    ))
  )
    (map-set user-stakes user (merge current-stake { total-staked: new-total }))
  )
)

(define-private (update-collection-stake (user principal) (collection (string-ascii 50)) (count-change int))
  (let (
    (current-count (default-to u0 (map-get? user-collection-stakes { user: user, collection: collection })))
    (new-count (if (> count-change 0)
      (+ current-count (to-uint count-change))
      (- current-count (to-uint (* count-change -1)))
    ))
  )
    (if (> new-count u0)
      (map-set user-collection-stakes { user: user, collection: collection } new-count)
      (map-delete user-collection-stakes { user: user, collection: collection })
    )
  )
)

(define-private (stake-single-nft (token-id uint))
  (let (
    (owner tx-sender)
    (stake-key { token-id: token-id, owner: owner })
    (boost-multiplier (get-boost-multiplier token-id))
    (collection (map-get? nft-collections token-id))
  )
    (asserts! (is-nft-owner token-id owner) ERR_NOT_OWNER)
    (asserts! (is-none (map-get? staked-nfts stake-key)) ERR_ALREADY_STAKED)
    
    (map-set staked-nfts stake-key {
      staked-at: stacks-block-height,
      boost-multiplier: boost-multiplier,
      rewards-earned: u0,
      last-claim: stacks-block-height
    })
    
    (update-user-stake owner 1)
    (var-set total-staked-count (+ (var-get total-staked-count) u1))
    
    (match collection
      some-collection (update-collection-stake owner some-collection 1)
      true
    )
    
    (ok token-id)
  )
)

(define-private (unstake-single-nft (token-id uint))
  (let (
    (owner tx-sender)
    (recipient (resolve-reward-recipient tx-sender))
    (stake-key { token-id: token-id, owner: owner })
    (stake-info (unwrap! (map-get? staked-nfts stake-key) ERR_NOT_STAKED))
    (collection (map-get? nft-collections token-id))
    (pending-rewards (calculate-rewards-with-collection 
      token-id
      owner
      (get staked-at stake-info) 
      (get boost-multiplier stake-info)
      (get last-claim stake-info)
    ))
  )
    (asserts! (is-lock-expired token-id owner) ERR_STILL_LOCKED)
    
    (map-delete staked-nfts stake-key)
    (map-delete nft-lock-info stake-key)
    (update-user-stake owner -1)
    (var-set total-staked-count (- (var-get total-staked-count) u1))
    
    (match collection
      some-collection (update-collection-stake owner some-collection -1)
      true
    )
    
    (if (> pending-rewards u0)
      (begin
        (try! (ft-mint? boost-token pending-rewards recipient))
        (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending-rewards))
      )
      true
    )
    
    (ok pending-rewards)
  )
)

(define-private (distribute-referral-bonus (user principal) (reward-amount uint))
  (let (
    (referrer (map-get? user-referrers user))
  )
    (match referrer
      some-referrer (let (
        (bonus-amount (/ (* reward-amount (var-get referral-bonus-rate)) u100))
        (referrer-stats (default-to 
          { total-referrals: u0, total-referral-rewards: u0 }
          (map-get? referral-stats some-referrer)
        ))
      )
        (if (> bonus-amount u0)
          (begin
            (try! (ft-mint? boost-token bonus-amount some-referrer))
            (map-set referral-stats some-referrer {
              total-referrals: (get total-referrals referrer-stats),
              total-referral-rewards: (+ (get total-referral-rewards referrer-stats) bonus-amount)
            })
            (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) bonus-amount))
            (ok bonus-amount)
          )
          (ok u0)
        )
      )
      (ok u0)
    )
  )
)

(define-private (claim-single-nft-rewards (token-id uint))
  (let (
    (owner tx-sender)
    (recipient (resolve-reward-recipient tx-sender))
    (stake-key { token-id: token-id, owner: owner })
    (stake-info (unwrap! (map-get? staked-nfts stake-key) ERR_NOT_STAKED))
    (pending-rewards (calculate-rewards-with-collection 
      token-id
      owner
      (get staked-at stake-info) 
      (get boost-multiplier stake-info)
      (get last-claim stake-info)
    ))
  )
    (asserts! (> pending-rewards u0) ERR_INVALID_AMOUNT)
    
    (map-set staked-nfts stake-key (merge stake-info { 
      last-claim: stacks-block-height,
      rewards-earned: (+ (get rewards-earned stake-info) pending-rewards)
    }))
    
    (let (
      (user-stake (default-to 
        { total-staked: u0, last-claim: stacks-block-height, total-rewards: u0 }
        (map-get? user-stakes owner)
      ))
    )
      (map-set user-stakes owner (merge user-stake {
        last-claim: stacks-block-height,
        total-rewards: (+ (get total-rewards user-stake) pending-rewards)
      }))
    )
    
    (try! (ft-mint? boost-token pending-rewards recipient))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending-rewards))
    (try! (distribute-referral-bonus owner pending-rewards))
    (ok pending-rewards)
  )
)

(define-public (mint-nft (token-id uint) (recipient principal))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (map-set nft-owners token-id recipient)
    (ok token-id)
  )
)

(define-public (set-nft-collection (token-id uint) (collection (string-ascii 50)))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (> (len collection) u0) ERR_INVALID_COLLECTION)
    (map-set nft-collections token-id collection)
    (ok true)
  )
)

(define-public (set-collection-bonus-rate (collection (string-ascii 50)) (bonus-rate uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (> (len collection) u0) ERR_INVALID_COLLECTION)
    (map-set collection-bonus-rates collection bonus-rate)
    (ok true)
  )
)

(define-public (set-lock-period-multiplier (lock-period uint) (multiplier uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (> multiplier u0) ERR_INVALID_AMOUNT)
    (map-set lock-period-multipliers lock-period multiplier)
    (ok true)
  )
)

(define-public (set-referral-bonus-rate (new-rate uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (<= new-rate u50) ERR_INVALID_AMOUNT)
    (var-set referral-bonus-rate new-rate)
    (ok true)
  )
)

(define-public (set-referrer (referrer principal))
  (let (
    (user tx-sender)
    (existing-referrer (map-get? user-referrers user))
  )
    (asserts! (is-none existing-referrer) ERR_REFERRER_ALREADY_SET)
    (asserts! (not (is-eq user referrer)) ERR_CANNOT_REFER_SELF)
    
    (map-set user-referrers user referrer)
    
    (let (
      (referrer-stats (default-to 
        { total-referrals: u0, total-referral-rewards: u0 }
        (map-get? referral-stats referrer)
      ))
    )
      (map-set referral-stats referrer {
        total-referrals: (+ (get total-referrals referrer-stats) u1),
        total-referral-rewards: (get total-referral-rewards referrer-stats)
      })
    )
    
    (ok true)
  )
)

(define-public (set-reward-destination (destination principal))
  (let (
    (user tx-sender)
  )
    (map-set reward-destinations user destination)
    (ok true)
  )
)

(define-public (set-boost-rate (token-id uint) (boost-rate uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (> boost-rate u0) ERR_INVALID_AMOUNT)
    (map-set nft-boost-rates token-id boost-rate)
    (ok true)
  )
)

(define-public (stake-nft (token-id uint))
  (let (
    (owner tx-sender)
    (stake-key { token-id: token-id, owner: owner })
    (boost-multiplier (get-boost-multiplier token-id))
    (collection (map-get? nft-collections token-id))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-nft-owner token-id owner) ERR_NOT_OWNER)
    (asserts! (is-none (map-get? staked-nfts stake-key)) ERR_ALREADY_STAKED)
    
    (map-set staked-nfts stake-key {
      staked-at: stacks-block-height,
      boost-multiplier: boost-multiplier,
      rewards-earned: u0,
      last-claim: stacks-block-height
    })
    
    (update-user-stake owner 1)
    (var-set total-staked-count (+ (var-get total-staked-count) u1))
    
    (match collection
      some-collection (update-collection-stake owner some-collection 1)
      true
    )
    
    (ok true)
  )
)

(define-public (stake-nft-with-lock (token-id uint) (lock-period uint))
  (let (
    (owner tx-sender)
    (stake-key { token-id: token-id, owner: owner })
    (boost-multiplier (get-boost-multiplier token-id))
    (collection (map-get? nft-collections token-id))
    (lock-end-block (+ stacks-block-height lock-period))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-nft-owner token-id owner) ERR_NOT_OWNER)
    (asserts! (is-none (map-get? staked-nfts stake-key)) ERR_ALREADY_STAKED)
    (asserts! (is-some (map-get? lock-period-multipliers lock-period)) ERR_INVALID_LOCK_PERIOD)
    
    (map-set staked-nfts stake-key {
      staked-at: stacks-block-height,
      boost-multiplier: boost-multiplier,
      rewards-earned: u0,
      last-claim: stacks-block-height
    })
    
    (map-set nft-lock-info stake-key {
      lock-period: lock-period,
      lock-end-block: lock-end-block
    })
    
    (update-user-stake owner 1)
    (var-set total-staked-count (+ (var-get total-staked-count) u1))
    
    (match collection
      some-collection (update-collection-stake owner some-collection 1)
      true
    )
    
    (ok true)
  )
)

(define-public (unstake-nft (token-id uint))
  (let (
    (owner tx-sender)
    (recipient (resolve-reward-recipient tx-sender))
    (stake-key { token-id: token-id, owner: owner })
    (stake-info (unwrap! (map-get? staked-nfts stake-key) ERR_NOT_STAKED))
    (collection (map-get? nft-collections token-id))
    (pending-rewards (calculate-rewards-with-collection 
      token-id
      owner
      (get staked-at stake-info) 
      (get boost-multiplier stake-info)
      (get last-claim stake-info)
    ))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-lock-expired token-id owner) ERR_STILL_LOCKED)
    
    (map-delete staked-nfts stake-key)
    (map-delete nft-lock-info stake-key)
    (update-user-stake owner -1)
    (var-set total-staked-count (- (var-get total-staked-count) u1))
    
    (match collection
      some-collection (update-collection-stake owner some-collection -1)
      true
    )
    
    (if (> pending-rewards u0)
      (begin
        (try! (ft-mint? boost-token pending-rewards recipient))
        (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending-rewards))
      )
      true
    )
    
    (ok pending-rewards)
  )
)

(define-public (claim-rewards (token-id uint))
  (let (
    (owner tx-sender)
    (recipient (resolve-reward-recipient tx-sender))
    (stake-key { token-id: token-id, owner: owner })
    (stake-info (unwrap! (map-get? staked-nfts stake-key) ERR_NOT_STAKED))
    (pending-rewards (calculate-rewards-with-collection 
      token-id
      owner
      (get staked-at stake-info) 
      (get boost-multiplier stake-info)
      (get last-claim stake-info)
    ))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (> pending-rewards u0) ERR_INVALID_AMOUNT)
    
    (map-set staked-nfts stake-key (merge stake-info { 
      last-claim: stacks-block-height,
      rewards-earned: (+ (get rewards-earned stake-info) pending-rewards)
    }))
    
    (let (
      (user-stake (default-to 
        { total-staked: u0, last-claim: stacks-block-height, total-rewards: u0 }
        (map-get? user-stakes owner)
      ))
    )
      (map-set user-stakes owner (merge user-stake {
        last-claim: stacks-block-height,
        total-rewards: (+ (get total-rewards user-stake) pending-rewards)
      }))
    )
    
    (try! (ft-mint? boost-token pending-rewards recipient))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending-rewards))
    (ok pending-rewards)
  )
)

(define-public (stake-nfts-batch (token-ids (list 20 uint)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (fold check-and-stake token-ids (ok (list)))
  )
)

(define-private (check-and-stake (token-id uint) (acc (response (list 20 uint) uint)))
  (match acc
    ok-list (match (stake-single-nft token-id)
      success (ok (unwrap-panic (as-max-len? (append ok-list token-id) u20)))
      error (err error)
    )
    error (err error)
  )
)

(define-public (unstake-nfts-batch (token-ids (list 20 uint)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (ok (fold check-and-unstake token-ids { total-rewards: u0, successful: (list) }))
  )
)

(define-private (check-and-unstake (token-id uint) (acc { total-rewards: uint, successful: (list 20 uint) }))
  (match (unstake-single-nft token-id)
    success (let (
      (new-total (+ (get total-rewards acc) success))
      (new-list (unwrap-panic (as-max-len? (append (get successful acc) token-id) u20)))
    )
      { total-rewards: new-total, successful: new-list }
    )
    error acc
  )
)

(define-public (claim-rewards-batch (token-ids (list 20 uint)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (ok (fold check-and-claim token-ids { total-claimed: u0, successful: (list) }))
  )
)

(define-private (check-and-claim (token-id uint) (acc { total-claimed: uint, successful: (list 20 uint) }))
  (match (claim-single-nft-rewards token-id)
    success (let (
      (new-total (+ (get total-claimed acc) success))
      (new-list (unwrap-panic (as-max-len? (append (get successful acc) token-id) u20)))
    )
      { total-claimed: new-total, successful: new-list }
    )
    error acc
  )
)

(define-public (claim-all-rewards)
  (let (
    (owner tx-sender)
    (user-stake (unwrap! (map-get? user-stakes owner) ERR_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (> (get total-staked user-stake) u0) ERR_NOT_FOUND)
    (ok u0)
  )
)

(define-public (set-base-reward-rate (new-rate uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (> new-rate u0) ERR_INVALID_AMOUNT)
    (var-set base-reward-rate new-rate)
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-read-only (get-stake-info (token-id uint) (owner principal))
  (map-get? staked-nfts { token-id: token-id, owner: owner })
)

(define-read-only (get-user-stakes (user principal))
  (map-get? user-stakes user)
)

(define-read-only (get-pending-rewards (token-id uint) (owner principal))
  (let (
    (stake-info (unwrap! (map-get? staked-nfts { token-id: token-id, owner: owner }) (err u0)))
  )
    (ok (calculate-rewards-with-collection 
      token-id
      owner
      (get staked-at stake-info) 
      (get boost-multiplier stake-info)
      (get last-claim stake-info)
    ))
  )
)

(define-read-only (get-boost-rate (token-id uint))
  (map-get? nft-boost-rates token-id)
)

(define-read-only (get-nft-owner (token-id uint))
  (map-get? nft-owners token-id)
)

(define-read-only (get-contract-stats)
  {
    base-reward-rate: (var-get base-reward-rate),
    total-staked-count: (var-get total-staked-count),
    contract-paused: (var-get contract-paused),
    total-rewards-distributed: (var-get total-rewards-distributed)
  }
)

(define-read-only (is-staked (token-id uint) (owner principal))
  (is-some (map-get? staked-nfts { token-id: token-id, owner: owner }))
)

(define-read-only (get-base-reward-rate)
  (var-get base-reward-rate)
)

(define-read-only (get-total-staked)
  (var-get total-staked-count)
)

(define-read-only (is-paused)
  (var-get contract-paused)
)

(define-read-only (get-nft-collection (token-id uint))
  (map-get? nft-collections token-id)
)

(define-read-only (get-collection-bonus-rate (collection (string-ascii 50)))
  (map-get? collection-bonus-rates collection)
)

(define-read-only (get-user-collection-stakes (user principal) (collection (string-ascii 50)))
  (map-get? user-collection-stakes { user: user, collection: collection })
)

(define-read-only (get-collection-bonus-for-user (user principal) (collection (string-ascii 50)))
  (get-collection-bonus user collection)
)

(define-read-only (get-nft-lock-info (token-id uint) (owner principal))
  (map-get? nft-lock-info { token-id: token-id, owner: owner })
)

(define-read-only (get-lock-period-multiplier (lock-period uint))
  (map-get? lock-period-multipliers lock-period)
)

(define-read-only (is-nft-locked (token-id uint) (owner principal))
  (not (is-lock-expired token-id owner))
)

(define-read-only (get-lock-time-remaining (token-id uint) (owner principal))
  (let (
    (lock-info (map-get? nft-lock-info { token-id: token-id, owner: owner }))
  )
    (match lock-info
      some-lock (let (
        (lock-end (get lock-end-block some-lock))
      )
        (if (> lock-end stacks-block-height)
          (some (- lock-end stacks-block-height))
          (some u0)
        )
      )
      none
    )
  )
)

(define-read-only (get-pending-rewards-batch (token-ids (list 20 uint)) (owner principal))
  (map get-single-pending-reward-helper token-ids)
)

(define-private (get-single-pending-reward-helper (token-id uint))
  (match (get-pending-rewards token-id tx-sender)
    ok-result ok-result
    err-result u0
  )
)

(define-read-only (get-stake-info-batch (token-ids (list 20 uint)) (owner principal))
  (map get-single-stake-helper token-ids)
)

(define-private (get-single-stake-helper (token-id uint))
  (map-get? staked-nfts { token-id: token-id, owner: tx-sender })
)

(define-read-only (get-batch-lock-status (token-ids (list 20 uint)) (owner principal))
  (map get-single-lock-status-helper token-ids)
)

(define-private (get-single-lock-status-helper (token-id uint))
  (is-nft-locked token-id tx-sender)
)

(define-read-only (get-referrer (user principal))
  (map-get? user-referrers user)
)

(define-read-only (get-referral-stats (referrer principal))
  (map-get? referral-stats referrer)
)

(define-read-only (get-referral-bonus-rate)
  (var-get referral-bonus-rate)
)

(define-read-only (get-reward-destination (user principal))
  (map-get? reward-destinations user)
)
