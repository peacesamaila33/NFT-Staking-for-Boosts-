# NFT Staking for Boosts - Agent Guidelines

## Build/Test Commands
- `npm test` - Run all tests
- `npm run test:report` - Run tests with coverage and costs
- `npm run test:watch` - Watch mode for tests
- `clarinet check` - Static analysis of Clarity contracts
- `clarinet console` - Interactive REPL for testing

## Architecture
- **Stacks blockchain project** using Clarity v3 (epoch 3.1)
- Single contract: `contracts/nft-staking-for-boosts.clar` - NFT staking with boost multipliers
- Test suite: `tests/nft-staking-for-boosts.test.ts` using Vitest + Clarinet SDK
- Uses Clarinet for development and simnet for testing

## Code Style - Clarity Contracts
- Constants: ALL_CAPS with ERR_ prefix for errors (e.g., `ERR_NOT_AUTHORIZED`)
- Functions: kebab-case (e.g., `get-boost-multiplier`)
- Variables: kebab-case with descriptive names
- Error handling: Use (err u101) format with unique error codes
- Maps: Use descriptive keys and structured values

## Code Style - TypeScript Tests
- Import structure: vitest testing framework, clarinet-sdk utilities
- Use `simnet.getAccounts()` for test accounts
- Test structure: describe blocks with descriptive names
- Assertions: Use custom Clarity matchers like `.toBeUint()`
