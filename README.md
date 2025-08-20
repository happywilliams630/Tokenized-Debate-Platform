# 🏛️ Tokenized Debate Platform

A Stacks blockchain smart contract that rewards debaters with tokens for compelling arguments. Create debates, submit arguments, vote, and earn rewards! 💰

## ✨ Features

- 📝 **Create Debates**: Start new debates with titles, descriptions, and durations
- 💬 **Submit Arguments**: Contribute arguments supporting different positions
- 🗳️ **Vote on Arguments**: Community votes determine argument quality
- 🎁 **Earn Rewards**: Get tokens based on argument votes
- ⏰ **Time-Limited**: Debates have configurable durations
- 🏆 **Fair System**: Prevent self-voting and reward manipulation

## 🚀 Quick Start

### Deploy Contract
```bash
clarinet deploy
```

### Create a Debate
```bash
(contract-call? .tokenized-debate create-debate "Climate Change Solutions" "Discuss effective approaches to combat climate change" u1000)
```

### Submit an Argument
```bash
(contract-call? .tokenized-debate submit-argument u1 "Renewable energy is the most viable solution for reducing carbon emissions" "pro")
```

### Vote on Arguments
```bash
(contract-call? .tokenized-debate vote-on-argument u1 true)
```

### Claim Rewards
```bash
(contract-call? .tokenized-debate claim-reward u1)
```

## 🔧 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `create-debate` | Create a new debate | `title`, `description`, `duration` |
| `submit-argument` | Submit an argument to a debate | `debate-id`, `content`, `position` |
| `vote-on-argument` | Vote for/against an argument | `argument-id`, `support` |
| `finalize-debate` | Finalize expired debate | `debate-id` |
| `claim-reward` | Claim tokens for good arguments | `argument-id` |
| `set-base-reward` | Set base reward amount (owner only) | `new-reward` |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-debate` | Get debate details | Debate info |
| `get-argument` | Get argument details | Argument info |
| `get-user-balance` | Get user token balance | Token amount |
| `get-vote` | Get user's vote on argument | Vote details |
| `is-participant` | Check if user participated | Boolean |
| `get-base-reward` | Get current base reward | Reward amount |
| `get-debate-count` | Get total debate count | Number |
| `get-argument-count` | Get total argument count | Number |

## 💡 How It Works

1. **Debate Creation**: Users create debates with topics and time limits
2. **Argument Submission**: Participants submit arguments with positions (pro/against/neutral)
3. **Community Voting**: Other users vote on argument quality
4. **Automatic Finalization**: Debates auto-finalize after expiration
5. **Reward Distribution**: Authors claim tokens based on net positive votes

## 🎯 Reward System

- Base reward: 100 tokens per positive vote
- Net votes = Votes For - Votes Against
- Reward = Base Reward × Net Positive Votes
- Only positive net votes earn rewards
- Rewards claimed after debate finalization

## 🛡️ Security Features

- Authors cannot vote on their own arguments
- Votes only accepted during active debates
- Rewards can only be claimed once
- Time-based debate expiration
- Owner-only administrative functions

## 📊 Example Usage

```clarity
;; Create a debate lasting 1000 blocks
(contract-call? .tokenized-debate create-debate 
  "Best Programming Language" 
  "Discuss which programming language is most effective" 
  u1000)

;; Submit argument supporting Rust
(contract-call? .tokenized-debate submit-argument 
  u1 
  "Rust provides memory safety without garbage collection" 
  "pro")

;; Vote in favor of the argument
(contract-call? .tokenized-debate vote-on-argument u1 true)

;; Check your balance
(contract-call? .tokenized-debate get-user-balance tx-sender)
```

## 🧪 Testing

Run tests with Clarinet:

```bash
clarinet test
```

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

MIT License - See LICENSE file for details

---

*Built with ❤️ on Stacks blockchain*
