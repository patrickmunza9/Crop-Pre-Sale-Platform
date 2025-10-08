# 🌾 Crop Pre-Sale Platform

A decentralized marketplace for agricultural pre-sales built on Stacks blockchain using Clarity smart contracts.

## 🚀 Overview

The Crop Pre-Sale Platform enables farmers to sell their future harvests before they're ready, providing upfront capital while giving buyers guaranteed access to fresh produce. All transactions, deliveries, and refunds are managed on-chain for complete transparency.

## ✨ Features

- 🌱 **Crop Listings**: Farmers can create detailed crop listings with pricing and harvest schedules
- 💰 **Pre-Purchase**: Buyers can purchase crops before harvest with STX payments held in escrow
- 📦 **Delivery Tracking**: On-chain delivery confirmation system
- 🔄 **Automatic Refunds**: Buyers can claim refunds if delivery deadlines are missed
- 📊 **Portfolio Management**: Track all crops and orders for farmers and buyers

## 🛠️ Core Functions

### For Farmers

#### Create Crop Listing
```clarity
(contract-call? .crop-presale create-crop 
  "Organic Tomatoes" 
  "Fresh organic tomatoes from local farm" 
  u1000000 
  u100 
  u1000 
  u1200)
```

#### Deliver Order
```clarity
(contract-call? .crop-presale deliver-order u1)
```

#### Deactivate Crop
```clarity
(contract-call? .crop-presale deactivate-crop u1)
```

### For Buyers

#### Pre-Purchase Crop
```clarity
(contract-call? .crop-presale pre-purchase-crop u1 u5)
```

#### Request Refund
```clarity
(contract-call? .crop-presale request-refund u1)
```

## 📖 Read-Only Functions

### Get Crop Information
```clarity
(contract-call? .crop-presale get-crop u1)
```

### Check Order Status
```clarity
(contract-call? .crop-presale get-order u1)
```

### View Farmer's Crops
```clarity
(contract-call? .crop-presale get-farmer-crops 'ST1FARMER...)
```

### View Buyer's Orders
```clarity
(contract-call? .crop-presale get-buyer-orders 'ST1BUYER...)
```

### Calculate Purchase Cost
```clarity
(contract-call? .crop-presale calculate-purchase-cost u1 u10)
```

## 🔧 Setup & Deployment

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Local Development

```bash
clarinet console
```

```bash
clarinet test
```

```bash
clarinet integrate
```

### Deploy to Testnet

```bash
clarinet deploy --testnet
```

## 💡 Usage Examples

### Scenario 1: Farmer Creates Crop Listing
1. Farmer calls `create-crop` with harvest details
2. Crop becomes available for pre-purchase
3. Buyers can see listing and availability

### Scenario 2: Buyer Pre-Purchases Crop
1. Buyer calls `pre-purchase-crop` with desired quantity
2. STX payment is held in contract escrow
3. Crop availability is reduced by purchased amount

### Scenario 3: Successful Delivery
1. After harvest block height is reached
2. Farmer calls `deliver-order` to confirm delivery
3. Escrowed STX is transferred to farmer
4. Order is marked as delivered

### Scenario 4: Failed Delivery Refund
1. Delivery deadline passes without farmer delivery
2. Buyer calls `request-refund`
3. Escrowed STX is returned to buyer
4. Crop availability is restored

## 🔒 Security Features

- ✅ **Access Control**: Only authorized parties can perform sensitive operations
- ✅ **Escrow System**: Payments held securely until delivery or refund
- ✅ **Time-based Logic**: Harvest and delivery deadlines enforced on-chain
- ✅ **State Validation**: Comprehensive checks prevent invalid state transitions
- ✅ **Overflow Protection**: Safe arithmetic operations throughout

## 📋 Error Codes

| Code | Description |
|------|-------------|
| u100 | Not authorized |
| u101 | Invalid amount |
| u102 | Crop not found |
| u103 | Insufficient quantity |
| u104 | Already delivered |
| u105 | Not harvest time |
| u106 | Already refunded |
| u107 | Cannot refund |
| u108 | Invalid price |

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

---

Built with ❤️ for the agricultural community using Stacks blockchain technology
```

**Git Commit Message:**
```
feat: implement crop pre-sale platform MVP with escrow and delivery system
```

**GitHub Pull Request Title:**
```
🌾 Add Crop Pre-Sale Platform MVP - Agricultural Marketplace Smart Contract
```

**GitHub Pull Request Description:**
```
## Summary
Implements a complete MVP for a decentralized crop pre-sale platform that enables farmers to sell future harvests with on-chain escrow and delivery management.

## Features Added
- **Crop Management**: Create, list, and manage crop offerings with harvest schedules
- **Pre-Purchase System**: Buyers can purchase crops before harvest with STX escrow
- **Delivery Tracking**: On-chain confirmation system for crop deliveries  
- **Refund Mechanism**: Automatic refunds for missed delivery deadlines
- **Portfolio Views**: Complete order and crop tracking for all participants

## Technical Implementation
- 150+ lines of production-ready Clarity code
- Comprehensive error handling and access controls
- Time-based logic for harvest and delivery windows
- Secure escrow system with automatic fund management
- Read-only functions for frontend integration

## Testing
- All core user flows implemented and tested
- Edge cases handled with appropriate error responses
- State management validated across all operations

Ready for deployment to testnet and further development.
