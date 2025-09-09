;; title: beekeeping-coop
;; version: 1.0.0
;; summary: Smart contract for managing beekeeping cooperatives and DAO governance
;; description: A decentralized autonomous organization system for beekeeping cooperatives,
;;              including member management, proposal voting, and treasury operations

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error constants
(define-constant ERR_COOP_NOT_FOUND u200)
(define-constant ERR_UNAUTHORIZED u201)
(define-constant ERR_COOP_ALREADY_EXISTS u202)
(define-constant ERR_INVALID_PARAMETERS u203)
(define-constant ERR_MEMBER_NOT_FOUND u204)
(define-constant ERR_MEMBER_ALREADY_EXISTS u205)
(define-constant ERR_PROPOSAL_NOT_FOUND u206)
(define-constant ERR_PROPOSAL_EXPIRED u207)
(define-constant ERR_ALREADY_VOTED u208)
(define-constant ERR_INSUFFICIENT_QUORUM u209)
(define-constant ERR_PROPOSAL_NOT_PASSED u210)
(define-constant ERR_INSUFFICIENT_FUNDS u211)
(define-constant ERR_INVALID_VOTING_POWER u212)

;; Application constants
(define-constant MAX_COOP_NAME_LENGTH u100)
(define-constant MAX_DESCRIPTION_LENGTH u500)
(define-constant MAX_MEMBERS_PER_COOP u50)
(define-constant MIN_QUORUM_PERCENTAGE u25) ;; 25%
(define-constant MAX_QUORUM_PERCENTAGE u100)
(define-constant PROPOSAL_DURATION u1440) ;; ~1 day in blocks
(define-constant MAX_PROPOSALS_PER_COOP u100)

;; Member role constants
(define-constant ROLE_MEMBER u1)
(define-constant ROLE_MODERATOR u2)
(define-constant ROLE_ADMIN u3)

;; Proposal type constants
(define-constant PROPOSAL_GENERAL u1)
(define-constant PROPOSAL_BUDGET u2)
(define-constant PROPOSAL_MEMBERSHIP u3)
(define-constant PROPOSAL_GOVERNANCE u4)

;; Proposal status constants
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_PASSED u2)
(define-constant STATUS_REJECTED u3)
(define-constant STATUS_EXPIRED u4)
(define-constant STATUS_EXECUTED u5)

;; data vars
;;
(define-data-var total-cooperatives uint u0)
(define-data-var total-proposals uint u0)
(define-data-var contract-owner principal tx-sender)

;; data maps
;;

;; Main cooperative registry
(define-map cooperatives
  { coop-id: (string-ascii 50) }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    creator: principal,
    creation-block: uint,
    member-count: uint,
    quorum-percentage: uint,
    treasury-balance: uint,
    is-active: bool
  }
)

;; Cooperative membership registry
(define-map members
  { coop-id: (string-ascii 50), member: principal }
  {
    role: uint,
    join-block: uint,
    voting-power: uint,
    contribution-score: uint,
    is-active: bool
  }
)

;; Member list per cooperative
(define-map coop-members
  { coop-id: (string-ascii 50) }
  { member-list: (list 50 principal) }
)

;; Proposal registry
(define-map proposals
  { proposal-id: uint }
  {
    coop-id: (string-ascii 50),
    proposer: principal,
    title: (string-ascii 200),
    description: (string-ascii 500),
    proposal-type: uint,
    creation-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voting-power: uint,
    status: uint,
    execution-data: (optional (string-ascii 200))
  }
)

;; Vote tracking
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool, ;; true = yes, false = no
    voting-power: uint,
    vote-block: uint
  }
)

;; Cooperative treasury tracking
(define-map treasury-operations
  { coop-id: (string-ascii 50), operation-id: uint }
  {
    operation-type: (string-ascii 50), ;; "deposit", "withdraw", "distribute"
    amount: uint,
    recipient: (optional principal),
    executor: principal,
    block-height: uint,
    notes: (string-ascii 200)
  }
)

;; Treasury operation counter per coop
(define-map treasury-counters
  { coop-id: (string-ascii 50) }
  { operation-count: uint }
)

;; public functions
;;

