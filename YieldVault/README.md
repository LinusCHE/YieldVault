# YieldVault

An automated yield farming protocol built on Stacks blockchain, implementing constant-product staking pools for optimized reward distribution and liquidity provision.

## Overview

YieldVault provides automated yield generation through staking pools that maintain a constant-product relationship between staked tokens and reward tokens, ensuring sustainable and predictable yield distribution.

## Key Features

- **Constant-Product Pools**: Maintains staking_reserve * reward_reserve = k for balanced yields
- **Automated Harvesting**: Smart contract-driven reward distribution
- **Vault Shares**: Represent proportional stake in yield pools
- **Slippage Protection**: Minimum output guarantees on all operations
- **Harvest Fee**: 0.3% fee per harvest distributed to vault share holders
- **Flexible Staking**: Deposit and withdraw at any time

## Core Concepts

### Yield Pools
Staking pools that pair a staking token with a reward token. The constant-product formula ensures:
- Sustainable reward distribution
- Automatic yield adjustment
- Deep liquidity for harvesting
- Fair share allocation

### Vault Shares
Fungible tokens representing your stake in a pool:
- Proportional claim on pool reserves
- Accrue value from harvest fees
- Transferable (in future versions)
- Composable with other DeFi protocols

### Constant-Product Formula
```
staking_reserve * reward_reserve = k (constant)
```

This ensures balanced and sustainable yield generation.

## Usage

### Initialize a Pool

```clarity
;; Create a new yield pool
(contract-call? .yield-vault initialize-pool
  'SP1ABC.staking-token
  'SP2DEF.reward-token
  u1000000   ;; initial staking tokens
  u500000    ;; initial reward tokens
)
```

### Deposit Stake

```clarity
;; Stake tokens to earn yield
(contract-call? .yield-vault deposit-stake
  u0         ;; pool-id
  u100000    ;; amount of staking tokens
  u50000     ;; amount of reward tokens to add
  u45000     ;; minimum vault shares (slippage protection)
)
```

### Withdraw Stake

```clarity
;; Withdraw your stake
(contract-call? .yield-vault withdraw-stake
  u0       ;; pool-id
  u50000   ;; vault shares to redeem
  u45000   ;; minimum staking tokens
  u22000   ;; minimum reward tokens
)
```

### Harvest Rewards

```clarity
;; Convert staked tokens to rewards
(contract-call? .yield-vault harvest-stake-for-reward
  u0       ;; pool-id
  u10000   ;; staking tokens to convert
  u4500    ;; minimum rewards (slippage protection)
)

;; Convert rewards back to staked tokens
(contract-call? .yield-vault harvest-reward-for-stake
  u0       ;; pool-id
  u5000    ;; reward tokens to convert
  u9500    ;; minimum staking tokens
)
```

### Preview Harvest

```clarity
;; Estimate harvest output before executing
(contract-call? .yield-vault preview-harvest
  u0                            ;; pool-id
  'SP1ABC.staking-token        ;; token you're converting
  u10000                        ;; amount
)
```

## Read-Only Functions

### get-pool
Retrieve complete pool information including reserves and vault shares.

```clarity
(get-pool pool-id)
```

### get-staking-position
Check a farmer's position in a specific pool.

```clarity
(get-staking-position pool-id farmer-address)
```

### find-pool
Locate a pool by its token pair.

```clarity
(find-pool staking-token reward-token)
```

### preview-harvest
Calculate expected output for a harvest without executing.

```clarity
(preview-harvest pool-id token-in amount-in)
```

## Fee Structure

- **Harvest Fee**: 0.3% per harvest
- **Fee Distribution**: All fees remain in pool, benefiting vault share holders
- **No Deposit/Withdrawal Fees**: Free entry and exit

## Yield Mechanics

### How Yields are Generated

1. **Initial Pool**: Staking and reward tokens deposited
2. **Harvesting**: Users convert staked tokens to rewards (or vice versa)
3. **Fee Accumulation**: 0.3% of each harvest stays in pool
4. **Yield Accrual**: Vault shares increase in value as fees accumulate

### APY Calculation

```
APY = (harvest_fees_accumulated / total_value_locked) * (harvests_per_year / days_elapsed)
```

Actual APY depends on:
- Trading volume (harvest frequency)
- Total value locked (TVL)
- Pool utilization rate

## Example Scenarios

### Scenario 1: Initializing a Pool
**Setup**: Alice creates STX/USDA yield pool
- Initial stake: 10,000 STX
- Initial rewards: 50,000 USDA
- Vault shares minted: sqrt(10,000 * 50,000) = 22,361
- Alice receives 22,361 shares

