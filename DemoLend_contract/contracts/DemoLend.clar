
;; title: DemoLend
;; version: 1.0.0
;; summary: A DeFi lending protocol with democratic governance
;; description: DemoLend allows users to lend and borrow STX with community-controlled parameters

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-LOAN-NOT-FOUND (err u103))
(define-constant ERR-LOAN-ALREADY-REPAID (err u104))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u105))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u106))
(define-constant ERR-ALREADY-VOTED (err u107))
(define-constant ERR-VOTING-ENDED (err u108))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u109))

;; Protocol constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant COLLATERAL-RATIO u150) ;; 150% collateral requirement
(define-constant VOTING-PERIOD u144) ;; ~1 day in blocks (assuming 10min blocks)

;; data vars
;;

;; Global protocol state
(define-data-var total-deposits uint u0)
(define-data-var total-borrowed uint u0)
(define-data-var base-interest-rate uint u500) ;; 5% (in basis points)
(define-data-var liquidation-threshold uint u120) ;; 120% (in basis points)
(define-data-var protocol-fee uint u50) ;; 0.5% (in basis points)

;; Governance state
(define-data-var proposal-counter uint u0)
(define-data-var min-proposal-threshold uint u100000000) ;; 1 STX minimum stake to propose

;; data maps
;;

;; User balances and positions
(define-map user-deposits principal uint)
(define-map user-borrowed principal uint)
(define-map user-collateral principal uint)
(define-map user-last-interaction principal uint) ;; block height of last interaction

;; Loan tracking
(define-map loans uint {
    borrower: principal,
    amount: uint,
    collateral: uint,
    interest-rate: uint,
    block-height: uint,
    repaid: bool
})
(define-data-var loan-counter uint u0)

;; Governance proposals
(define-map proposals uint {
    proposer: principal,
    title: (string-ascii 50),
    description: (string-ascii 200),
    parameter: (string-ascii 20),
    new-value: uint,
    votes-for: uint,
    votes-against: uint,
    end-block: uint,
    executed: bool
})

;; Voting records
(define-map votes {proposal-id: uint, voter: principal} bool)

;; User governance power (based on deposits + borrowed amounts)
(define-map governance-power principal uint)

;; public functions
;;

;; === LENDING FUNCTIONS ===

;; Deposit STX to earn interest
(define-public (deposit (amount uint))
    (let ((current-balance (default-to u0 (map-get? user-deposits tx-sender))))
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set user-deposits tx-sender (+ current-balance amount))
        (map-set user-last-interaction tx-sender block-height)
        (var-set total-deposits (+ (var-get total-deposits) amount))
        (update-governance-power tx-sender)
        (ok amount)
    )
)

;; Withdraw deposited STX plus interest
(define-public (withdraw (amount uint))
    (let (
        (current-balance (default-to u0 (map-get? user-deposits tx-sender)))
        (interest (calculate-deposit-interest tx-sender))
        (total-available (+ current-balance interest))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount total-available) ERR-INSUFFICIENT-BALANCE)
        (as-contract (try! (stx-transfer? amount tx-sender tx-sender)))
        (map-set user-deposits tx-sender (- total-available amount))
        (map-set user-last-interaction tx-sender block-height)
        (var-set total-deposits (- (var-get total-deposits) amount))
        (update-governance-power tx-sender)
        (ok amount)
    )
)

;; Borrow STX against collateral
(define-public (borrow (amount uint))
    (let (
        (user-collat (default-to u0 (map-get? user-collateral tx-sender)))
        (current-borrowed (default-to u0 (map-get? user-borrowed tx-sender)))
        (max-borrow (/ (* user-collat u100) COLLATERAL-RATIO))
        (new-total-borrowed (+ current-borrowed amount))
        (loan-id (+ (var-get loan-counter) u1))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= new-total-borrowed max-borrow) ERR-INSUFFICIENT-COLLATERAL)
        (asserts! (<= amount (var-get total-deposits)) ERR-INSUFFICIENT-BALANCE)
        
        ;; Transfer borrowed amount to user
        (as-contract (try! (stx-transfer? amount tx-sender tx-sender)))
        
        ;; Update user state
        (map-set user-borrowed tx-sender new-total-borrowed)
        (map-set user-last-interaction tx-sender block-height)
        (var-set total-borrowed (+ (var-get total-borrowed) amount))
        
        ;; Create loan record
        (map-set loans loan-id {
            borrower: tx-sender,
            amount: amount,
            collateral: user-collat,
            interest-rate: (var-get base-interest-rate),
            block-height: block-height,
            repaid: false
        })
        (var-set loan-counter loan-id)
        
        (update-governance-power tx-sender)
        (ok loan-id)
    )
)