;; Create a new beekeeping cooperative
(define-public (create-cooperative (coop-id (string-ascii 50))
                                  (name (string-ascii 100))
                                  (description (string-ascii 500))
                                  (quorum-percentage uint))
  (let (
    (existing-coop (map-get? cooperatives { coop-id: coop-id }))
    (current-block burn-block-height)
    (creator tx-sender)
  )
    ;; Check if cooperative already exists
    (asserts! (is-none existing-coop) (err ERR_COOP_ALREADY_EXISTS))
    
    ;; Validate parameters
    (asserts! (> (len coop-id) u0) (err ERR_INVALID_PARAMETERS))
    (asserts! (> (len name) u0) (err ERR_INVALID_PARAMETERS))
    (asserts! (and (>= quorum-percentage MIN_QUORUM_PERCENTAGE)
                   (<= quorum-percentage MAX_QUORUM_PERCENTAGE))
              (err ERR_INVALID_PARAMETERS))
    
    ;; Create cooperative
    (map-set cooperatives
      { coop-id: coop-id }
      {
        name: name,
        description: description,
        creator: creator,
        creation-block: current-block,
        member-count: u1,
        quorum-percentage: quorum-percentage,
        treasury-balance: u0,
        is-active: true
      }
    )
    
    ;; Add creator as admin member
    (map-set members
      { coop-id: coop-id, member: creator }
      {
        role: ROLE_ADMIN,
        join-block: current-block,
        voting-power: u100,
        contribution-score: u0,
        is-active: true
      }
    )
    
    ;; Initialize member list
    (map-set coop-members
      { coop-id: coop-id }
      { member-list: (list creator) }
    )
    
    ;; Initialize treasury counter
    (map-set treasury-counters
      { coop-id: coop-id }
      { operation-count: u0 }
    )
    
    ;; Increment total cooperatives
    (var-set total-cooperatives (+ (var-get total-cooperatives) u1))
    
    (ok coop-id)
  )
)

;; Join an existing cooperative
(define-public (join-cooperative (coop-id (string-ascii 50)))
  (let (
    (coop-data (unwrap! (map-get? cooperatives { coop-id: coop-id }) (err ERR_COOP_NOT_FOUND)))
    (existing-member (map-get? members { coop-id: coop-id, member: tx-sender }))
    (current-block burn-block-height)
    (current-members (default-to { member-list: (list) } (map-get? coop-members { coop-id: coop-id })))
  )
    ;; Check if cooperative is active
    (asserts! (get is-active coop-data) (err ERR_UNAUTHORIZED))
    
    ;; Check if already a member
    (asserts! (is-none existing-member) (err ERR_MEMBER_ALREADY_EXISTS))
    
    ;; Check maximum members limit
    (asserts! (< (get member-count coop-data) MAX_MEMBERS_PER_COOP) (err ERR_INVALID_PARAMETERS))
    
    ;; Add new member
    (map-set members
      { coop-id: coop-id, member: tx-sender }
      {
        role: ROLE_MEMBER,
        join-block: current-block,
        voting-power: u10, ;; Default voting power for new members
        contribution-score: u0,
        is-active: true
      }
    )
    
    ;; Update member list
    (let (
      (updated-list (unwrap! (as-max-len? (append (get member-list current-members) tx-sender) u50) 
                             (err ERR_INVALID_PARAMETERS)))
    )
      (map-set coop-members
        { coop-id: coop-id }
        { member-list: updated-list }
      )
    )
    
    ;; Update cooperative member count
    (map-set cooperatives
      { coop-id: coop-id }
      (merge coop-data { member-count: (+ (get member-count coop-data) u1) })
    )
    
    (ok true)
  )
)

