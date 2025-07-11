# 🎯 NFT Staking for Boosts

> A Stacks blockchain smart contract that allows users to stake NFTs and earn rewards with boost multipliers! 🚀

## 📖 Overview

This smart contract implements an NFT staking system where users can:
- 🔒 **Stake NFTs** to earn reward tokens
- ⚡ **Boost multipliers** based on NFT rarity/type  
- 💰 **Claim rewards** accumulated over time
- 🎮 **Unstake** to retrieve NFTs and final rewards

## ✨ Key Features

- 🏆 **Boost System**: Different NFTs provide different reward multipliers
- ⏰ **Time-based Rewards**: Earn more the longer you stake
- 👥 **Multi-user Support**: Track individual user stakes and rewards
- 🛡️ **Admin Controls**: Pause/unpause contract and set reward rates
- 📊 **Analytics**: View staking statistics and pending rewards

## 🎮 How to Use

### For Users

#### 1. 🔒 Stake an NFT
```clarity
(contract-call? .nft-staking-for-boosts stake-nft u1)
```

#### 2. 💰 Claim Rewards
```clarity
(contract-call? .nft-staking-for-boosts claim-rewards u1)
```

#### 3. 🔓 Unstake NFT
```clarity
(contract-call? .nft-staking-for-boosts unstake-nft u1)
```

#### 4. 📊 Check Pending Rewards
```clarity
(contract-call? .nft-staking-for-boosts get-pending-rewards u1 'SP1EXAMPLE...)
```

### For Admins

#### 1. 🎯 Set Boost Rate for NFT
```clarity
(contract-call? .nft-staking-for-boosts set-boost-rate u1 u150)
```

#### 2. 🎨 Mint NFT
```clarity
(contract-call? .nft-staking-for-boosts mint-nft u1 'SP1EXAMPLE...)
```

#### 3. ⚙️ Set Base Reward Rate
```clarity
(contract-call? .nft-staking-for-boosts set-base-reward-rate u20)
```

## 🏗️ Contract Architecture

### 📊 Data Structures

- **`staked-nfts`**: Maps staked NFT info (owner, rewards, timestamps)
- **`user-stakes`**: Tracks user staking statistics  
- **`nft-boost-rates`**: Defines boost multipliers per NFT
- **`nft-owners`**: Maps NFT ownership

### 🎯 Core Functions

| Function | Purpose | Access |
|----------|---------|--------|
| `stake-nft` | Stake an NFT for rewards | 👤 Users |
| `unstake-nft` | Unstake NFT + claim rewards | 👤 Users |
| `claim-rewards` | Claim accumulated rewards | 👤 Users |
| `set-boost-rate` | Set NFT boost multiplier | 👑 Admin |
| `mint-nft` | Create new NFT | 👑 Admin |

## 🧮 Reward Calculation

```
rewards = (blocks_staked × base_reward_rate × boost_multiplier) ÷ 100
```

- **Base Rate**: Set by admin (default: 10 tokens per block)
- **Boost Multiplier**: Per-NFT multiplier (default: 100 = 1x)
- **Time Factor**: More blocks = more rewards

## 🔐 Security Features

- ✅ **Owner verification** before staking/unstaking
- ✅ **Duplicate staking prevention** 
- ✅ **Admin-only functions** protected
- ✅ **Contract pause** mechanism
- ✅ **Input validation** on all parameters

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js for testing

### 1. 📁 Clone & Setup
```bash
git clone <your-repo>
cd nft-staking-for-boosts
npm install
```

### 2. 🧪 Run Tests  
```bash
npm test
```

### 3. 🔍 Check Contract
```bash
clarinet check
```

### 4. 🎮 Interactive Testing
```bash
clarinet console
```

## 📈 Example Scenario

1. 👨‍💼 **Admin** mints NFT #1 for Alice
2. 👑 **Admin** sets NFT #1 boost rate to 150 (1.5x multiplier)
3. 👩 **Alice** stakes NFT #1 
4. ⏰ **Time passes** (100 blocks)
5. 📊 **Rewards**: 100 blocks × 10 base rate × 150 boost ÷ 100 = **1,500 tokens**
6. 💰 **Alice** claims 1,500 boost tokens!

## 🎯 Token Economics

- 🪙 **Reward Token**: `boost-token` (fungible token)
- 📈 **Inflation**: New tokens minted as rewards
- ⚡ **Boost System**: Encourages holding rare/valuable NFTs
- 📊 **Tracking**: Total rewards distributed tracked

## 🛠️ Development

### Project Structure
```
📁 contracts/
  └── nft-staking-for-boosts.clar
📁 tests/  
  └── nft-staking-for-boosts.test.ts
📄 Clarinet.toml
📄 package.json
```

### Contract Stats
- **Lines of Code**: 200+
- **Functions**: 15 public + 8 read-only
- **Maps**: 4 data structures
- **Error Codes**: 10 comprehensive errors

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Add tests for new features  
4. Ensure all tests pass
5. Submit pull request

## 📄 License

MIT License - build amazing things! 🚀

---

*Built with ❤️ for the Stacks ecosystem*
