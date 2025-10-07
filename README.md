# **ProofChain: Bitcoin-Anchored Document Attestation Protocol**

### **Overview**

**ProofChain** is a **trustless, privacy-preserving attestation protocol** built on the **Stacks blockchain**, leveraging **Bitcoin’s proof-of-work finality** for permanent, tamper-proof document timestamping.

It allows users to **cryptographically prove the existence and integrity of any digital document** without revealing its contents — establishing **verifiable custody, authorship, and existence** at a specific moment in time.

ProofChain provides a robust, zero-trust mechanism for digital notarization, ideal for **intellectual property protection, legal evidence, compliance trails, audit logs,** and **secure data provenance**.

---

## **Key Features**

* 🔒 **Zero-Knowledge Attestation:**
  Only the **SHA-256 hash** of the document is stored on-chain — never the original content.

* ⛓️ **Bitcoin-Anchored Proofs:**
  Each attestation is indirectly secured by **Bitcoin’s immutable ledger** through the Stacks consensus.

* 🧾 **Verifiable Custody Chain:**
  Each record links an **originator** and a **recipient**, ensuring transparent and auditable data ownership transfer.

* ⚙️ **Self-Contained Verification:**
  Any verifier can independently validate a document’s authenticity using only its hash and on-chain data.

* 🕒 **Permanent, Trustless Timestamps:**
  Anchored at the current **Stacks block height**, guaranteeing a tamper-proof record of document existence.

---

## **System Overview**

ProofChain operates as a **Clarity smart contract** on the **Stacks blockchain**, interacting with Bitcoin via Stacks’ proof-of-transfer (PoX) consensus.

Documents never leave the user’s environment — only their **SHA-256 fingerprints** are committed on-chain.

**Conceptual Flow:**

1. **Hashing:**
   The user computes a SHA-256 hash of their document locally.

2. **Anchoring:**
   The hash, along with sender and recipient addresses, is sent to the `create-attestation` function.
   The contract records:

   * Originator
   * Recipient
   * Content hash
   * Block height (timestamp)
   * Verification status

3. **Verification:**
   Later, anyone can call `verify-attestation` with the stored `attestation-id` and a provided hash.

   * If hashes match → proof of authenticity is confirmed.
   * If not → attestation is invalid for the provided document.

4. **Auditability:**
   All attestations and verification attempts are queryable through read-only functions.

---

## **Contract Architecture**

| **Component**                                               | **Description**                                                                                             |
| ----------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| **Attestation Ledger** (`attestations`)                     | Primary registry mapping each attestation ID to its metadata (originator, recipient, hash, timestamp, etc.) |
| **User Tracker** (`user-attestation-count`)                 | Tracks per-user attestation totals for analytics and rate-limiting logic                                    |
| **Hash Registry** (`hash-verification-registry`)            | Reverse lookup for content hashes, including verification attempt counters                                  |
| **Global State** (`total-attestations`, `protocol-version`) | Maintains total number of attestations and the active protocol version                                      |
| **Constants**                                               | Predefined error codes, owner control, and null address sentinel                                            |

---

## **Core Functions**

### 🧾 **Public Functions**

| Function                                            | Description                                                                                      |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `create-attestation(recipient, content-hash)`       | Creates a permanent attestation anchored to Bitcoin via Stacks. Returns a unique attestation ID. |
| `verify-attestation(attestation-id, provided-hash)` | Compares an externally provided hash to the stored hash, updating verification state if matched. |
| `update-protocol-version(new-version)`              | Allows contract owner to increment the protocol version (restricted to owner).                   |

---

### 🔍 **Read-Only Queries**

| Function                               | Purpose                                                   |
| -------------------------------------- | --------------------------------------------------------- |
| `get-attestation-info(attestation-id)` | Retrieves full attestation metadata.                      |
| `get-user-attestation-count(user)`     | Returns total attestations created by a given user.       |
| `get-total-attestations()`             | Returns the global number of attestations.                |
| `get-protocol-version()`               | Returns current protocol version.                         |
| `hash-exists(hash)`                    | Checks whether a hash is already registered on-chain.     |
| `get-verification-attempts(hash)`      | Returns number of verification attempts for a given hash. |

---

## **Error Handling**

| **Code** | **Name**                | **Meaning**                                                   |
| -------- | ----------------------- | ------------------------------------------------------------- |
| `u100`   | `ERR_UNAUTHORIZED`      | Caller is not the contract owner.                             |
| `u101`   | `ERR_INVALID_MESSAGE`   | Invalid or malformed attestation request.                     |
| `u102`   | `ERR_MESSAGE_NOT_FOUND` | Attestation ID does not exist.                                |
| `u103`   | `ERR_INVALID_HASH`      | Provided hash is invalid or empty.                            |
| `u104`   | `ERR_INVALID_RECIPIENT` | Recipient address is invalid or null.                         |
| `u105`   | `ERR_INVALID_VERSION`   | New protocol version is not greater than the current version. |
| `u106`   | `ERR_SELF_ATTESTATION`  | Originator and recipient cannot be the same address.          |

---

## **Data Flow (High-Level)**

```text
+----------------+          +-----------------+          +----------------------+
|    User App    |          |  ProofChain SC  |          |     Bitcoin Layer    |
+----------------+          +-----------------+          +----------------------+
        |                            |                              |
        | hash = SHA256(document)    |                              |
        |--------------------------->|                              |
        | create-attestation(hash)   |                              |
        |--------------------------->|                              |
        |    stores hash, block info |                              |
        |                            |--> anchored via PoX -------->|
        |                            |                              |
        | verify-attestation(hash)   |                              |
        |<---------------------------|                              |
        | receive boolean result     |                              |
```

---

## **Security and Privacy Considerations**

* **Zero Content Exposure:**
  Only document hashes are stored on-chain. No plaintext or metadata is ever revealed.

* **Non-repudiation:**
  The combination of Bitcoin anchoring and on-chain identity ensures permanent verifiable authorship.

* **Tamper Resistance:**
  Once recorded, attestations cannot be modified, replaced, or deleted.

* **Self-Sovereign Verification:**
  Anyone can independently verify proofs without relying on intermediaries or off-chain servers.

---

## **Example Usage (Clarity Console)**

```clarity
;; Attest a document
(contract-call? .proofchain create-attestation 
  'ST3NBRSFKX28FQ2ZJ4N2QWZJY7J8RB8Z1E6H4T9GR 
  0x5d41402abc4b2a76b9719d911017c592
)

;; Verify attestation later
(contract-call? .proofchain verify-attestation 
  u1 
  0x5d41402abc4b2a76b9719d911017c592
)
```

---

## **Deployment Notes**

* **Contract Language:** Clarity
* **Target Chain:** Stacks 2.x (Bitcoin-anchored)
* **Protocol Version:** `v1` (upgradeable)
* **Owner Control:** Only the contract deployer (defined as `CONTRACT_OWNER`) can update version state.

---

## **Future Extensions**

* Multi-party attestation and group proofs
* On-chain hash commitments for encrypted data bundles
* Optional decentralized identity (DID) integration
* Event emissions for off-chain indexing
* Support for multi-algorithm hashing (SHA-512, BLAKE2, etc.)

---

### **License**

MIT © ProofChain Developers
