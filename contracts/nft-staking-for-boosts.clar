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

(define-data-var base-reward-rate uint u10)
(define-data-var total-staked-count uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-rewards-distributed uint u0)

(define-private (get-boost-multiplier (token-id uint))
  (default-to u100 (map-get? nft-boost-rates token-id))
)

(define-private (calculate-rewards (staked-at uint) (boost-multiplier uint) (last-claim uint))
  (let (
    (blocks-since-claim (- stacks-block-height last-claim))
    (base-rewards (* blocks-since-claim (var-get base-reward-rate)))
  )
    (/ (* base-rewards boost-multiplier) u100)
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

(define-public (mint-nft (token-id uint) (recipient principal))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (map-set nft-owners token-id recipient)
    (ok token-id)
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
    (ok true)
  )
)

(define-public (unstake-nft (token-id uint))
  (let (
    (owner tx-sender)
    (stake-key { token-id: token-id, owner: owner })
    (stake-info (unwrap! (map-get? staked-nfts stake-key) ERR_NOT_STAKED))
    (pending-rewards (calculate-rewards 
      (get staked-at stake-info) 
      (get boost-multiplier stake-info)
      (get last-claim stake-info)
    ))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    
    (map-delete staked-nfts stake-key)
    (update-user-stake owner -1)
    (var-set total-staked-count (- (var-get total-staked-count) u1))
    
    (if (> pending-rewards u0)
      (begin
        (try! (ft-mint? boost-token pending-rewards owner))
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
    (stake-key { token-id: token-id, owner: owner })
    (stake-info (unwrap! (map-get? staked-nfts stake-key) ERR_NOT_STAKED))
    (pending-rewards (calculate-rewards 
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
    
    (try! (ft-mint? boost-token pending-rewards owner))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending-rewards))
    (ok pending-rewards)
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
    (ok (calculate-rewards 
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
