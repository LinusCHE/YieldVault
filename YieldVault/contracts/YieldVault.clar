;; YieldVault - Automated Yield Farming Protocol
;; Constant-product staking pools with automated reward distribution

;; Constants
(define-constant vault-manager tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-pool-exists (err u306))
(define-constant err-pool-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant multiplier u1000)
(define-constant harvest-fee u3) ;; 0.3% fee per harvest

;; State Variables
(define-data-var pool-id-counter uint u0)

;; Storage Maps
(define-map yield-pools
  { pool-id: uint }
  {
    staking-token: principal,
    reward-token: principal,
    staking-reserve: uint,
    reward-reserve: uint,
    vault-shares: uint
  }
)

(define-map staking-positions
  { pool-id: uint, farmer: principal }
  { stake-amount: uint }
)

(define-map pool-directory
  { manager: principal, staking-token: principal, reward-token: principal }
  { pool-id: uint }
)

;; Read-only Functions

(define-read-only (get-pool (pool-id uint))
  (map-get? yield-pools { pool-id: pool-id })
)

(define-read-only (get-staking-position (pool-id uint) (farmer principal))
  (default-to
    { stake-amount: u0 }
    (map-get? staking-positions { pool-id: pool-id, farmer: farmer })
  )
)

(define-read-only (find-pool (staking-token principal) (reward-token principal))
  (map-get? pool-directory { manager: vault-manager, staking-token: staking-token, reward-token: reward-token })
)

(define-read-only (calculate-harvest-output (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- multiplier harvest-fee)) u0))
      (numerator (* amount-in-with-fee reserve-out))
      (denominator-value (+ (* reserve-in multiplier) amount-in-with-fee))
    )
    (ok (/ numerator denominator-value))
  )
)

(define-read-only (preview-harvest (pool-id uint) (token-in principal) (amount-in uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (staking-token (get staking-token pool))
      (reward-token (get reward-token pool))
      (staking-reserve (get staking-reserve pool))
      (reward-reserve (get reward-reserve pool))
    )
    (if (is-eq token-in staking-token)
      (calculate-harvest-output amount-in staking-reserve reward-reserve)
      (if (is-eq token-in reward-token)
        (calculate-harvest-output amount-in reward-reserve staking-reserve)
        err-pool-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (minimum (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (initialize-pool (staking-token principal) (reward-token principal) (initial-stake uint) (initial-reward uint))
  (let
    (
      (pool-id (var-get pool-id-counter))
      (initial-vault-shares (sqrti (* initial-stake initial-reward)))
    )
    (asserts! (> initial-stake u0) err-zero-amount)
    (asserts! (> initial-reward u0) err-zero-amount)
    (asserts! (is-none (find-pool staking-token reward-token)) err-pool-exists)

    ;; Store pool state
    (map-set yield-pools
      { pool-id: pool-id }
      {
        staking-token: staking-token,
        reward-token: reward-token,
        staking-reserve: initial-stake,
        reward-reserve: initial-reward,
        vault-shares: initial-vault-shares
      }
    )

    ;; Register pool
    (map-set pool-directory
      { manager: vault-manager, staking-token: staking-token, reward-token: reward-token }
      { pool-id: pool-id }
    )

    ;; Credit initial vault shares
    (map-set staking-positions
      { pool-id: pool-id, farmer: tx-sender }
      { stake-amount: initial-vault-shares }
    )

    ;; Advance counter
    (var-set pool-id-counter (+ pool-id u1))

    (ok pool-id)
  )
)

(define-public (deposit-stake (pool-id uint) (amount-stake uint) (amount-reward uint) (min-vault-shares uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (staking-reserve (get staking-reserve pool))
      (reward-reserve (get reward-reserve pool))
      (vault-shares (get vault-shares pool))
      (shares-minted (minimum
        (/ (* amount-stake vault-shares) staking-reserve)
        (/ (* amount-reward vault-shares) reward-reserve)
      ))
      (current-stake (get stake-amount (get-staking-position pool-id tx-sender)))
    )
    (asserts! (> amount-stake u0) err-zero-amount)
    (asserts! (> amount-reward u0) err-zero-amount)
    (asserts! (>= shares-minted min-vault-shares) err-slippage-exceeded)

    ;; Update reserves
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool {
        staking-reserve: (+ staking-reserve amount-stake),
        reward-reserve: (+ reward-reserve amount-reward),
        vault-shares: (+ vault-shares shares-minted)
      })
    )

    ;; Update staking position
    (map-set staking-positions
      { pool-id: pool-id, farmer: tx-sender }
      { stake-amount: (+ current-stake shares-minted) }
    )

    (ok shares-minted)
  )
)

(define-public (withdraw-stake (pool-id uint) (shares-redeemed uint) (min-stake uint) (min-reward uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (staking-reserve (get staking-reserve pool))
      (reward-reserve (get reward-reserve pool))
      (vault-shares (get vault-shares pool))
      (current-stake (get stake-amount (get-staking-position pool-id tx-sender)))
      (withdrawn-stake (/ (* shares-redeemed staking-reserve) vault-shares))
      (withdrawn-reward (/ (* shares-redeemed reward-reserve) vault-shares))
    )
    (asserts! (> shares-redeemed u0) err-zero-amount)
    (asserts! (>= current-stake shares-redeemed) err-insufficient-balance)
    (asserts! (>= withdrawn-stake min-stake) err-slippage-exceeded)
    (asserts! (>= withdrawn-reward min-reward) err-slippage-exceeded)

    ;; Update reserves
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool {
        staking-reserve: (- staking-reserve withdrawn-stake),
        reward-reserve: (- reward-reserve withdrawn-reward),
        vault-shares: (- vault-shares shares-redeemed)
      })
    )

    ;; Update staking position
    (map-set staking-positions
      { pool-id: pool-id, farmer: tx-sender }
      { stake-amount: (- current-stake shares-redeemed) }
    )

    (ok { withdrawn-stake: withdrawn-stake, withdrawn-reward: withdrawn-reward })
  )
)

(define-public (harvest-stake-for-reward (pool-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (staking-reserve (get staking-reserve pool))
      (reward-reserve (get reward-reserve pool))
      (amount-out (unwrap! (calculate-harvest-output amount-in staking-reserve reward-reserve) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update reserves
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool {
        staking-reserve: (+ staking-reserve amount-in),
        reward-reserve: (- reward-reserve amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (harvest-reward-for-stake (pool-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (staking-reserve (get staking-reserve pool))
      (reward-reserve (get reward-reserve pool))
      (amount-out (unwrap! (calculate-harvest-output amount-in reward-reserve staking-reserve) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update reserves
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool {
        staking-reserve: (- staking-reserve amount-out),
        reward-reserve: (+ reward-reserve amount-in)
      })
    )

    (ok amount-out)
  )
)