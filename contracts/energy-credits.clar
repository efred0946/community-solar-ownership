;; energy-credits
;; Smart contract for managing energy production credits in community solar projects
;; Handles credit distribution, trading, and redemption

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u500))
(define-constant ERR_INSUFFICIENT_CREDITS (err u501))
(define-constant ERR_INVALID_AMOUNT (err u502))
(define-constant ERR_CREDIT_NOT_FOUND (err u503))
(define-constant ERR_TRADE_FAILED (err u504))
(define-constant ERR_PROJECT_NOT_FOUND (err u505))
(define-constant ERR_ALREADY_DISTRIBUTED (err u506))
(define-constant ERR_INVALID_PERIOD (err u507))
(define-constant ERR_TRADE_EXPIRED (err u508))
(define-constant CREDITS_PER_KWH u1000) ;; 1000 credits per kWh
(define-constant MIN_TRADE_AMOUNT u100) ;; Minimum 100 credits for trading
(define-constant CREDIT_EXPIRY_BLOCKS u144000) ;; ~100 days at 10min blocks
(define-constant UTILITY_RATE_PER_KWH u150000) ;; 0.15 STX per kWh

;; Data Variables
(define-data-var next-period-id uint u1)
(define-data-var next-trade-id uint u1)
(define-data-var total-credits-issued uint u0)
(define-data-var total-energy-generated uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Data Maps
(define-map energy-production-periods
  { period-id: uint }
  {
    project-id: uint,
    start-date: uint,
    end-date: uint,
    total-kwh-generated: uint,
    credits-issued: uint,
    utility-rate: uint,
    distribution-completed: bool,
    verification-hash: (string-ascii 64),
    meter-reading: uint
  }
)

(define-map shareholder-credits
  { project-id: uint, owner: principal }
  {
    total-credits: uint,
    available-credits: uint,
    redeemed-credits: uint,
    credits-earned-lifetime: uint,
    last-distribution: uint,
    expiry-date: uint
  }
)

(define-map credit-distributions
  { period-id: uint, recipient: principal }
  {
    credits-allocated: uint,
    ownership-percentage: uint,
    distribution-date: uint,
    kwh-share: uint,
    cash-value: uint
  }
)

(define-map credit-trades
  { trade-id: uint }
  {
    seller: principal,
    buyer: (optional principal),
    project-id: uint,
    credits-amount: uint,
    price-per-credit: uint,
    total-price: uint,
    expiry-date: uint,
    status: (string-ascii 16),
    creation-date: uint,
    completion-date: uint
  }
)

(define-map utility-settlements
  { settlement-id: uint }
  {
    project-id: uint,
    period-id: uint,
    kwh-sold: uint,
    rate-per-kwh: uint,
    total-payment: uint,
    settlement-date: uint,
    utility-company: (string-ascii 64),
    payment-status: (string-ascii 16)
  }
)

(define-map credit-redemptions
  { redemption-id: uint }
  {
    redeemer: principal,
    project-id: uint,
    credits-redeemed: uint,
    redemption-type: (string-ascii 32),
    cash-value: uint,
    redemption-date: uint,
    status: (string-ascii 16),
    utility-credit: bool
  }
)

;; Private Functions
(define-private (is-contract-admin (user principal))
  (is-eq user (var-get contract-admin))
)

(define-private (calculate-credits-from-kwh (kwh uint))
  (* kwh CREDITS_PER_KWH)
)

(define-private (calculate-cash-value (credits uint))
  (/ (* credits UTILITY_RATE_PER_KWH) CREDITS_PER_KWH)
)

(define-private (calculate-proportional-credits (total-credits uint) (ownership-percentage uint))
  (/ (* total-credits ownership-percentage) u10000)
)

(define-private (is-credit-expired (expiry-date uint))
  (> stacks-block-height expiry-date)
)

(define-private (validate-trade-amount (amount uint))
  (>= amount MIN_TRADE_AMOUNT)
)

;; Read-only Functions
(define-read-only (get-production-period (period-id uint))
  (map-get? energy-production-periods { period-id: period-id })
)

(define-read-only (get-shareholder-credits (project-id uint) (owner principal))
  (map-get? shareholder-credits { project-id: project-id, owner: owner })
)

(define-read-only (get-credit-distribution (period-id uint) (recipient principal))
  (map-get? credit-distributions { period-id: period-id, recipient: recipient })
)

(define-read-only (get-trade-info (trade-id uint))
  (map-get? credit-trades { trade-id: trade-id })
)

(define-read-only (get-utility-settlement (settlement-id uint))
  (map-get? utility-settlements { settlement-id: settlement-id })
)

(define-read-only (get-redemption-info (redemption-id uint))
  (map-get? credit-redemptions { redemption-id: redemption-id })
)

(define-read-only (get-total-credits-issued)
  (var-get total-credits-issued)
)

(define-read-only (get-total-energy-generated)
  (var-get total-energy-generated)
)

(define-read-only (calculate-credit-value (credits uint))
  (calculate-cash-value credits)
)

(define-read-only (get-available-credits (project-id uint) (owner principal))
  (match (get-shareholder-credits project-id owner)
    credits
    (if (is-credit-expired (get expiry-date credits))
      u0
      (get available-credits credits)
    )
    u0
  )
)

;; Public Functions
(define-public (record-energy-production
  (project-id uint)
  (start-date uint)
  (end-date uint)
  (kwh-generated uint)
  (verification-hash (string-ascii 64))
  (meter-reading uint)
)
  (let (
    (period-id (var-get next-period-id))
    (caller tx-sender)
    (credits-to-issue (calculate-credits-from-kwh kwh-generated))
  )
    ;; Only admin can record production
    (asserts! (is-contract-admin caller) ERR_UNAUTHORIZED)
    (asserts! (> kwh-generated u0) ERR_INVALID_AMOUNT)
    (asserts! (> end-date start-date) ERR_INVALID_PERIOD)
    
    ;; Create production period record
    (map-set energy-production-periods
      { period-id: period-id }
      {
        project-id: project-id,
        start-date: start-date,
        end-date: end-date,
        total-kwh-generated: kwh-generated,
        credits-issued: credits-to-issue,
        utility-rate: UTILITY_RATE_PER_KWH,
        distribution-completed: false,
        verification-hash: verification-hash,
        meter-reading: meter-reading
      }
    )
    
    ;; Update totals
    (var-set next-period-id (+ period-id u1))
    (var-set total-energy-generated (+ (var-get total-energy-generated) kwh-generated))
    (var-set total-credits-issued (+ (var-get total-credits-issued) credits-to-issue))
    
    (ok period-id)
  )
)

(define-public (distribute-credits-to-shareholder
  (period-id uint)
  (recipient principal)
  (ownership-percentage uint)
)
  (let (
    (caller tx-sender)
  )
    ;; Only admin can distribute credits
    (asserts! (is-contract-admin caller) ERR_UNAUTHORIZED)
    (asserts! (<= ownership-percentage u10000) ERR_INVALID_AMOUNT)
    
    ;; Check production period exists
    (match (get-production-period period-id)
      period
      (begin
        (asserts! (not (get distribution-completed period)) ERR_ALREADY_DISTRIBUTED)
        
        (let (
          (total-credits (get credits-issued period))
          (credits-to-allocate (calculate-proportional-credits total-credits ownership-percentage))
          (kwh-share (calculate-proportional-credits (get total-kwh-generated period) ownership-percentage))
          (cash-value (calculate-cash-value credits-to-allocate))
          (project-id (get project-id period))
        )
          ;; Record distribution
          (map-set credit-distributions
            { period-id: period-id, recipient: recipient }
            {
              credits-allocated: credits-to-allocate,
              ownership-percentage: ownership-percentage,
              distribution-date: stacks-block-height,
              kwh-share: kwh-share,
              cash-value: cash-value
            }
          )
          
          ;; Update shareholder credits
          (match (get-shareholder-credits project-id recipient)
            existing-credits
            (map-set shareholder-credits
              { project-id: project-id, owner: recipient }
              (merge existing-credits {
                total-credits: (+ (get total-credits existing-credits) credits-to-allocate),
                available-credits: (+ (get available-credits existing-credits) credits-to-allocate),
                credits-earned-lifetime: (+ (get credits-earned-lifetime existing-credits) credits-to-allocate),
                last-distribution: stacks-block-height,
                expiry-date: (+ stacks-block-height CREDIT_EXPIRY_BLOCKS)
              })
            )
            ;; Create new credit account
            (map-set shareholder-credits
              { project-id: project-id, owner: recipient }
              {
                total-credits: credits-to-allocate,
                available-credits: credits-to-allocate,
                redeemed-credits: u0,
                credits-earned-lifetime: credits-to-allocate,
                last-distribution: stacks-block-height,
                expiry-date: (+ stacks-block-height CREDIT_EXPIRY_BLOCKS)
              }
            )
          )
          
          (ok credits-to-allocate)
        )
      )
      ERR_PROJECT_NOT_FOUND
    )
  )
)

(define-public (create-credit-trade
  (project-id uint)
  (credits-amount uint)
  (price-per-credit uint)
  (expiry-blocks uint)
)
  (let (
    (trade-id (var-get next-trade-id))
    (caller tx-sender)
    (total-price (* credits-amount price-per-credit))
    (expiry-date (+ stacks-block-height expiry-blocks))
  )
    ;; Input validation
    (asserts! (validate-trade-amount credits-amount) ERR_INVALID_AMOUNT)
    (asserts! (> price-per-credit u0) ERR_INVALID_AMOUNT)
    
    ;; Check seller has sufficient credits
    (match (get-shareholder-credits project-id caller)
      credits
      (begin
        (asserts! (>= (get available-credits credits) credits-amount) ERR_INSUFFICIENT_CREDITS)
        (asserts! (not (is-credit-expired (get expiry-date credits))) ERR_TRADE_EXPIRED)
        
        ;; Create trade listing
        (map-set credit-trades
          { trade-id: trade-id }
          {
            seller: caller,
            buyer: none,
            project-id: project-id,
            credits-amount: credits-amount,
            price-per-credit: price-per-credit,
            total-price: total-price,
            expiry-date: expiry-date,
            status: "active",
            creation-date: stacks-block-height,
            completion-date: u0
          }
        )
        
        ;; Reserve credits (reduce available amount)
        (map-set shareholder-credits
          { project-id: project-id, owner: caller }
          (merge credits {
            available-credits: (- (get available-credits credits) credits-amount)
          })
        )
        
        (var-set next-trade-id (+ trade-id u1))
        (ok trade-id)
      )
      ERR_INSUFFICIENT_CREDITS
    )
  )
)

(define-public (execute-credit-trade (trade-id uint))
  (let (
    (caller tx-sender)
  )
    ;; Check trade exists and is active
    (match (get-trade-info trade-id)
      trade
      (begin
        (asserts! (is-eq (get status trade) "active") ERR_TRADE_FAILED)
        (asserts! (> (get expiry-date trade) stacks-block-height) ERR_TRADE_EXPIRED)
        (asserts! (not (is-eq caller (get seller trade))) ERR_TRADE_FAILED)
        
        ;; Process payment
        (try! (stx-transfer? (get total-price trade) caller (get seller trade)))
        
        ;; Transfer credits to buyer
        (let (
          (project-id (get project-id trade))
          (credits-amount (get credits-amount trade))
          (seller (get seller trade))
        )
          ;; Update seller credits (already reserved, so reduce total)
          (match (get-shareholder-credits project-id seller)
            seller-credits
            (map-set shareholder-credits
              { project-id: project-id, owner: seller }
              (merge seller-credits {
                total-credits: (- (get total-credits seller-credits) credits-amount)
              })
            )
            false
          )
          
          ;; Update buyer credits
          (match (get-shareholder-credits project-id caller)
            buyer-credits
            (map-set shareholder-credits
              { project-id: project-id, owner: caller }
              (merge buyer-credits {
                total-credits: (+ (get total-credits buyer-credits) credits-amount),
                available-credits: (+ (get available-credits buyer-credits) credits-amount)
              })
            )
            ;; Create new buyer account
            (map-set shareholder-credits
              { project-id: project-id, owner: caller }
              {
                total-credits: credits-amount,
                available-credits: credits-amount,
                redeemed-credits: u0,
                credits-earned-lifetime: u0,
                last-distribution: u0,
                expiry-date: (+ stacks-block-height CREDIT_EXPIRY_BLOCKS)
              }
            )
          )
          
          ;; Update trade status
          (map-set credit-trades
            { trade-id: trade-id }
            (merge trade {
              buyer: (some caller),
              status: "completed",
              completion-date: stacks-block-height
            })
          )
          
          (ok true)
        )
      )
      ERR_TRADE_FAILED
    )
  )
)

(define-public (redeem-credits
  (project-id uint)
  (credits-amount uint)
  (redemption-type (string-ascii 32))
)
  (let (
    (caller tx-sender)
    (cash-value (calculate-cash-value credits-amount))
  )
    ;; Input validation
    (asserts! (> credits-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Check available credits
    (match (get-shareholder-credits project-id caller)
      credits
      (begin
        (asserts! (>= (get available-credits credits) credits-amount) ERR_INSUFFICIENT_CREDITS)
        (asserts! (not (is-credit-expired (get expiry-date credits))) ERR_TRADE_EXPIRED)
        
        ;; Process cash redemption if applicable
        (if (is-eq redemption-type "cash")
          (try! (stx-transfer? cash-value (var-get contract-admin) caller))
          true
        )
        
        ;; Update credit balance
        (map-set shareholder-credits
          { project-id: project-id, owner: caller }
          (merge credits {
            available-credits: (- (get available-credits credits) credits-amount),
            redeemed-credits: (+ (get redeemed-credits credits) credits-amount)
          })
        )
        
        (ok credits-amount)
      )
      ERR_CREDIT_NOT_FOUND
    )
  )
)

(define-public (cancel-credit-trade (trade-id uint))
  (let (
    (caller tx-sender)
  )
    ;; Check trade ownership and status
    (match (get-trade-info trade-id)
      trade
      (begin
        (asserts! (is-eq caller (get seller trade)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status trade) "active") ERR_TRADE_FAILED)
        
        ;; Return reserved credits to seller
        (let (
          (project-id (get project-id trade))
          (credits-amount (get credits-amount trade))
        )
          (match (get-shareholder-credits project-id caller)
            credits
            (map-set shareholder-credits
              { project-id: project-id, owner: caller }
              (merge credits {
                available-credits: (+ (get available-credits credits) credits-amount)
              })
            )
            false
          )
        )
        
        ;; Update trade status
        (map-set credit-trades
          { trade-id: trade-id }
          (merge trade {
            status: "cancelled",
            completion-date: stacks-block-height
          })
        )
        
        (ok true)
      )
      ERR_TRADE_FAILED
    )
  )
)

(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) ERR_UNAUTHORIZED)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)

