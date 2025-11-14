(define-constant ERR-UNAUTHORIZED (err u1))
(define-constant ERR-NOT-FOUND (err u2))
(define-constant ERR-ALREADY-RELEASED (err u3))
(define-constant ERR-TIME-LOCKED (err u4))
(define-constant ERR-INSUFFICIENT-BALANCE (err u5))
(define-constant ERR-INVALID-HEIR (err u6))
(define-constant ERR-ORACLE-NOT-VERIFIED (err u7))

(define-constant ERR-MILESTONE-NOT-UNLOCKED (err u9))
(define-constant ERR-INVALID-PERCENTAGE (err u10))
(define-constant ERR-MILESTONE-NOT-FOUND (err u11))
(define-constant ERR-ALREADY-CLAIMED (err u12))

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
    created-at: uint,
    last-heartbeat: uint,
    heartbeat-interval: uint,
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
    vault-data (or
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

(define-public (create-vault
    (heir principal)
    (unlock-height uint)
  )
  (let (
      (vault-id (var-get next-vault-id))
      (amount (stx-get-balance tx-sender))
    )
    (asserts! (> amount u0) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> unlock-height stacks-block-height) ERR-TIME-LOCKED)
    (asserts! (not (is-eq heir tx-sender)) ERR-INVALID-HEIR)

    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    (map-set vaults { vault-id: vault-id } {
      owner: tx-sender,
      heir: heir,
      balance: amount,
      unlock-height: unlock-height,
      oracle-verified: false,
      released: false,
      created-at: stacks-block-height,
      last-heartbeat: stacks-block-height,
      heartbeat-interval: u4320,
    })

    (match (get-owner-vaults tx-sender)
      existing-vaults (map-set vault-owners { owner: tx-sender } { vault-ids: (unwrap!
        (as-max-len? (append (get vault-ids existing-vaults) vault-id) u20)
        ERR-INSUFFICIENT-BALANCE
      ) }
      )
      (map-set vault-owners { owner: tx-sender } { vault-ids: (list vault-id) })
    )

    (var-set next-vault-id (+ vault-id u1))
    (ok vault-id)
  )
)

(define-public (oracle-verify-death (vault-id uint))
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (var-get oracle-principal)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)

    (map-set vaults { vault-id: vault-id }
      (merge vault-data { oracle-verified: true })
    )
    (ok true)
  )
)

(define-public (release-inheritance (vault-id uint))
  (let (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
      (caller tx-sender)
    )
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts!
      (or
        (is-eq caller (get heir vault-data))
        (is-eq caller (get owner vault-data))
      )
      ERR-UNAUTHORIZED
    )
    (asserts! (is-vault-unlocked vault-id) ERR-TIME-LOCKED)

    (try! (as-contract (stx-transfer? (get balance vault-data) tx-sender (get heir vault-data))))

    (map-set vaults { vault-id: vault-id }
      (merge vault-data {
        released: true,
        balance: u0,
      })
    )
    (ok (get balance vault-data))
  )
)

(define-public (emergency-withdraw (vault-id uint))
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (< stacks-block-height (get unlock-height vault-data))
      ERR-TIME-LOCKED
    )
    (asserts! (not (get oracle-verified vault-data)) ERR-ORACLE-NOT-VERIFIED)

    (try! (as-contract (stx-transfer? (get balance vault-data) tx-sender (get owner vault-data))))

    (map-set vaults { vault-id: vault-id }
      (merge vault-data {
        released: true,
        balance: u0,
      })
    )
    (ok (get balance vault-data))
  )
)

(define-public (update-heir
    (vault-id uint)
    (new-heir principal)
  )
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (not (is-eq new-heir tx-sender)) ERR-INVALID-HEIR)

    (map-set vaults { vault-id: vault-id } (merge vault-data { heir: new-heir }))
    (ok true)
  )
)

(define-public (extend-lock-time
    (vault-id uint)
    (new-unlock-height uint)
  )
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (> new-unlock-height (get unlock-height vault-data))
      ERR-TIME-LOCKED
    )

    (map-set vaults { vault-id: vault-id }
      (merge vault-data { unlock-height: new-unlock-height })
    )
    (ok true)
  )
)

(define-constant ERR-HEARTBEAT-STILL-ACTIVE (err u8))

(define-read-only (is-heartbeat-expired (vault-id uint))
  (match (get-vault vault-id)
    vault-data (>= (- stacks-block-height (get last-heartbeat vault-data))
      (get heartbeat-interval vault-data)
    )
    false
  )
)