;; Add collateral to enable borrowing
(define-public (add-collateral (amount uint))
    (let ((current-collateral (default-to u0 (map-get? user-collateral tx-sender))))
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set user-collateral tx-sender (+ current-collateral amount))
        (map-set user-last-interaction tx-sender block-height)
        (ok amount)
    )
)

;; Repay borrowed amount plus interest
(define-public (repay (loan-id uint))
    (let (
        (loan-data (unwrap! (map-get? loans loan-id) ERR-LOAN-NOT-FOUND))
        (borrower (get borrower loan-data))
        (loan-amount (get amount loan-data))
        (interest (calculate-loan-interest loan-id))
        (total-repayment (+ loan-amount interest))
    )
        (asserts! (is-eq tx-sender borrower) ERR-NOT-AUTHORIZED)
        (asserts! (not (get repaid loan-data)) ERR-LOAN-ALREADY-REPAID)
        
        ;; Transfer repayment to contract
        (try! (stx-transfer? total-repayment tx-sender (as-contract tx-sender)))
        
        ;; Update user borrowed amount
        (let ((current-borrowed (default-to u0 (map-get? user-borrowed tx-sender))))
            (map-set user-borrowed tx-sender (- current-borrowed loan-amount))
        )
        
        ;; Mark loan as repaid
        (map-set loans loan-id (merge loan-data {repaid: true}))
        (map-set user-last-interaction tx-sender block-height)
        (var-set total-borrowed (- (var-get total-borrowed) loan-amount))
        
        (update-governance-power tx-sender)
        (ok total-repayment)
    )
)

;; Remove collateral (only if not backing any loans)
(define-public (remove-collateral (amount uint))
    (let (
        (current-collateral (default-to u0 (map-get? user-collateral tx-sender)))
        (current-borrowed (default-to u0 (map-get? user-borrowed tx-sender)))
        (remaining-collateral (- current-collateral amount))
        (min-collateral (/ (* current-borrowed COLLATERAL-RATIO) u100))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount current-collateral) ERR-INSUFFICIENT-BALANCE)
        (asserts! (>= remaining-collateral min-collateral) ERR-INSUFFICIENT-COLLATERAL)
        
        (as-contract (try! (stx-transfer? amount tx-sender tx-sender)))
        (map-set user-collateral tx-sender remaining-collateral)
        (map-set user-last-interaction tx-sender block-height)
        (ok amount)
    )
)

;; === GOVERNANCE FUNCTIONS ===

;; Create a governance proposal
(define-public (create-proposal (title (string-ascii 50)) (description (string-ascii 200)) 
                               (parameter (string-ascii 20)) (new-value uint))
    (let (
        (proposer-power (default-to u0 (map-get? governance-power tx-sender)))
        (proposal-id (+ (var-get proposal-counter) u1))
    )
        (asserts! (>= proposer-power (var-get min-proposal-threshold)) ERR-NOT-AUTHORIZED)
        
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            parameter: parameter,
            new-value: new-value,
            votes-for: u0,
            votes-against: u0,
            end-block: (+ block-height VOTING-PERIOD),
            executed: false
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (support bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-power (default-to u0 (map-get? governance-power tx-sender)))
        (vote-key {proposal-id: proposal-id, voter: tx-sender})
    )
        (asserts! (< block-height (get end-block proposal)) ERR-VOTING-ENDED)
        (asserts! (is-none (map-get? votes vote-key)) ERR-ALREADY-VOTED)
        (asserts! (> voter-power u0) ERR-NOT-AUTHORIZED)
        
        ;; Record the vote
        (map-set votes vote-key support)
        
        ;; Update proposal vote counts
        (if support
            (map-set proposals proposal-id 
                (merge proposal {votes-for: (+ (get votes-for proposal) voter-power)}))
            (map-set proposals proposal-id 
                (merge proposal {votes-against: (+ (get votes-against proposal) voter-power)}))
        )
        (ok support)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
    )
        (asserts! (>= block-height (get end-block proposal)) ERR-VOTING-ENDED)
        (asserts! (not (get executed proposal)) ERR-PROPOSAL-NOT-FOUND)
        (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR-PROPOSAL-NOT-PASSED)
        
        ;; Execute the parameter change
        (try! (execute-parameter-change (get parameter proposal) (get new-value proposal)))
        
        ;; Mark as executed
        (map-set proposals proposal-id (merge proposal {executed: true}))
        (ok true)
    )
)

