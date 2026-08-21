# Private Voting on Aztec

A privacy-preserving voting application built on the **Aztec network** using **Aztec.nr**.

The application allows a voter to prove membership in an eligibility set using a Merkle proof, cast a vote through private execution, and prevent double-voting using an election-scoped nullifier.

This is a from-scratch architectural rebuild of an earlier EVM-based ZK voting application, built to understand how the same voting logic changes when **private execution and private state are first-class parts of the application platform**.

> **Status:** Fully working end-to-end on a local Aztec network.

---

## What This Project Demonstrates

The voting flow combines:

- Merkle-tree membership proofs
- Pedersen hashing
- Election-scoped nullifiers
- Private execution through Aztec's PXE
- Private-to-public execution
- Aztec's native nullifier tree
- Public tally updates triggered by private execution

The core flow is:

**Prove eligibility privately → cast the vote privately → prevent reuse → update the public tally.**

The voter's secret and Merkle path remain inside private execution.

---

## Architecture

The application separates the voting process into **private execution** and **public execution**.

### Private Execution

The `cast_vote` function executes privately through the caller's **Private eXecution Environment (PXE)**.

It:

1. Reconstructs the voter's Merkle leaf from their secret.
2. Verifies membership in the eligibility tree.
3. Derives an election-scoped nullifier.
4. Registers the nullifier with Aztec.
5. Enqueues a public tally update.

The secret key and Merkle path are not exposed as public contract state.

### Public Execution

The public portion of the transaction:

- Processes the enqueued tally update.
- Updates the public tally.
- Enforces the public side of the state transition.

This private → public flow is one of the main architectural differences explored in this project.

---

## EVM vs Aztec

This project rebuilds the same core voting idea from an earlier EVM-based ZK voting application.

| Component                | EVM Version                      | Aztec Version                  |
|--------------------------|----------------------------------|--------------------------------|
| Circuit                  | Noir                             | Aztec.nr                       |
| Proving system           | Barretenberg / UltraHonk         | Barretenberg / ClientIVC       |
| Private execution        | Manually orchestrated            | PXE                            |
| Proof verification       | Solidity verifier contract       | Aztec protocol                 |
| State model              | Public Ethereum storage          | Public + private execution     |
| Double-vote protection   | Solidity mapping + check         | Native nullifier tree          |
| Tally                    | Public Solidity storage          | `PublicMutable` state          |
| Execution model          | Public by default                | Private + public               |

The cryptographic building blocks are familiar.

The major difference is **where privacy lives in the application architecture**.

The EVM version adds ZK privacy to a transparent execution environment.

The Aztec version makes private execution part of the application itself.

---

## Voting Flow

