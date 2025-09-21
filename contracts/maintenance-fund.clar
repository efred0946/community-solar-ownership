;; maintenance-fund
;; Smart contract for managing maintenance funds for community solar projects
;; Handles fund collection, expense approval, and contractor payments

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u600))
(define-constant ERR_INSUFFICIENT_FUNDS (err u601))
(define-constant ERR_INVALID_AMOUNT (err u602))
(define-constant ERR_EXPENSE_NOT_FOUND (err u603))
(define-constant ERR_ALREADY_VOTED (err u604))
(define-constant ERR_VOTING_CLOSED (err u605))
(define-constant ERR_ALREADY_PAID (err u606))
(define-constant ERR_PROJECT_NOT_FOUND (err u607))
(define-constant ERR_CONTRACTOR_NOT_FOUND (err u608))
(define-constant MIN_CONTRIBUTION u1000000) ;; 1 STX minimum contribution
(define-constant VOTING_PERIOD_BLOCKS u14400) ;; ~10 days at 10min blocks
(define-constant QUORUM_PERCENTAGE u5000) ;; 50% quorum required
(define-constant APPROVAL_THRESHOLD u6000) ;; 60% approval threshold
(define-constant EMERGENCY_RESERVE_PERCENTAGE u2000) ;; 20% emergency reserve

