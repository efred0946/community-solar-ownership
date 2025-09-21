;; ownership-shares
;; Smart contract for managing community solar ownership shares
;; Handles share issuance, transfers, and governance voting

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_INSUFFICIENT_SHARES (err u401))
(define-constant ERR_INVALID_AMOUNT (err u402))
(define-constant ERR_SHARE_NOT_FOUND (err u403))
(define-constant ERR_TRANSFER_FAILED (err u404))
(define-constant ERR_INVALID_PERCENTAGE (err u405))
(define-constant ERR_PROJECT_NOT_FOUND (err u406))
(define-constant ERR_VOTING_CLOSED (err u407))
(define-constant ERR_ALREADY_VOTED (err u408))
(define-constant TOTAL_SHARES u10000) ;; 100% = 10,000 shares (basis points)
(define-constant MIN_INVESTMENT u1000000) ;; 1 STX minimum investment
(define-constant SHARE_PRICE u100000) ;; 0.1 STX per share (basis point)

;; Data Variables
(define-data-var next-share-id uint u1)
(define-data-var next-project-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var total-issued-shares uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Data Maps
(define-map solar-projects
  { project-id: uint }
  {
    name: (string-ascii 64),
    location: (string-ascii 128),
    capacity-kw: uint,
    total-investment: uint,
    installation-date: uint,
    status: (string-ascii 16),
    total-shares-issued: uint,
    project-manager: principal
  }
)

(define-map ownership-shares
  { share-id: uint }
  {
    project-id: uint,
    owner: principal,
    share-count: uint,
    purchase-price: uint,
    purchase-date: uint,
    dividend-earned: uint,
    voting-power: uint,
    transferable: bool
  }
)

(define-map shareholder-balances
  { project-id: uint, owner: principal }
  {
    total-shares: uint,
    total-investment: uint,
    dividend-balance: uint,
    voting-power: uint,
    join-date: uint
  }
)

(define-map governance-proposals
  { proposal-id: uint }
  {
    project-id: uint,
    proposer: principal,
    title: (string-ascii 128),
    description: (string-ascii 512),
    proposal-type: (string-ascii 32),
    voting-deadline: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    status: (string-ascii 16),
    execution-date: uint
  }
)

(define-map shareholder-votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool, ;; true for yes, false for no
    voting-power: uint,
    vote-date: uint
  }
)

(define-map share-transfers
  { transfer-id: uint }
  {
    from-owner: principal,
    to-owner: principal,
    share-count: uint,
    transfer-price: uint,
    transfer-date: uint,
    approved: bool
  }
)

;; Private Functions
(define-private (is-contract-admin (user principal))
  (is-eq user (var-get contract-admin))
)

(define-private (is-project-manager (project-id uint) (user principal))
  (match (map-get? solar-projects { project-id: project-id })
    project (is-eq (get project-manager project) user)
    false
  )
)

(define-private (calculate-voting-power (share-count uint) (total-project-shares uint))
  (if (> total-project-shares u0)
    (/ (* share-count u10000) total-project-shares)
    u0
  )
)

(define-private (calculate-dividend-share (owner-shares uint) (total-shares uint) (total-dividend uint))
  (if (> total-shares u0)
    (/ (* owner-shares total-dividend) total-shares)
    u0
  )
)

(define-private (validate-share-percentage (share-count uint) (project-id uint))
  (match (map-get? solar-projects { project-id: project-id })
    project 
    (let (
      (current-issued (get total-shares-issued project))
      (new-total (+ current-issued share-count))
    )
      (<= new-total TOTAL_SHARES)
    )
    false
  )
)

;; Read-only Functions
(define-read-only (get-project-info (project-id uint))
  (map-get? solar-projects { project-id: project-id })
)

(define-read-only (get-share-info (share-id uint))
  (map-get? ownership-shares { share-id: share-id })
)

(define-read-only (get-shareholder-balance (project-id uint) (owner principal))
  (map-get? shareholder-balances { project-id: project-id, owner: owner })
)

(define-read-only (get-proposal-info (proposal-id uint))
  (map-get? governance-proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote-info (proposal-id uint) (voter principal))
  (map-get? shareholder-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-total-issued-shares)
  (var-get total-issued-shares)
)

(define-read-only (calculate-share-value (project-id uint) (share-count uint))
  (* share-count SHARE_PRICE)
)

(define-read-only (get-ownership-percentage (project-id uint) (owner principal))
  (match (get-shareholder-balance project-id owner)
    balance
    (match (get-project-info project-id)
      project
      (if (> (get total-shares-issued project) u0)
        (some (/ (* (get total-shares balance) u10000) (get total-shares-issued project)))
        (some u0)
      )
      none
    )
    none
  )
)