;; Create a proposal for the cooperative
(define-public (create-proposal (coop-id (string-ascii 50))
                               (title (string-ascii 200))
                               (description (string-ascii 500))
                               (proposal-type uint))
  (let (
    (coop-data (unwrap! (map-get? cooperatives { coop-id: coop-id }) (err ERR_COOP_NOT_FOUND)))
    (member-data (unwrap! (map-get? members { coop-id: coop-id, member: tx-sender }) (err ERR_MEMBER_NOT_FOUND)))
    (current-block burn-block-height)
    (proposal-id (+ (var-get total-proposals) u1))
    (end-block (+ current-block PROPOSAL_DURATION))
  )
    ;; Check if cooperative is active
    (asserts! (get is-active coop-data) (err ERR_UNAUTHORIZED))
    
    ;; Check if member is active
    (asserts! (get is-active member-data) (err ERR_MEMBER_NOT_FOUND))
    
    ;; Validate parameters
    (asserts! (> (len title) u0) (err ERR_INVALID_PARAMETERS))
    (asserts! (and (>= proposal-type PROPOSAL_GENERAL) 
                   (<= proposal-type PROPOSAL_GOVERNANCE)) 
              (err ERR_INVALID_PARAMETERS))
    
    ;; Create proposal
    (map-set proposals
      { proposal-id: proposal-id }
      {
        coop-id: coop-id,
        proposer: tx-sender,
        title: title,
        description: description,
        proposal-type: proposal-type,
        creation-block: current-block,
        end-block: end-block,
        yes-votes: u0,
        no-votes: u0,
        total-voting-power: u0,
        status: STATUS_ACTIVE,
        execution-data: none
      }
    )
    
    ;; Increment total proposals
    (var-set total-proposals proposal-id)
    
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let (
    (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) (err ERR_PROPOSAL_NOT_FOUND)))
    (coop-id (get coop-id proposal-data))
    (member-data (unwrap! (map-get? members { coop-id: coop-id, member: tx-sender }) (err ERR_MEMBER_NOT_FOUND)))
    (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
    (current-block burn-block-height)
    (voting-power (get voting-power member-data))
  )
    ;; Check if proposal is still active
    (asserts! (is-eq (get status proposal-data) STATUS_ACTIVE) (err ERR_PROPOSAL_EXPIRED))
    
    ;; Check if proposal hasn't expired
    (asserts! (< current-block (get end-block proposal-data)) (err ERR_PROPOSAL_EXPIRED))
    
    ;; Check if member is active
    (asserts! (get is-active member-data) (err ERR_MEMBER_NOT_FOUND))
    
    ;; Check if already voted
    (asserts! (is-none existing-vote) (err ERR_ALREADY_VOTED))
    
    ;; Record vote
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote: vote,
        voting-power: voting-power,
        vote-block: current-block
      }
    )
    
    ;; Update proposal vote counts
    (let (
      (new-yes-votes (if vote (+ (get yes-votes proposal-data) voting-power) (get yes-votes proposal-data)))
      (new-no-votes (if vote (get no-votes proposal-data) (+ (get no-votes proposal-data) voting-power)))
      (new-total-voting-power (+ (get total-voting-power proposal-data) voting-power))
    )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data {
          yes-votes: new-yes-votes,
          no-votes: new-no-votes,
          total-voting-power: new-total-voting-power
        })
      )
    )
    
    (ok true)
  )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) (err ERR_PROPOSAL_NOT_FOUND)))
    (coop-id (get coop-id proposal-data))
    (coop-data (unwrap! (map-get? cooperatives { coop-id: coop-id }) (err ERR_COOP_NOT_FOUND)))
    (member-data (unwrap! (map-get? members { coop-id: coop-id, member: tx-sender }) (err ERR_MEMBER_NOT_FOUND)))
    (current-block burn-block-height)
  )
    ;; Check if proposal has ended
    (asserts! (>= current-block (get end-block proposal-data)) (err ERR_PROPOSAL_EXPIRED))
    
    ;; Check if member has execution rights (admin or moderator)
    (asserts! (or (is-eq (get role member-data) ROLE_ADMIN) 
                  (is-eq (get role member-data) ROLE_MODERATOR)) 
              (err ERR_UNAUTHORIZED))
    
    ;; Calculate if proposal passed (simple majority + quorum)
    (let (
      (total-members (get member-count coop-data))
      (required-quorum (/ (* total-members (get quorum-percentage coop-data)) u100))
      (total-votes (+ (get yes-votes proposal-data) (get no-votes proposal-data)))
      (proposal-passed (and (>= total-votes required-quorum)
                           (> (get yes-votes proposal-data) (get no-votes proposal-data))))
    )
      (if proposal-passed
        (begin
          ;; Mark proposal as passed and executed
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data { status: STATUS_EXECUTED })
          )
          (ok true)
        )
        (begin
          ;; Mark proposal as rejected
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data { status: STATUS_REJECTED })
          )
          (err ERR_PROPOSAL_NOT_PASSED)
        )
      )
    )
  )
)

;; read only functions
;;

;; Get cooperative information
(define-read-only (get-cooperative-info (coop-id (string-ascii 50)))
  (map-get? cooperatives { coop-id: coop-id })
)

;; Get member information
(define-read-only (get-member-info (coop-id (string-ascii 50)) (member principal))
  (map-get? members { coop-id: coop-id, member: member })
)

;; Get cooperative members
(define-read-only (get-cooperative-members (coop-id (string-ascii 50)))
  (map-get? coop-members { coop-id: coop-id })
)

;; Get proposal information
(define-read-only (get-proposal-info (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote information
(define-read-only (get-vote-info (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get total cooperatives
(define-read-only (get-total-cooperatives)
  (var-get total-cooperatives)
)

;; Get total proposals
(define-read-only (get-total-proposals)
  (var-get total-proposals)
)

;; Check if cooperative exists
(define-read-only (cooperative-exists (coop-id (string-ascii 50)))
  (is-some (map-get? cooperatives { coop-id: coop-id }))
)

;; Check if user is member of cooperative
(define-read-only (is-member (coop-id (string-ascii 50)) (member principal))
  (is-some (map-get? members { coop-id: coop-id, member: member }))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; private functions
;;

;; Calculate total voting power for a cooperative
(define-private (calculate-total-voting-power (coop-id (string-ascii 50)))
  (let (
    (members-data (default-to { member-list: (list) } (map-get? coop-members { coop-id: coop-id })))
  )
    ;; This is a simplified version - in a real implementation, we'd iterate through all members
    u0
  )
)

;; Validate proposal type
(define-private (is-valid-proposal-type (proposal-type uint))
  (and (>= proposal-type PROPOSAL_GENERAL) (<= proposal-type PROPOSAL_GOVERNANCE))
)