;; Data Variables
(define-data-var next-expense-id uint u1)
(define-data-var next-contribution-id uint u1)
(define-data-var next-contractor-id uint u1)
(define-data-var total-fund-balance uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Data Maps
(define-map project-funds
  { project-id: uint }
  {
    total-contributions: uint,
    available-balance: uint,
    reserved-balance: uint,
    emergency-reserve: uint,
    total-expenses-paid: uint,
    fund-manager: principal,
    last-maintenance: uint,
    annual-budget: uint
  }
)

(define-map shareholder-contributions
  { project-id: uint, contributor: principal }
  {
    total-contributed: uint,
    contribution-percentage: uint,
    voting-power: uint,
    last-contribution: uint,
    contribution-count: uint,
    outstanding-obligations: uint
  }
)

(define-map maintenance-expenses
  { expense-id: uint }
  {
    project-id: uint,
    contractor: principal,
    description: (string-ascii 256),
    expense-type: (string-ascii 32),
    requested-amount: uint,
    approved-amount: uint,
    submission-date: uint,
    voting-deadline: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    status: (string-ascii 16),
    payment-date: uint,
    emergency-expense: bool
  }
)

(define-map expense-votes
  { expense-id: uint, voter: principal }
  {
    vote: bool, ;; true for approve, false for reject
    voting-power: uint,
    vote-date: uint,
    comments: (string-ascii 128)
  }
)

(define-map approved-contractors
  { contractor-id: uint }
  {
    contractor-address: principal,
    name: (string-ascii 64),
    specialization: (string-ascii 64),
    certification: (string-ascii 32),
    approval-date: uint,
    total-work-completed: uint,
    performance-rating: uint,
    active: bool,
    emergency-contact: bool
  }
)

(define-map contractor-payments
  { payment-id: uint }
  {
    contractor: principal,
    expense-id: uint,
    amount-paid: uint,
    payment-date: uint,
    payment-method: (string-ascii 32),
    work-completion-verified: bool,
    satisfaction-rating: uint
  }
)

(define-map budget-allocations
  { project-id: uint, allocation-year: uint }
  {
    total-budget: uint,
    routine-maintenance: uint,
    emergency-repairs: uint,
    equipment-upgrades: uint,
    administrative-costs: uint,
    insurance-premiums: uint,
    approved-date: uint
  }
)

;; Private Functions
(define-private (is-contract-admin (user principal))
  (is-eq user (var-get contract-admin))
)

(define-private (is-fund-manager (project-id uint) (user principal))
  (match (map-get? project-funds { project-id: project-id })
    fund (is-eq (get fund-manager fund) user)
    false
  )
)

(define-private (calculate-voting-power (contribution-percentage uint))
  contribution-percentage ;; Voting power equals contribution percentage
)

(define-private (calculate-contribution-percentage (amount uint) (total-contributions uint))
  (if (> total-contributions u0)
    (/ (* amount u10000) total-contributions)
    u0
  )
)

(define-private (has-quorum (total-voting-power uint) (project-id uint))
  (match (map-get? project-funds { project-id: project-id })
    fund
    (>= total-voting-power QUORUM_PERCENTAGE)
    false
  )
)

(define-private (is-approved (votes-for uint) (total-votes uint))
  (if (> total-votes u0)
    (>= (/ (* votes-for u10000) total-votes) APPROVAL_THRESHOLD)
    false
  )
)

(define-private (calculate-emergency-reserve (total-amount uint))
  (/ (* total-amount EMERGENCY_RESERVE_PERCENTAGE) u10000)
)

;; Read-only Functions
(define-read-only (get-project-fund (project-id uint))
  (map-get? project-funds { project-id: project-id })
)

(define-read-only (get-shareholder-contribution (project-id uint) (contributor principal))
  (map-get? shareholder-contributions { project-id: project-id, contributor: contributor })
)

(define-read-only (get-expense-info (expense-id uint))
  (map-get? maintenance-expenses { expense-id: expense-id })
)

(define-read-only (get-expense-vote (expense-id uint) (voter principal))
  (map-get? expense-votes { expense-id: expense-id, voter: voter })
)

(define-read-only (get-contractor-info (contractor-id uint))
  (map-get? approved-contractors { contractor-id: contractor-id })
)

(define-read-only (get-payment-info (payment-id uint))
  (map-get? contractor-payments { payment-id: payment-id })
)

(define-read-only (get-budget-allocation (project-id uint) (year uint))
  (map-get? budget-allocations { project-id: project-id, allocation-year: year })
)

(define-read-only (get-fund-balance (project-id uint))
  (match (get-project-fund project-id)
    fund (some (get available-balance fund))
    none
  )
)

(define-read-only (get-voting-power (project-id uint) (contributor principal))
  (match (get-shareholder-contribution project-id contributor)
    contribution (some (get voting-power contribution))
    none
  )
)

(define-read-only (calculate-required-contribution (project-id uint) (ownership-percentage uint))
  (match (get-budget-allocation project-id (/ stacks-block-height u52560)) ;; Approximate year
    budget (some (/ (* (get total-budget budget) ownership-percentage) u10000))
    none
  )
)

;; Public Functions
(define-public (initialize-project-fund
  (project-id uint)
  (initial-budget uint)
  (fund-manager principal)
)
  (let (
    (caller tx-sender)
  )
    ;; Only admin can initialize funds
    (asserts! (is-contract-admin caller) ERR_UNAUTHORIZED)
    (asserts! (> initial-budget u0) ERR_INVALID_AMOUNT)
    
    ;; Create project fund
    (map-set project-funds
      { project-id: project-id }
      {
        total-contributions: u0,
        available-balance: u0,
        reserved-balance: u0,
        emergency-reserve: u0,
        total-expenses-paid: u0,
        fund-manager: fund-manager,
        last-maintenance: u0,
        annual-budget: initial-budget
      }
    )
    
    (ok project-id)
  )
)

(define-public (contribute-to-fund
  (project-id uint)
  (amount uint)
)
  (let (
    (caller tx-sender)
    (contribution-id (var-get next-contribution-id))
  )
    ;; Input validation
    (asserts! (>= amount MIN_CONTRIBUTION) ERR_INVALID_AMOUNT)
    
    ;; Check project fund exists
    (match (get-project-fund project-id)
      fund
      (begin
        ;; Process payment
        (try! (stx-transfer? amount caller (var-get contract-admin)))
        
        (let (
          (emergency-reserve (calculate-emergency-reserve amount))
          (available-amount (- amount emergency-reserve))
          (new-total-contributions (+ (get total-contributions fund) amount))
          (contribution-percentage (calculate-contribution-percentage amount new-total-contributions))
        )
          ;; Update project fund
          (map-set project-funds
            { project-id: project-id }
            (merge fund {
              total-contributions: new-total-contributions,
              available-balance: (+ (get available-balance fund) available-amount),
              emergency-reserve: (+ (get emergency-reserve fund) emergency-reserve)
            })
          )
          
          ;; Update or create contributor record
          (match (get-shareholder-contribution project-id caller)
            existing-contribution
            (map-set shareholder-contributions
              { project-id: project-id, contributor: caller }
              (merge existing-contribution {
                total-contributed: (+ (get total-contributed existing-contribution) amount),
                contribution-percentage: (calculate-contribution-percentage 
                  (+ (get total-contributed existing-contribution) amount)
                  new-total-contributions),
                voting-power: (calculate-voting-power contribution-percentage),
                last-contribution: stacks-block-height,
                contribution-count: (+ (get contribution-count existing-contribution) u1)
              })
            )
            ;; Create new contributor record
            (map-set shareholder-contributions
              { project-id: project-id, contributor: caller }
              {
                total-contributed: amount,
                contribution-percentage: contribution-percentage,
                voting-power: (calculate-voting-power contribution-percentage),
                last-contribution: stacks-block-height,
                contribution-count: u1,
                outstanding-obligations: u0
              }
            )
          )
          
          ;; Update global totals
          (var-set next-contribution-id (+ contribution-id u1))
          (var-set total-fund-balance (+ (var-get total-fund-balance) amount))
          
          (ok contribution-id)
        )
      )
      ERR_PROJECT_NOT_FOUND
    )
  )
)

(define-public (submit-maintenance-expense
  (project-id uint)
  (description (string-ascii 256))
  (expense-type (string-ascii 32))
  (requested-amount uint)
  (emergency-expense bool)
)
  (let (
    (expense-id (var-get next-expense-id))
    (caller tx-sender)
    (voting-deadline (+ stacks-block-height VOTING_PERIOD_BLOCKS))
  )
    ;; Input validation
    (asserts! (> requested-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Check if caller is approved contractor or fund manager
    (asserts! (is-fund-manager project-id caller) ERR_UNAUTHORIZED)
    
    ;; Create expense request
    (map-set maintenance-expenses
      { expense-id: expense-id }
      {
        project-id: project-id,
        contractor: caller,
        description: description,
        expense-type: expense-type,
        requested-amount: requested-amount,
        approved-amount: u0,
        submission-date: stacks-block-height,
        voting-deadline: (if emergency-expense 
                            (+ stacks-block-height (/ VOTING_PERIOD_BLOCKS u3)) ;; Shorter voting for emergencies
                            voting-deadline),
        votes-for: u0,
        votes-against: u0,
        total-voting-power: u0,
        status: "pending",
        payment-date: u0,
        emergency-expense: emergency-expense
      }
    )
    
    (var-set next-expense-id (+ expense-id u1))
    (ok expense-id)
  )
)

(define-public (vote-on-expense
  (expense-id uint)
  (approve bool)
  (comments (string-ascii 128))
)
  (let (
    (caller tx-sender)
  )
    ;; Check expense exists and voting is open
    (match (get-expense-info expense-id)
      expense
      (begin
        (asserts! (is-eq (get status expense) "pending") ERR_VOTING_CLOSED)
        (asserts! (> (get voting-deadline expense) stacks-block-height) ERR_VOTING_CLOSED)
        
        ;; Check if already voted
        (asserts! (is-none (get-expense-vote expense-id caller)) ERR_ALREADY_VOTED)
        
        ;; Get voter's power
        (match (get-voting-power (get project-id expense) caller)
          voting-power
          (begin
            (asserts! (> voting-power u0) ERR_UNAUTHORIZED)
            
            ;; Record vote
            (map-set expense-votes
              { expense-id: expense-id, voter: caller }
              {
                vote: approve,
                voting-power: voting-power,
                vote-date: stacks-block-height,
                comments: comments
              }
            )
            
            ;; Update expense vote counts
            (map-set maintenance-expenses
              { expense-id: expense-id }
              (merge expense {
                votes-for: (if approve 
                              (+ (get votes-for expense) voting-power)
                              (get votes-for expense)),
                votes-against: (if (not approve)
                                  (+ (get votes-against expense) voting-power)
                                  (get votes-against expense)),
                total-voting-power: (+ (get total-voting-power expense) voting-power)
              })
            )
            
            (ok true)
          )
          ERR_UNAUTHORIZED
        )
      )
      ERR_EXPENSE_NOT_FOUND
    )
  )
)

(define-public (finalize-expense-voting (expense-id uint))
  (let (
    (caller tx-sender)
  )
    ;; Check expense exists
    (match (get-expense-info expense-id)
      expense
      (begin
        (asserts! (is-eq (get status expense) "pending") ERR_VOTING_CLOSED)
        (asserts! (<= (get voting-deadline expense) stacks-block-height) ERR_VOTING_CLOSED)
        
        ;; Check if quorum reached and approved
        (let (
          (project-id (get project-id expense))
          (total-votes (+ (get votes-for expense) (get votes-against expense)))
          (approved (and (has-quorum (get total-voting-power expense) project-id)
                        (is-approved (get votes-for expense) total-votes)))
        )
          ;; Update expense status
          (map-set maintenance-expenses
            { expense-id: expense-id }
            (merge expense {
              status: (if approved "approved" "rejected"),
              approved-amount: (if approved (get requested-amount expense) u0)
            })
          )
          
          ;; If approved, reserve funds
          (if approved
            (match (get-project-fund project-id)
              fund
              (map-set project-funds
                { project-id: project-id }
                (merge fund {
                  available-balance: (- (get available-balance fund) (get requested-amount expense)),
                  reserved-balance: (+ (get reserved-balance fund) (get requested-amount expense))
                })
              )
              false
            )
            true
          )
          
          (ok approved)
        )
      )
      ERR_EXPENSE_NOT_FOUND
    )
  )
)

(define-public (pay-contractor (expense-id uint))
  (let (
    (caller tx-sender)
  )
    ;; Only admin or fund manager can authorize payments
    (match (get-expense-info expense-id)
      expense
      (begin
        (asserts! (is-eq (get status expense) "approved") ERR_UNAUTHORIZED)
        (asserts! (is-eq (get payment-date expense) u0) ERR_ALREADY_PAID)
        
        (let (
          (project-id (get project-id expense))
          (contractor (get contractor expense))
          (amount (get approved-amount expense))
        )
          ;; Check authorization
          (asserts! (or (is-contract-admin caller) (is-fund-manager project-id caller)) ERR_UNAUTHORIZED)
          
          ;; Process payment
          (try! (stx-transfer? amount (var-get contract-admin) contractor))
          
          ;; Update expense record
          (map-set maintenance-expenses
            { expense-id: expense-id }
            (merge expense {
              status: "paid",
              payment-date: stacks-block-height
            })
          )
          
          ;; Update fund balances
          (match (get-project-fund project-id)
            fund
            (map-set project-funds
              { project-id: project-id }
              (merge fund {
                reserved-balance: (- (get reserved-balance fund) amount),
                total-expenses-paid: (+ (get total-expenses-paid fund) amount),
                last-maintenance: stacks-block-height
              })
            )
            false
          )
          
          (ok amount)
        )
      )
      ERR_EXPENSE_NOT_FOUND
    )
  )
)

(define-public (register-contractor
  (contractor-address principal)
  (name (string-ascii 64))
  (specialization (string-ascii 64))
  (certification (string-ascii 32))
  (emergency-contact bool)
)
  (let (
    (contractor-id (var-get next-contractor-id))
    (caller tx-sender)
  )
    ;; Only admin can register contractors
    (asserts! (is-contract-admin caller) ERR_UNAUTHORIZED)
    
    ;; Create contractor record
    (map-set approved-contractors
      { contractor-id: contractor-id }
      {
        contractor-address: contractor-address,
        name: name,
        specialization: specialization,
        certification: certification,
        approval-date: stacks-block-height,
        total-work-completed: u0,
        performance-rating: u5000, ;; Start with 50/100 rating
        active: true,
        emergency-contact: emergency-contact
      }
    )
    
    (var-set next-contractor-id (+ contractor-id u1))
    (ok contractor-id)
  )
)

(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) ERR_UNAUTHORIZED)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)

;; Helper function to get approved contractors (placeholder)
(define-private (get-approved-contractors (project-id uint))
  (list) ;; Simplified - would be enhanced with proper contractor tracking
)