### Scenario 2: Depositing Stake
**Action**: Bob adds liquidity
- Current reserves: 10,000 STX / 50,000 USDA
- Bob deposits: 1,000 STX / 5,000 USDA (10% of pool)
- Shares minted: 2,236 (10% of existing 22,361)
- Bob receives 2,236 shares

### Scenario 3: Harvesting Rewards
**Action**: Carol converts staked STX to USDA rewards
- Input: 100 STX
- After 0.3% fee: 99.7 STX to pool
- Current reserves: 10,000 STX / 50,000 USDA
- Output: ~497 USDA
- New reserves: 10,100 STX / 49,503 USDA
- Fees benefit all vault share holders

### Scenario 4: Withdrawing
**Action**: Bob redeems 1,118 shares (50% of his position)
- Total shares: 24,597
- Current reserves: 10,100 STX / 49,503 USDA
- Bob receives: ~459 STX + ~2,252 USDA
- Bob retains: 1,118 shares

## Impermanent Gain vs Loss

Unlike traditional AMMs, yield vaults can experience **impermanent gain**:
- Harvest fees accumulate in the pool
- Vault shares increase in value over time
- Even with price divergence, fees may compensate

### Example
- Start: 10,000 STX + 50,000 USDA (1 STX = 5 USDA)
- After harvests: 10,500 STX + 52,000 USDA (fees accumulated)
- Price changes: 1 STX = 10 USDA
- Your shares now worth more than simple holding due to fees

## Security Considerations

### For Farmers
- Understand yield mechanics
- Monitor pool utilization
- Start with small amounts
- Verify token contracts

### For Harvesters
- Check pool depth before large harvests
- Use slippage protection
- Be aware of price impact
- Consider gas costs

### Contract Security
- Immutable core logic
- No admin withdrawal functions
- Bitcoin-anchored security
- Transparent on-chain reserves

## Error Codes

- `u300`: Unauthorized operation
- `u301`: Vault paused
- `u302`: Insufficient pool liquidity
- `u303`: Invalid value provided
- `u304`: Slippage exceeded minimum
- `u305`: Zero amount not allowed
- `u306`: Pool already exists
- `u307`: Pool not found
- `u308`: Insufficient balance

## Mathematical Formulas

### Constant Product
```
staking_reserve * reward_reserve = k (constant)
```

### Harvest Output
```
amount_out = (amount_in * 997 * reserve_out) / (reserve_in * 1000 + amount_in * 997)
```

### Vault Shares Minted
```
shares = min(
  (amount_stake * vault_shares) / staking_reserve,
  (amount_reward * vault_shares) / reward_reserve
)
```

### Withdrawal Amounts
```
withdrawn_stake = (shares_redeemed * staking_reserve) / vault_shares
withdrawn_reward = (shares_redeemed * reward_reserve) / vault_shares
```

## Yield Optimization Strategies

### Strategy 1: Buy and Hold Shares
- Deposit liquidity once
- Hold vault shares long-term
- Benefit from accumulated harvest fees
- Simple, low-effort strategy

### Strategy 2: Active Rebalancing
- Monitor pool ratios
- Harvest when favorable
- Re-stake at optimal times
- Higher returns, more active

### Strategy 3: Liquidity Mining
- Provide deep liquidity
- Capture high-volume harvest fees
- Compound returns regularly
- Maximum yield potential

## Integration Guide

### Frontend Integration
```javascript
// Get pool info
const pool = await readContract('get-pool', [poolId]);

// Calculate APY
const tvl = pool.staking_reserve + pool.reward_reserve;
const apy = calculateAPY(pool, historicalData);

// Preview harvest
const estimatedReward = await readContract('preview-harvest', [
  poolId,
  stakingToken,
  amount
]);

// Execute deposit with slippage protection
const minShares = estimatedShares * 0.99; // 1% slippage
await writeContract('deposit-stake', [
  poolId,
  stakeAmount,
  rewardAmount,
  minShares
]);
```

### Yield Aggregator Integration
```javascript
// Compare yields across pools
const pools = await getAllPools();
const yields = await Promise.all(
  pools.map(p => calculateYield(p))
);

// Find best yield opportunity
const bestPool = pools[yields.indexOf(Math.max(...yields))];

// Auto-compound strategy
async function autoCompound(poolId) {
  const position = await getPosition(poolId);
  const rewards = await estimateAccruedRewards(position);
  
  if (rewards > threshold) {
    await harvestAndRestake(poolId);
  }
}
```