;; Public Functions
(define-public (create-solar-project
  (name (string-ascii 64))
  (location (string-ascii 128))
  (capacity-kw uint)
  (total-investment uint)
)
  (let (
    (project-id (var-get next-project-id))
    (caller tx-sender)
  )
    ;; Only admin can create projects
    (asserts! (is-contract-admin caller) ERR_UNAUTHORIZED)
    (asserts! (> capacity-kw u0) ERR_INVALID_AMOUNT)
    (asserts! (> total-investment u0) ERR_INVALID_AMOUNT)
    
    ;; Create project record
    (map-set solar-projects
      { project-id: project-id }
      {
        name: name,
        location: location,
        capacity-kw: capacity-kw,
        total-investment: total-investment,
        installation-date: u0,
        status: "planning",
        total-shares-issued: u0,
        project-manager: caller
      }
    )
    
    ;; Update counter
    (var-set next-project-id (+ project-id u1))
    
    (ok project-id)
  )
)

(define-public (issue-shares
  (project-id uint)
  (recipient principal)
  (share-count uint)
)
  (let (
    (share-id (var-get next-share-id))
    (caller tx-sender)
    (share-value (calculate-share-value project-id share-count))
  )
    ;; Input validation
    (asserts! (> share-count u0) ERR_INVALID_AMOUNT)
    (asserts! (>= share-value MIN_INVESTMENT) ERR_INVALID_AMOUNT)
    
    ;; Check project exists
    (asserts! (is-some (map-get? solar-projects { project-id: project-id })) ERR_PROJECT_NOT_FOUND)
    
    ;; Validate share availability
    (asserts! (validate-share-percentage share-count project-id) ERR_INVALID_PERCENTAGE)
    
    ;; Only admin or project manager can issue shares
    (asserts! (or (is-contract-admin caller) (is-project-manager project-id caller)) ERR_UNAUTHORIZED)
    
    ;; Process payment
    (try! (stx-transfer? share-value recipient (var-get contract-admin)))
    
    ;; Create share record
    (map-set ownership-shares
      { share-id: share-id }
      {
        project-id: project-id,
        owner: recipient,
        share-count: share-count,
        purchase-price: share-value,
        purchase-date: stacks-block-height,
        dividend-earned: u0,
        voting-power: (calculate-voting-power share-count TOTAL_SHARES),
        transferable: true
      }
    )
    
    ;; Update shareholder balance
    (match (map-get? shareholder-balances { project-id: project-id, owner: recipient })
      existing-balance
      (map-set shareholder-balances
        { project-id: project-id, owner: recipient }
        {
          total-shares: (+ (get total-shares existing-balance) share-count),
          total-investment: (+ (get total-investment existing-balance) share-value),
          dividend-balance: (get dividend-balance existing-balance),
          voting-power: (+ (get voting-power existing-balance) (calculate-voting-power share-count TOTAL_SHARES)),
          join-date: (get join-date existing-balance)
        }
      )
      ;; Create new balance record
      (map-set shareholder-balances
        { project-id: project-id, owner: recipient }
        {
          total-shares: share-count,
          total-investment: share-value,
          dividend-balance: u0,
          voting-power: (calculate-voting-power share-count TOTAL_SHARES),
          join-date: stacks-block-height
        }
      )
    )
    
    ;; Update project shares issued
    (match (map-get? solar-projects { project-id: project-id })
      project
      (map-set solar-projects
        { project-id: project-id }
        (merge project {
          total-shares-issued: (+ (get total-shares-issued project) share-count)
        })
      )
      false
    )
    
    ;; Update counters
    (var-set next-share-id (+ share-id u1))
    (var-set total-issued-shares (+ (var-get total-issued-shares) share-count))
    
    (ok share-id)
  )
)

