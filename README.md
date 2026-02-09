
A blockchain-based membership management system that provides decentralized access control to gyms and fitness classes through NFT membership passes.

## Overview

This smart contract implements a token-gated fitness center ecosystem where gym members hold NFT membership passes that grant them access to various facilities and classes. The system supports multiple membership tiers, class bookings, check-ins, and membership transfers.

## Core Features

### Membership Pass NFTs
- Mint unique membership passes with different tier levels (Basic, Premium, Elite)
- Each pass contains metadata including tier, activation date, and expiration
- Passes are transferable between users
- Automatic expiration tracking and renewal capabilities

### Access Control
- Facility check-in system with timestamp logging
- Class booking mechanism with capacity limits
- Tier-based access restrictions for premium facilities
- Real-time membership status verification

### Administrative Functions
- Create and manage fitness facilities
- Schedule group fitness classes with capacity controls
- Set tier-specific pricing and benefits
- Revoke or suspend memberships when necessary
- Update facility information and class schedules

### Member Benefits
- View personal membership details and history
- Check available classes and facility access
- Track check-in history
- Transfer membership to another user
- Renew expired memberships

## Membership Tiers

**Basic Tier**
- Access to standard gym facilities during regular hours
- Basic equipment usage
- Limited class bookings per month

**Premium Tier**
- 24/7 facility access
- Unlimited class bookings
- Access to premium equipment zones
- Guest pass privileges

**Elite Tier**
- All Premium benefits
- Personal training session credits
- Exclusive access to VIP facilities
- Priority class booking
- Spa and recovery room access

## Technical Architecture

The contract uses Clarity's native NFT trait implementation and maintains several data maps:
- Membership passes with unique token IDs
- Facility registry with access requirements
- Class schedules with booking information
- Check-in logs for attendance tracking
- Tier configuration for membership levels

## Usage

### For Gym Owners
1. Deploy the contract and set up facilities
2. Create class schedules with appropriate capacity limits
3. Issue membership passes to new members
4. Monitor check-ins and manage access

### For Members
1. Purchase and mint a membership pass
2. Use token ID to check into facilities
3. Book classes based on tier privileges
4. Renew membership before expiration
5. Transfer membership if needed

## Security Considerations

- Only contract owner can create facilities and classes
- Members can only access facilities matching their tier level
- Check-in timestamps prevent duplicate entries within cooldown periods
- Class bookings are protected against overbooking
- Membership transfers require explicit authorization

## Development

Built with Clarinet for Stacks blockchain development.

### Setup
```bash
clarinet check
clarinet test
```

### Testing
Run the test suite to verify all contract functions work correctly.

## Contract Functions

See the inline documentation in the contract file for detailed function signatures and parameters.