(define-read-only (get-heartbeat-status (vault-id uint))
  (match (get-vault vault-id)
    vault-data (ok {
      last-heartbeat: (get last-heartbeat vault-data),
      interval: (get heartbeat-interval vault-data),
      blocks-since-heartbeat: (- stacks-block-height (get last-heartbeat vault-data)),
      is-expired: (>= (- stacks-block-height (get last-heartbeat vault-data))
        (get heartbeat-interval vault-data)
      ),
    })
    ERR-NOT-FOUND
  )
)

(define-public (owner-heartbeat (vault-id uint))
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)

    (map-set vaults { vault-id: vault-id }
      (merge vault-data { last-heartbeat: stacks-block-height })
    )
    (ok stacks-block-height)
  )
)

(define-public (update-heartbeat-interval
    (vault-id uint)
    (new-interval uint)
  )
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (> new-interval u0) ERR-TIME-LOCKED)

    (map-set vaults { vault-id: vault-id }
      (merge vault-data { heartbeat-interval: new-interval })
    )
    (ok true)
  )
)

(define-public (claim-via-heartbeat-expiry (vault-id uint))
  (let ((vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get heir vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (is-heartbeat-expired vault-id) ERR-HEARTBEAT-STILL-ACTIVE)

    (try! (as-contract (stx-transfer? (get balance vault-data) tx-sender (get heir vault-data))))

    (map-set vaults { vault-id: vault-id }
      (merge vault-data {
        released: true,
        balance: u0,
      })
    )
    (ok (get balance vault-data))
  )
)

(define-map vault-milestones
  { vault-id: uint, milestone-index: uint }
  {
    unlock-height: uint,
    percentage: uint,
    claimed: bool
  }
)

(define-map vault-milestone-count
  { vault-id: uint }
  { count: uint }
)

(define-read-only (get-milestone (vault-id uint) (milestone-index uint))
  (map-get? vault-milestones { vault-id: vault-id, milestone-index: milestone-index })
)

(define-read-only (get-milestone-count (vault-id uint))
  (default-to { count: u0 } (map-get? vault-milestone-count { vault-id: vault-id }))
)

(define-read-only (get-available-milestone-balance (vault-id uint))
  (let (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
      (total-balance (get balance vault-data))
    )
    (ok (fold check-milestone-availability 
      (list u0 u1 u2 u3 u4) 
      { vault-id: vault-id, total: u0, balance: total-balance }
    ))
  )
)

(define-private (check-milestone-availability 
    (index uint) 
    (state { vault-id: uint, total: uint, balance: uint })
  )
  (match (get-milestone (get vault-id state) index)
    milestone-data 
      (if (and 
            (>= stacks-block-height (get unlock-height milestone-data))
            (not (get claimed milestone-data)))
        { 
          vault-id: (get vault-id state), 
          total: (+ (get total state) (/ (* (get balance state) (get percentage milestone-data)) u100)),
          balance: (get balance state)
        }
        state
      )
    state
  )
)

(define-public (create-milestone (vault-id uint) (unlock-height uint) (percentage uint))
  (let (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
      (current-count (get count (get-milestone-count vault-id)))
    )
    (asserts! (is-eq tx-sender (get owner vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get released vault-data)) ERR-ALREADY-RELEASED)
    (asserts! (<= percentage u100) ERR-INVALID-PERCENTAGE)
    (asserts! (> unlock-height stacks-block-height) ERR-TIME-LOCKED)

    (map-set vault-milestones 
      { vault-id: vault-id, milestone-index: current-count }
      { unlock-height: unlock-height, percentage: percentage, claimed: false }
    )
    
    (map-set vault-milestone-count { vault-id: vault-id } { count: (+ current-count u1) })
    (ok current-count)
  )
)

(define-public (claim-milestone (vault-id uint) (milestone-index uint))
  (let (
      (vault-data (unwrap! (get-vault vault-id) ERR-NOT-FOUND))
      (milestone-data (unwrap! (get-milestone vault-id milestone-index) ERR-MILESTONE-NOT-FOUND))
      (claim-amount (/ (* (get balance vault-data) (get percentage milestone-data)) u100))
    )
    (asserts! (is-eq tx-sender (get heir vault-data)) ERR-UNAUTHORIZED)
    (asserts! (not (get claimed milestone-data)) ERR-ALREADY-CLAIMED)
    (asserts! (>= stacks-block-height (get unlock-height milestone-data)) ERR-MILESTONE-NOT-UNLOCKED)

    (try! (as-contract (stx-transfer? claim-amount tx-sender (get heir vault-data))))

    (map-set vault-milestones 
      { vault-id: vault-id, milestone-index: milestone-index }
      (merge milestone-data { claimed: true })
    )

    (map-set vaults { vault-id: vault-id }
      (merge vault-data { balance: (- (get balance vault-data) claim-amount) })
    )

    (ok claim-amount)
  )
)