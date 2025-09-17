(define-constant ERR-UNAUTHORIZED (err u1))
(define-constant ERR-NOT-FOUND (err u2))
(define-constant ERR-ALREADY-RELEASED (err u3))
(define-constant ERR-TIME-LOCKED (err u4))
(define-constant ERR-INSUFFICIENT-BALANCE (err u5))
(define-constant ERR-INVALID-HEIR (err u6))
(define-constant ERR-ORACLE-NOT-VERIFIED (err u7))

(define-data-var next-vault-id uint u0)
(define-data-var oracle-principal principal tx-sender)

(define-map vaults
  { vault-id: uint }
  {
    owner: principal,
    heir: principal,
    balance: uint,
    unlock-height: uint,
    oracle-verified: bool,
    released: bool,
    created-at: uint
  }
)

(define-map vault-owners
  { owner: principal }
  { vault-ids: (list 20 uint) }
)

(define-read-only (get-vault (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

(define-read-only (get-owner-vaults (owner principal))
  (map-get? vault-owners { owner: owner })
)

(define-read-only (get-oracle)
  (var-get oracle-principal)
)

(define-read-only (get-current-height)
  stacks-block-height
)

(define-read-only (is-vault-unlocked (vault-id uint))
  (match (get-vault vault-id)
    vault-data
      (or 
        (>= stacks-block-height (get unlock-height vault-data))
        (get oracle-verified vault-data)
      )
    false
  )
)

(define-public (set-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-principal)) ERR-UNAUTHORIZED)
    (ok (var-set oracle-principal new-oracle))
  )
)

(define-public (create-vault (heir principal) (unlock-height uint))
  (let
    (
      (vault-id (var-get next-vault-id))
      (amount (stx-get-balance tx-sender))
    )
    (asserts! (> amount u0) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> unlock-height stacks-block-height) ERR-TIME-LOCKED)
    (asserts! (not (is-eq heir tx-sender)) ERR-INVALID-HEIR)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set vaults
      { vault-id: vault-id }
      {
        owner: tx-sender,
        heir: heir,
        balance: amount,
        unlock-height: unlock-height,
        oracle-verified: false,
        released: false,
        created-at: stacks-block-height
      }
    )
    
    (match (get-owner-vaults tx-sender)
      existing-vaults
        (map-set vault-owners
          { owner: tx-sender }
          { vault-ids: (unwrap! (as-max-len? (append (get vault-ids existing-vaults) vault-id) u20) ERR-INSUFFICIENT-BALANCE) }
        )
      (map-set vault-owners
        { owner: tx-sender }
        { vault-ids: (list vault-id) }
      )
    )
    
    (var-set next-vault-id (+ vault-id u1))
    (ok vault-id)
  )
)

(define-public (oracle-verify-death (vault-id uint))
  (let
    (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get oracle-principal)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { oracle-verified: true })
    )
    (ok true)
  )
)

(define-public (release-inheritance (vault-id uint))
  (let
    (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
      (caller tx-sender)
    )
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (or
      (is-eq caller (get heir vault-data))
      (is-eq caller (get owner vault-data))
    ) ERR-UNAUTHORIZED)
    (asserts! (is-vault-unlocked vault-id) ERR-TIME-LOCKED)
    
    (try! (as-contract (stx-transfer? (get balance vault-data) tx-sender (get heir vault-data))))
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { released: true, balance: u0 })
    )
    (ok (get balance vault-data))
  )
)

(define-public (emergency-withdraw (vault-id uint))
  (let
    (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (< stacks-block-height (get unlock-height vault-data)) ERR-TIME-LOCKED)
    (asserts! (not (get oracle-verified vault-data)) ERR-ORACLE-NOT-VERIFIED)
    
    (try! (as-contract (stx-transfer? (get balance vault-data) tx-sender (get owner vault-data))))
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { released: true, balance: u0 })
    )
    (ok (get balance vault-data))
  )
)

(define-public (update-heir (vault-id uint) (new-heir principal))
  (let
    (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (not (is-eq new-heir tx-sender)) ERR-INVALID-HEIR)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { heir: new-heir })
    )
    (ok true)
  )
)

(define-public (extend-lock-time (vault-id uint) (new-unlock-height uint))
  (let
    (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (> new-unlock-height (get unlock-height vault-data)) ERR-TIME-LOCKED)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { unlock-height: new-unlock-height })
    )
    (ok true)
  )
)
