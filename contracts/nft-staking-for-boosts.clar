(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_STAKED (err u102))
(define-constant ERR_NOT_STAKED (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))
(define-constant ERR_TRANSFER_FAILED (err u106))

(define-fungible-token boost-token)

(define-map staked-nfts 
  { token-id: uint, owner: principal }
  { 
    staked-at: uint,
    boost-multiplier: uint,
    rewards-earned: uint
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

(define-data-var base-reward-rate uint u10)
(define-data-var total-staked-count uint u0)
(define-data-var contract-paused bool false)

(define-private (get-boost-multiplier (token-id uint))
  (default-to u100 (map-get? nft-boost-rates token-id))
)

(define-private (calculate-rewards (staked-at uint) (boost-multiplier uint))
  (let (
    (blocks-staked (- stacks-block-height staked-at))
    (base-rewards (* blocks-staked (var-get base-reward-rate)))
  )
    (/ (* base-rewards boost-multiplier) u100)
  )
)

(define-private (is-nft-owner (token-id uint) (owner principal))
  (is-eq owner tx-sender)
)

(define-public (initialize-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (try! (ft-mint? boost-token u1000000 CONTRACT_OWNER))
    (map-set nft-boost-rates u1 u150)
    (map-set nft-boost-rates u2 u200)
    (map-set nft-boost-rates u3 u125)
    (map-set nft-boost-rates u4 u175)
    (map-set nft-boost-rates u5 u300)
    (ok true)
  )
)

(define-public (stake-nft (token-id uint))
  (let (
    (staker tx-sender)
    (boost-multiplier (get-boost-multiplier token-id))
    (current-stake (map-get? staked-nfts { token-id: token-id, owner: staker }))
    (user-data (default-to 
      { total-staked: u0, last-claim: stacks-block-height, total-rewards: u0 }
      (map-get? user-stakes staker)
    ))
  )
    (asserts! (not (var-get contract-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-none current-stake) ERR_ALREADY_STAKED)
    (asserts! (is-nft-owner token-id staker) ERR_NOT_AUTHORIZED)
    
    (map-set staked-nfts 
      { token-id: token-id, owner: staker }
      {
        staked-at: stacks-block-height,
        boost-multiplier: boost-multiplier,
        rewards-earned: u0
      }
    )
    
    (map-set user-stakes staker
      {
        total-staked: (+ (get total-staked user-data) u1),
        last-claim: stacks-block-height,
        total-rewards: (get total-rewards user-data)
      }
    )
    
    (var-set total-staked-count (+ (var-get total-staked-count) u1))
    (ok token-id)
  )
)

(define-public (unstake-nft (token-id uint))
  (let (
    (staker tx-sender)
    (stake-data (map-get? staked-nfts { token-id: token-id, owner: staker }))
    (user-data (unwrap! (map-get? user-stakes staker) ERR_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-some stake-data) ERR_NOT_STAKED)
    
    (let (
      (stake-info (unwrap-panic stake-data))
      (rewards (calculate-rewards 
        (get staked-at stake-info) 
        (get boost-multiplier stake-info)
      ))
    )
      (try! (ft-mint? boost-token rewards staker))
      
      (map-delete staked-nfts { token-id: token-id, owner: staker })
      
      (map-set user-stakes staker
        {
          total-staked: (- (get total-staked user-data) u1),
          last-claim: stacks-block-height,
          total-rewards: (+ (get total-rewards user-data) rewards)
        }
      )
      
      (var-set total-staked-count (- (var-get total-staked-count) u1))
      (ok rewards)
    )
  )
)

(define-public (claim-rewards (token-id uint))
  (let (
    (staker tx-sender)
    (stake-data (map-get? staked-nfts { token-id: token-id, owner: staker }))
    (user-data (unwrap! (map-get? user-stakes staker) ERR_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_NOT_AUTHORIZED)
    (asserts! (is-some stake-data) ERR_NOT_STAKED)
    
    (let (
      (stake-info (unwrap-panic stake-data))
      (rewards (calculate-rewards 
        (get staked-at stake-info) 
        (get boost-multiplier stake-info)
      ))
    )
      (asserts! (> rewards u0) ERR_INVALID_AMOUNT)
      (try! (ft-mint? boost-token rewards staker))
      
      (map-set staked-nfts 
        { token-id: token-id, owner: staker }
        {
          staked-at: stacks-block-height,
          boost-multiplier: (get boost-multiplier stake-info),
          rewards-earned: (+ (get rewards-earned stake-info) rewards)
        }
      )
      
      (map-set user-stakes staker
        {
          total-staked: (get total-staked user-data),
          last-claim: stacks-block-height,
          total-rewards: (+ (get total-rewards user-data) rewards)
        }
      )
      
      (ok rewards)
    )
  )
)

(define-public (set-boost-rate (token-id uint) (multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> multiplier u0) ERR_INVALID_AMOUNT)
    (map-set nft-boost-rates token-id multiplier)
    (ok true)
  )
)

(define-public (set-base-reward-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> new-rate u0) ERR_INVALID_AMOUNT)
    (var-set base-reward-rate new-rate)
    (ok true)
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (emergency-withdraw (token-id uint) (owner principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-delete staked-nfts { token-id: token-id, owner: owner })
    (ok true)
  )
)

(define-read-only (get-stake-info (token-id uint) (owner principal))
  (map-get? staked-nfts { token-id: token-id, owner: owner })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stakes user)
)

(define-read-only (get-pending-rewards (token-id uint) (owner principal))
  (match (map-get? staked-nfts { token-id: token-id, owner: owner })
    stake-data (some (calculate-rewards 
      (get staked-at stake-data) 
      (get boost-multiplier stake-data)
    ))
    none
  )
)

(define-read-only (get-boost-rate (token-id uint))
  (map-get? nft-boost-rates token-id)
)

(define-read-only (get-contract-stats)
  {
    total-staked: (var-get total-staked-count),
    base-reward-rate: (var-get base-reward-rate),
    contract-paused: (var-get contract-paused)
  }
)

(define-read-only (get-token-balance (user principal))
  (ft-get-balance boost-token user)
)