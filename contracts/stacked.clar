;; yield-token.clar
(impl-trait .sip-010-trait-ft-standard.sip-010-trait)
(use-trait ft-trait .sip-010-trait-ft-standard.sip-010-trait)

(define-constant ERR_NOT_AUTHORIZED u100)
(define-constant ERR_PAUSED u101)
(define-constant ERR_DEPOSITS_CLOSED u102)
(define-constant ERR_ZERO_AMOUNT u103)
(define-constant ERR_CAP_REACHED u104)
(define-constant ERR_CLAIMS_NOT_OPEN u105)
(define-constant ERR_SBTC_NOT_SET u106)
(define-constant ERR_REWARD_NOT_SET u107)
(define-constant ERR_SUPPLY_SNAPSHOT u108)
(define-constant ERR_NO_REWARD u109)
(define-constant ERR_ALREADY_CLOSED u110)
(define-constant ERR_REWARD_LOCKED u111)
(define-constant ERR_DEPOSITS_OPEN u112)

(define-constant TOKEN_NAME "Yield BTC Cycle 50")
(define-constant TOKEN_SYMBOL "yBTC50")
(define-constant TOKEN_DECIMALS u6)

(define-fungible-token yield-btc-cycle-50)

(define-data-var contract-owner principal tx-sender)
(define-data-var pool-operator (optional principal) none)
(define-data-var paused bool false)
(define-data-var deposits-closed bool false)
(define-data-var deposit-cap (optional uint) none)
(define-data-var total-deposited uint u0)
(define-data-var supply-snapshot (optional uint) none)
(define-data-var reward-pool (optional uint) none)
(define-data-var total-claimed uint u0)
(define-data-var sbtc-token (optional principal) none)
(define-data-var claim-open-burn-height (optional uint) none)

(define-private (is-owner (sender principal))
    (is-eq sender (var-get contract-owner))
)

(define-private (get-contract-principal)
    (as-contract tx-sender)
)

(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (var-set contract-owner new-owner)
        (print {event: "transfer-ownership", new_owner: new-owner})
        (ok true)
    )
)

(define-public (set-pool-operator (operator principal))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (var-set pool-operator (some operator))
        (print {event: "set-pool-operator", operator: operator})
        (ok true)
    )
)

(define-public (set-paused (state bool))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (var-set paused state)
        (print {event: "set-paused", state: state})
        (ok true)
    )
)

(define-public (set-deposit-cap (cap (optional uint)))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (var-set deposit-cap cap)
        (print {event: "set-deposit-cap", cap: cap})
        (ok true)
    )
)

(define-public (set-sbtc-token (token-contract <ft-trait>))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (var-set sbtc-token (some (contract-of token-contract)))
        (print {event: "set-sbtc-token"})
        (ok true)
    )
)

(define-public (close-deposits)
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (not (var-get deposits-closed)) (err ERR_ALREADY_CLOSED))
        (var-set deposits-closed true)
        (var-set supply-snapshot (some (ft-get-supply yield-btc-cycle-50)))
        (print {event: "close-deposits", total: (var-get total-deposited)})
        (ok true)
    )
)

(define-public (set-reward-pool (amount uint))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (var-get deposits-closed) (err ERR_DEPOSITS_OPEN))
        (asserts! (is-eq (var-get total-claimed) u0) (err ERR_REWARD_LOCKED))
        (asserts! (> amount u0) (err ERR_ZERO_AMOUNT))
        (var-set reward-pool (some amount))
        (print {event: "set-reward-pool", amount: amount})
        (ok true)
    )
)

(define-public (set-claim-open-height (burn-height uint))
    (begin
        (asserts! (is-owner tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (var-get deposits-closed) (err ERR_DEPOSITS_OPEN))
        (var-set claim-open-burn-height (some burn-height))
        (print {event: "set-claim-open-height", burn_height: burn-height})
        (ok true)
    )
)

(define-public (tokenize-yield (amount-stx uint))
    ;; User delegates STX to this contract's pool
    ;; Contract mints 1:1 yield-token representing the BTC reward right
    (begin
        (asserts! (not (var-get paused)) (err ERR_PAUSED))
        (asserts! (not (var-get deposits-closed)) (err ERR_DEPOSITS_CLOSED))
        (asserts! (> amount-stx u0) (err ERR_ZERO_AMOUNT))
        (match (var-get deposit-cap)
            cap (asserts! (<= (+ (var-get total-deposited) amount-stx) cap) (err ERR_CAP_REACHED))
            true
        )
        (try! (stx-transfer? amount-stx tx-sender (get-contract-principal)))
        (try! (ft-mint? yield-btc-cycle-50 amount-stx tx-sender))
        (var-set total-deposited (+ (var-get total-deposited) amount-stx))
        (print {event: "tokenize-yield", amount: amount-stx, sender: tx-sender})
        (ok true)
    )
)

(define-private (payout-for (token-amount uint) (reward uint) (supply uint))
    (/ (* token-amount reward) supply)
)

(define-public (claim-rewards (token-amount uint) (token-contract <ft-trait>))
    ;; After cycle 50, user burns token to claim the earned BTC (sBTC)
    (let (
        (supply (unwrap! (var-get supply-snapshot) (err ERR_SUPPLY_SNAPSHOT)))
        (reward (unwrap! (var-get reward-pool) (err ERR_REWARD_NOT_SET)))
        (unlock-height (unwrap! (var-get claim-open-burn-height) (err ERR_CLAIMS_NOT_OPEN)))
        (recipient tx-sender)
        (expected-token (unwrap! (var-get sbtc-token) (err ERR_SBTC_NOT_SET)))
    )
        (begin
            (asserts! (is-eq expected-token (contract-of token-contract)) (err ERR_SBTC_NOT_SET))
            (asserts! (>= burn-block-height unlock-height) (err ERR_CLAIMS_NOT_OPEN))
            (asserts! (> token-amount u0) (err ERR_ZERO_AMOUNT))
            (asserts! (> supply u0) (err ERR_SUPPLY_SNAPSHOT))
            (try! (ft-burn? yield-btc-cycle-50 token-amount tx-sender))
            (let ((payout (payout-for token-amount reward supply)))
                (asserts! (> payout u0) (err ERR_NO_REWARD))
                (try! (as-contract (contract-call? token-contract transfer payout tx-sender recipient none)))
                (var-set total-claimed (+ (var-get total-claimed) payout))
                (print {event: "claim-rewards", amount: token-amount, payout: payout, sender: recipient})
                (ok payout)
            )
        )
    )
)

;; SIP-010 fungible token interface
(define-read-only (get-name)
    (ok TOKEN_NAME)
)

(define-read-only (get-symbol)
    (ok TOKEN_SYMBOL)
)

(define-read-only (get-decimals)
    (ok TOKEN_DECIMALS)
)

(define-read-only (get-balance (account principal))
    (ok (ft-get-balance yield-btc-cycle-50 account))
)

(define-read-only (get-total-supply)
    (ok (ft-get-supply yield-btc-cycle-50))
)

(define-read-only (get-token-uri)
    (ok none)
)

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq sender tx-sender) (err ERR_NOT_AUTHORIZED))
        (try! (ft-transfer? yield-btc-cycle-50 amount sender recipient))
        (print {event: "transfer", amount: amount, sender: sender, recipient: recipient})
        (ok true)
    )
)