;; read only functions
;;

;; Get user deposit balance including interest
(define-read-only (get-user-balance (user principal))
    (let (
        (deposits (default-to u0 (map-get? user-deposits user)))
        (interest (calculate-deposit-interest user))
    )
        (ok (+ deposits interest))
    )
)

;; Get user borrowed amount including interest
(define-read-only (get-user-debt (user principal))
    (let (
        (borrowed (default-to u0 (map-get? user-borrowed user)))
        ;; For simplicity, return base borrowed amount
        ;; In production, would calculate accumulated interest
    )
        (ok borrowed)
    )
)

;; Get user collateral
(define-read-only (get-user-collateral (user principal))
    (ok (default-to u0 (map-get? user-collateral user)))
)

;; Get loan details
(define-read-only (get-loan (loan-id uint))
    (ok (map-get? loans loan-id))
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get governance power of a user
(define-read-only (get-governance-power (user principal))
    (ok (default-to u0 (map-get? governance-power user)))
)

;; Get protocol statistics
(define-read-only (get-protocol-stats)
    (ok {
        total-deposits: (var-get total-deposits),
        total-borrowed: (var-get total-borrowed),
        base-interest-rate: (var-get base-interest-rate),
        liquidation-threshold: (var-get liquidation-threshold),
        protocol-fee: (var-get protocol-fee)
    })
)

;; private functions
;;

;; Calculate deposit interest (simplified - in production would compound)
(define-private (calculate-deposit-interest (user principal))
    (let (
        (deposits (default-to u0 (map-get? user-deposits user)))
        (last-interaction (default-to block-height (map-get? user-last-interaction user)))
        (blocks-elapsed (- block-height last-interaction))
        (interest-rate (var-get base-interest-rate))
    )
        ;; Simple interest calculation: principal * rate * time / (365 * 144 * 10000)
        ;; Assuming 144 blocks per day, 365 days per year, rate in basis points
        (/ (* (* deposits interest-rate) blocks-elapsed) u525600000)
    )
)

;; Calculate loan interest
(define-private (calculate-loan-interest (loan-id uint))
    (match (map-get? loans loan-id)
        loan-data (let (
            (amount (get amount loan-data))
            (rate (get interest-rate loan-data))
            (blocks-elapsed (- block-height (get block-height loan-data)))
        )
            ;; Simple interest calculation
            (/ (* (* amount rate) blocks-elapsed) u525600000)
        )
        u0
    )
)

;; Update user's governance power based on deposits and borrowed amounts
(define-private (update-governance-power (user principal))
    (let (
        (deposits (default-to u0 (map-get? user-deposits user)))
        (borrowed (default-to u0 (map-get? user-borrowed user)))
        ;; Governance power = deposits + (borrowed * 0.5)
        (power (+ deposits (/ borrowed u2)))
    )
        (map-set governance-power user power)
        power
    )
)

;; Execute parameter changes from governance
(define-private (execute-parameter-change (parameter (string-ascii 20)) (new-value uint))
    (if (is-eq parameter "interest-rate")
        (begin (var-set base-interest-rate new-value) (ok true))
        (if (is-eq parameter "liquidation-threshold")
            (begin (var-set liquidation-threshold new-value) (ok true))
            (if (is-eq parameter "protocol-fee")
                (begin (var-set protocol-fee new-value) (ok true))
                (if (is-eq parameter "proposal-threshold")
                    (begin (var-set min-proposal-threshold new-value) (ok true))
                    ERR-NOT-AUTHORIZED
                )
            )
        )
    )
)