```text
Voter
  |
  | Secret + Merkle path
  v
+-----------------------+
|         PXE           |
|   Private Execution   |
+-----------+-----------+
            |
       +----+----+
       |         |
       v         v
   Merkle     Nullifier
   Check      Derivation
       |         |
       +----+----+
            |
            v
       Private Vote
            |
            | Enqueue
            v
    Public Execution
            |
            v
       Public Tally

Contract DesignThe contract contains three main pieces of state and logic.Public Immutable StateThe following values are set during deployment:merkle_root
election_identifier

The Merkle root defines the voter eligibility set, while the election identifier scopes the nullifier to a particular election.Public TallyThe contract maintains a public tally for each candidate.The tally is updated through a public function triggered by the private voting flow.Private Vote FunctionThe private cast_vote function:Re-derives the voter leaf from their secret.
Performs a depth-20 Merkle tree traversal.
Verifies the resulting root.
Computes an election-scoped nullifier.
Registers the nullifier with Aztec.
Enqueues the public tally update.

A second vote using the same secret and election identifier produces the same nullifier and is rejected.Cryptographic PrimitivesPedersen HashPedersen hashing is used for:Voter leaf construction
Merkle tree nodes
Nullifier derivation

Merkle TreeThe application uses a depth-20 Merkle tree to represent the voter eligibility set.A voter can prove membership without revealing the underlying secret used to construct their leaf.Election-Scoped NullifierThe nullifier is derived from the voter's secret and the election identifier:text

nullifier = Hash(voter_secret, election_identifier)

This makes the nullifier specific to an election while keeping the underlying secret private.Once the nullifier has been consumed, it cannot be reused.Project Structuretext

voting/
├── voting_contract/
│   ├── src/
│   │   └── main.nr
│   └── Nargo.toml
│
├── voting_test/
│   ├── src/
│   │   └── lib.nr
│   └── Nargo.toml
│
├── Nargo.toml
└── target/

voting_contractContains the Aztec.nr voting contract.voting_testContains the test logic used to generate the Merkle test data.targetContains generated compilation artifacts.ToolchainTool
Version
Aztec CLI
5.2.0-nightly.20260815
aztec-wallet
5.2.0-nightly.20260815
aztec-nargo
5.2.0-nightly.20260815
Node.js
v24.12.0
Environment
WSL2 / Ubuntu

The project currently uses an Aztec nightly build because the tagged v5.1.0 release encountered a native snappy dependency issue during local-network startup.Because Aztec is under active development, reproducing this project requires matching the toolchain versions.Running LocallyPrerequisitesWSL2
Ubuntu
Node.js >= 24.12.0
nvm
Aztec CLI
Aztec wallet

Install the Aztec nightly toolchain:bash

VERSION=nightly bash -i <(curl -sL https://install.aztec.network)

1. Start the Local Networkbash

aztec start --local-network

Keep the process running.2. Import Test AccountsIn another terminal:bash

cd voting

aztec-wallet import-test-accounts \
  --node-url http://localhost:8080

The local network provides three test accounts:text

test0
test1
test2

test0 is used to pay transaction fees.3. Compilebash

aztec compile

4. Generate the Merkle Test DataThe contract requires a genuine Merkle root during deployment.Run:bash

aztec-nargo test --show-output

The current test setup uses:One voter
Voter secret: 222
Merkle index: 0
Zero-valued sibling path

The resulting root is used during deployment.5. Deploybash

aztec-wallet deploy target/voting_contract-Voting.json \
  --from accounts:test0 \
  --args <MERKLE_ROOT> <ELECTION_IDENTIFIER> \
  -a voting \
  --node-url http://localhost:8080

Replace <MERKLE_ROOT> with the generated root.6. Cast a Private Votebash

aztec-wallet send cast_vote \
  --from accounts:test0 \
  --contract-address contracts:voting \
  --args 222 "[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]" 0 <CANDIDATE_ID> \
  --node-url http://localhost:8080

7. Check the Tallybash

aztec-wallet simulate get_tally \
  --from accounts:test0 \
  --contract-address contracts:voting \
  --args <CANDIDATE_ID> \
  --node-url http://localhost:8080

The tally should reflect the private vote.Replay ProtectionA second vote using the same voter secret and election identifier should fail.The same inputs produce the same election-scoped nullifier.Once that nullifier has been consumed, Aztec's native nullifier mechanism prevents it from being reused.This removes the need for a Solidity-style manual nullifier mapping and replay check.Privacy ModelThe main question explored by this project is:Where is privacy actually enforced?EVM VersionNoir circuit provides the ZK proof.
Proof is submitted to a Solidity verifier.
Contract state is public.
Nullifier tracking is handled manually.
Execution follows Ethereum's public-by-default model.

Aztec VersionPrivate execution happens through the PXE.
The voter secret remains within private execution.
Merkle membership is verified inside the private function.
Nullifiers are handled by Aztec's protocol.
Public state is updated only where the application requires it.

This makes privacy an architectural property of the application, rather than simply a property of an individual ZK circuit.TestingThe current implementation demonstrates the complete flow:text

Eligible voter
      |
      v
Private Merkle membership verification
      |
      v
Election-scoped nullifier
      |
      v
Private vote execution
      |
      v
Public tally update
      |
      v
Replay attempt
      |
      v
Rejected by nullifier collision

Current Limitations:
This is an educational and experimental implementation.It has not been audited and should not be used for real elections or real funds.The current test tree is intentionally simple:One eligible voter
One Merkle leaf
Zero-valued sibling path

A production implementation would require:
A real voter commitment tree
Multiple eligible voters
Proper voter registration
Robust account and key management
Election lifecycle management
More comprehensive testing
Security auditing
Production deployment infrastructure