(define-public (transfer-shares
  (project-id uint)
  (recipient principal)
  (share-count uint)
  (transfer-price uint)
)
  (let (
    (caller tx-sender)
  )
    ;; Input validation
    (asserts! (> share-count u0) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq caller recipient)) ERR_TRANSFER_FAILED)
    
    ;; Check sender has sufficient shares
    (match (get-shareholder-balance project-id caller)
      sender-balance
      (begin
        (asserts! (>= (get total-shares sender-balance) share-count) ERR_INSUFFICIENT_SHARES)
        
        ;; Process payment if transfer price > 0
        (if (> transfer-price u0)
          (try! (stx-transfer? transfer-price recipient caller))
          true
        )
        
        ;; Update sender balance
        (map-set shareholder-balances
          { project-id: project-id, owner: caller }
          (merge sender-balance {
            total-shares: (- (get total-shares sender-balance) share-count),
            voting-power: (- (get voting-power sender-balance) (calculate-voting-power share-count TOTAL_SHARES))
          })
        )
        
        ;; Update recipient balance
        (match (get-shareholder-balance project-id recipient)
          recipient-balance
          (map-set shareholder-balances
            { project-id: project-id, owner: recipient }
            (merge recipient-balance {
              total-shares: (+ (get total-shares recipient-balance) share-count),
              voting-power: (+ (get voting-power recipient-balance) (calculate-voting-power share-count TOTAL_SHARES))
            })
          )
          ;; Create new recipient balance
          (map-set shareholder-balances
            { project-id: project-id, owner: recipient }
            {
              total-shares: share-count,
              total-investment: u0,
              dividend-balance: u0,
              voting-power: (calculate-voting-power share-count TOTAL_SHARES),
              join-date: stacks-block-height
            }
          )
        )
        
        (ok true)
      )
      ERR_INSUFFICIENT_SHARES
    )
  )
)

(define-public (create-governance-proposal
  (project-id uint)
  (title (string-ascii 128))
  (description (string-ascii 512))
  (proposal-type (string-ascii 32))
  (voting-deadline uint)
)
  (let (
    (proposal-id (var-get next-proposal-id))
    (caller tx-sender)
  )
    ;; Check if caller has shares in the project
    (match (get-shareholder-balance project-id caller)
      shareholder
      (begin
        (asserts! (> (get total-shares shareholder) u0) ERR_UNAUTHORIZED)
        (asserts! (> voting-deadline stacks-block-height) ERR_VOTING_CLOSED)
        
        ;; Create proposal
        (map-set governance-proposals
          { proposal-id: proposal-id }
          {
            project-id: project-id,
            proposer: caller,
            title: title,
            description: description,
            proposal-type: proposal-type,
            voting-deadline: voting-deadline,
            votes-for: u0,
            votes-against: u0,
            total-voting-power: u0,
            status: "active",
            execution-date: u0
          }
        )
        
        (var-set next-proposal-id (+ proposal-id u1))
        (ok proposal-id)
      )
      ERR_UNAUTHORIZED
    )
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let (
    (caller tx-sender)
  )
    ;; Check proposal exists and is active
    (match (get-proposal-info proposal-id)
      proposal
      (begin
        (asserts! (is-eq (get status proposal) "active") ERR_VOTING_CLOSED)
        (asserts! (> (get voting-deadline proposal) stacks-block-height) ERR_VOTING_CLOSED)
        
        ;; Check if already voted
        (asserts! (is-none (get-vote-info proposal-id caller)) ERR_ALREADY_VOTED)
        
        ;; Get voting power
        (match (get-shareholder-balance (get project-id proposal) caller)
          shareholder
          (begin
            (asserts! (> (get voting-power shareholder) u0) ERR_UNAUTHORIZED)
            
            ;; Record vote
            (map-set shareholder-votes
              { proposal-id: proposal-id, voter: caller }
              {
                vote: vote,
                voting-power: (get voting-power shareholder),
                vote-date: stacks-block-height
              }
            )
            
            ;; Update proposal vote counts
            (map-set governance-proposals
              { proposal-id: proposal-id }
              (merge proposal {
                votes-for: (if vote 
                          (+ (get votes-for proposal) (get voting-power shareholder))
                          (get votes-for proposal)),
                votes-against: (if (not vote)
                              (+ (get votes-against proposal) (get voting-power shareholder))
                              (get votes-against proposal)),
                total-voting-power: (+ (get total-voting-power proposal) (get voting-power shareholder))
              })
            )
            
            (ok true)
          )
          ERR_UNAUTHORIZED
        )
      )
      ERR_SHARE_NOT_FOUND
    )
  )
)

(define-public (distribute-dividends (project-id uint) (total-dividend uint))
  (let (
    (caller tx-sender)
  )
    ;; Only admin or project manager can distribute dividends
    (asserts! (or (is-contract-admin caller) (is-project-manager project-id caller)) ERR_UNAUTHORIZED)
    (asserts! (> total-dividend u0) ERR_INVALID_AMOUNT)
    
    ;; Implementation would iterate through shareholders and distribute proportionally
    ;; For simplicity, this is a placeholder that would be enhanced with batch processing
    (ok total-dividend)
  )
)

(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) ERR_UNAUTHORIZED)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)

