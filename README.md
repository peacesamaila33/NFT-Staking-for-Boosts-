# 🚀 NFT Staking for Boosts

> **Stake your NFTs, earn boost tokens over time! ⏰💎**

A Clarity smart contract that allows users to stake their NFTs and earn fungible token rewards (boosts) based on staking duration. Perfect for learning token interactions in the Stacks ecosystem! 

## ✨ Features

- 🔒 **Secure NFT Staking**: Lock your NFTs in the contract
- 💰 **Time-based Rewards**: Earn boosts proportional to staking duration  
- ⚡ **Flexible Claiming**: Claim your earned boosts anytime
- 🛡️ **Emergency Unstake**: Withdraw NFTs without rewards if needed
- 📊 **Comprehensive Tracking**: Monitor all staking activities
- ⚙️ **Configurable Parameters**: Adjustable boost rates and minimum staking periods

## 🎯 Core Mechanics

1. **Stake NFTs** → Lock them in the contract
2. **Earn Boosts** → Accumulate rewards over time (blocks staked × multiplier)
3. **Unstake & Claim** → Withdraw NFTs and claim earned boosts
4. **Track Progress** → Monitor staking status and pending rewards

## 🛠️ Setup & Configuration

### Initial Setup
```clarity
;; Set the FT and NFT contracts (owner only)
(contract-call? .nft-staking-for-boosts set-contracts 'ST1...FT-CONTRACT 'ST1...NFT-CONTRACT)

;; Configure boost multiplier (default: 10 boosts per block)
(contract-call? .nft-staking-for-boosts set-boost-multiplier u15)

;; Set minimum staking period (default: 144 blocks ≈ 1 day)
(contract-call? .nft-staking-for-boosts set-min-stake-blocks u288)
```

## 📖 Usage Guide

### 🔐 Staking NFTs
```clarity
;; Stake NFT with ID 1
(contract-call? .nft-staking-for-boosts stake u1)
```

### 🎁 Unstaking & Earning Boosts
```clarity
;; Unstake NFT and automatically earn boosts
(contract-call? .nft-staking-for-boosts unstake u1)

;; Claim accumulated boosts
(contract-call? .nft-staking-for-boosts claim-boosts)
```

### 🚨 Emergency Functions
```clarity
;; Emergency unstake (no rewards earned)
(contract-call? .nft-staking-for-boosts emergency-unstake u1)
```

### 📊 Read-Only Functions
```clarity
;; Check earned boosts
(contract-call? .nft-staking-for-boosts get-earned-boosts 'ST1...)

;; View staked NFTs for a user
(contract-call? .nft-staking-for-boosts get-user-staked-nfts 'ST1...)

;; Calculate pending boosts for specific NFT
(contract-call? .nft-staking-for-boosts calculate-pending-boosts 'ST1... u1)

;; Check if NFT is staked
(contract-call? .nft-staking-for-boosts is-nft-staked u1)

;; Get contract configuration
(contract-call? .nft-staking-for-boosts get-contract-settings)
```

## 🏗️ Contract Architecture

### Data Structures
- **stakes**: Maps (staker, nft-id) → staking timestamp
- **staked-nfts**: Maps nft-id → (staker, timestamp) 
- **earned-boosts**: Maps staker → total earned boosts
- **user-stakes**: Maps staker → list of staked NFT IDs

### Key Variables
- `boost-multiplier`: Boosts earned per block staked
- `min-stake-blocks`: Minimum blocks required before unstaking
- `ft-contract` & `nft-contract`: Addresses of token contracts

## 🔧 Development

### Testing with Clarinet
```bash
clarinet test
clarinet console
```

### Deployment
```bash
clarinet deploy --testnet
```

## 🎓 Learning Outcomes

This contract teaches:
- 🔄 **Token Interactions**: Working with both FT and NFT traits
- 🗺️ **Complex Data Mapping**: Multi-dimensional data relationships  
- ⏱️ **Time-based Logic**: Block height calculations for rewards
- 🛡️ **Access Control**: Owner permissions and user validations
- 🔀 **State Management**: