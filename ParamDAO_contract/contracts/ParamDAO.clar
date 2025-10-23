;; title: ParamDAO
;; version: 1.0.0
;; summary: Dynamic parameter adjustment protocol for DeFi primitives
;; description: A governance protocol that allows stakeholders to propose and vote on
;;              parameter changes for DeFi protocols. Supports multiple parameter types
;;              and includes time-locked execution for security.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-expired (err u103))
(define-constant err-proposal-not-passed (err u104))
(define-constant err-already-executed (err u105))
(define-constant err-not-ready (err u106))
(define-constant err-invalid-parameter (err u107))
(define-constant err-unauthorized (err u108))

;; Voting parameters
(define-constant voting-period u1440) ;; ~10 days in blocks (assuming 10 min blocks)
(define-constant execution-delay u144) ;; ~1 day timelock
(define-constant quorum-threshold u100) ;; Minimum votes required

;; data vars
;;
(define-data-var proposal-count uint u0)
(define-data-var protocol-active bool true)

;; data maps
;;

;; Map to store DeFi protocol parameters
(define-map protocol-parameters
    { protocol-id: (string-ascii 50), param-name: (string-ascii 50) }
    {
        value: uint,
        last-updated: uint,
        updated-by: principal
    }
)

;; Map to store governance proposals
(define-map proposals
    { proposal-id: uint }
    {
        proposer: principal,
        protocol-id: (string-ascii 50),
        param-name: (string-ascii 50),
        current-value: uint,
        proposed-value: uint,
        votes-for: uint,
        votes-against: uint,
        start-block: uint,
        end-block: uint,
        executed: bool,
        passed: bool
    }
)

;; Map to track user votes on proposals
(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, weight: uint }
)

;; Map to track voting power (governance token staking)
(define-map voting-power
    { user: principal }
    { power: uint }
)

;; public functions
;;

;; Initialize or update a protocol parameter
(define-public (set-protocol-parameter
    (protocol-id (string-ascii 50))
    (param-name (string-ascii 50))
    (value uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set protocol-parameters
            { protocol-id: protocol-id, param-name: param-name }
            {
                value: value,
                last-updated: stacks-block-height,
                updated-by: tx-sender
            }
        ))
    )
)

;; Stake tokens to gain voting power
(define-public (stake-for-voting (amount uint))
    (let
        (
            (current-power (default-to u0 (get power (map-get? voting-power { user: tx-sender }))))
        )
        (ok (map-set voting-power
            { user: tx-sender }
            { power: (+ current-power amount) }
        ))
    )
)

;; Unstake tokens and reduce voting power
(define-public (unstake (amount uint))
    (let
        (
            (current-power (default-to u0 (get power (map-get? voting-power { user: tx-sender }))))
        )
        (asserts! (>= current-power amount) err-invalid-parameter)
        (ok (map-set voting-power
            { user: tx-sender }
            { power: (- current-power amount) }
        ))
    )
)

;; Create a new parameter change proposal
(define-public (create-proposal
    (protocol-id (string-ascii 50))
    (param-name (string-ascii 50))
    (proposed-value uint))
    (let
        (
            (proposal-id (+ (var-get proposal-count) u1))
            (param-data (map-get? protocol-parameters { protocol-id: protocol-id, param-name: param-name }))
            (voter-power (default-to u0 (get power (map-get? voting-power { user: tx-sender }))))
        )
        (asserts! (var-get protocol-active) err-unauthorized)
        (asserts! (> voter-power u0) err-unauthorized)
        (asserts! (is-some param-data) err-not-found)

        (map-set proposals
            { proposal-id: proposal-id }
            {
                proposer: tx-sender,
                protocol-id: protocol-id,
                param-name: param-name,
                current-value: (get value (unwrap-panic param-data)),
                proposed-value: proposed-value,
                votes-for: u0,
                votes-against: u0,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height voting-period),
                executed: false,
                passed: false
            }
        )
        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
            (voter-power (default-to u0 (get power (map-get? voting-power { user: tx-sender }))))
            (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
        )
        (asserts! (is-none existing-vote) err-already-voted)
        (asserts! (> voter-power u0) err-unauthorized)
        (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-expired)

        ;; Record the vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-for, weight: voter-power }
        )

        ;; Update proposal vote counts
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) voter-power)
                    (get votes-for proposal)),
                votes-against: (if vote-for
                    (get votes-against proposal)
                    (+ (get votes-against proposal) voter-power))
            })
        )
        (ok true)
    )
)

;; Execute a passed proposal after timelock
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        )
        (asserts! (> stacks-block-height (get end-block proposal)) err-not-ready)
        (asserts! (not (get executed proposal)) err-already-executed)
        (asserts! (>= total-votes quorum-threshold) err-proposal-not-passed)
        (asserts! (> (get votes-for proposal) (get votes-against proposal)) err-proposal-not-passed)
        (asserts! (>= stacks-block-height (+ (get end-block proposal) execution-delay)) err-not-ready)

        ;; Update the protocol parameter
        (map-set protocol-parameters
            { protocol-id: (get protocol-id proposal), param-name: (get param-name proposal) }
            {
                value: (get proposed-value proposal),
                last-updated: stacks-block-height,
                updated-by: (get proposer proposal)
            }
        )

        ;; Mark proposal as executed
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { executed: true, passed: true })
        )

        (ok true)
    )
)

;; Admin function to pause/unpause the protocol
(define-public (set-protocol-active (active bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set protocol-active active))
    )
)

;; read only functions
;;

;; Get a protocol parameter value
(define-read-only (get-parameter
    (protocol-id (string-ascii 50))
    (param-name (string-ascii 50)))
    (map-get? protocol-parameters { protocol-id: protocol-id, param-name: param-name })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get user's voting power
(define-read-only (get-voting-power (user principal))
    (default-to u0 (get power (map-get? voting-power { user: user })))
)

;; Check if user has voted on a proposal
(define-read-only (get-user-vote (proposal-id uint) (user principal))
    (map-get? votes { proposal-id: proposal-id, voter: user })
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Check if protocol is active
(define-read-only (is-protocol-active)
    (ok (var-get protocol-active))
)

;; Calculate if a proposal would pass (before execution)
(define-read-only (check-proposal-status (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        )
        (ok {
            quorum-met: (>= total-votes quorum-threshold),
            vote-passed: (> (get votes-for proposal) (get votes-against proposal)),
            voting-ended: (> stacks-block-height (get end-block proposal)),
            timelock-passed: (>= stacks-block-height (+ (get end-block proposal) execution-delay)),
            can-execute: (and
                (and (>= total-votes quorum-threshold) (> (get votes-for proposal) (get votes-against proposal)))
                (and (> stacks-block-height (get end-block proposal)) (not (get executed proposal)))
            )
        })
    )
)

;; private functions
;;
