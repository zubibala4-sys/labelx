;; LabelX AI Microtask Platform
;; A decentralized platform for crowdsourced training data labeling
;; Workers can complete microtasks and get rewarded, while requesters can get high-quality labeled data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-task-completed (err u105))
(define-constant err-task-expired (err u106))
(define-constant err-already-submitted (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-consensus-not-reached (err u109))

;; Task status constants
(define-constant status-open u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-disputed u4)
(define-constant status-cancelled u5)

;; Submission status constants
(define-constant submission-pending u1)
(define-constant submission-approved u2)
(define-constant submission-rejected u3)

;; Data Variables
(define-data-var next-task-id uint u1)
(define-data-var next-submission-id uint u1)
(define-data-var platform-fee-rate uint u50) ;; 0.5% (50/10000)
(define-data-var min-consensus-required uint u3) ;; Minimum submissions needed for consensus
(define-data-var reward-pool uint u0)

;; Data Maps

;; Task structure
(define-map tasks
  { task-id: uint }
  {
    requester: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    reward-per-task: uint,
    total-budget: uint,
    max-submissions: uint,
    current-submissions: uint,
    consensus-threshold: uint,
    expiry-block: uint,
    status: uint,
    created-at: uint,
    category: (string-ascii 50),
    difficulty-level: uint, ;; 1-5 scale
    required-accuracy: uint, ;; percentage (0-100)
    data-hash: (string-ascii 64) ;; SHA256 hash of task data
  }
)

;; Task submission structure
(define-map submissions
  { submission-id: uint }
  {
    task-id: uint,
    worker: principal,
    result-hash: (string-ascii 64),
    confidence-score: uint, ;; 0-100
    submitted-at: uint,
    status: uint,
    reviewer: (optional principal),
    review-score: uint, ;; 0-100
    bonus-earned: uint
  }
)

;; Worker profile and statistics
(define-map worker-profiles
  { worker: principal }
  {
    total-tasks-completed: uint,
    total-earnings: uint,
    accuracy-rating: uint, ;; 0-100
    reputation-score: uint, ;; 0-1000
    specialization: (string-ascii 50),
    joined-at: uint,
    is-verified: bool,
    total-submissions: uint,
    approved-submissions: uint
  }
)

;; Requester profile and statistics
(define-map requester-profiles
  { requester: principal }
  {
    total-tasks-posted: uint,
    total-spent: uint,
    rating: uint, ;; 0-100
    joined-at: uint,
    active-tasks: uint,
    completed-tasks: uint
  }
)

;; Task assignments to track who's working on what
(define-map task-assignments
  { task-id: uint, worker: principal }
  { assigned-at: uint, deadline: uint, status: uint }
)

;; Consensus tracking for task results
(define-map task-consensus
  { task-id: uint }
  {
    total-submissions: uint,
    consensus-result: (optional (string-ascii 64)),
    consensus-confidence: uint,
    consensus-reached: bool,
    final-reward-distributed: bool
  }
)

;; Worker earnings tracking
(define-map worker-earnings
  { worker: principal, task-id: uint }
  { amount: uint, claimed: bool, earned-at: uint }
)

;; Platform statistics
(define-map platform-stats
  { key: (string-ascii 20) }
  { value: uint }
)

;; Public Functions

;; Initialize platform statistics
(define-public (initialize-platform)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set platform-stats { key: "total-tasks" } { value: u0 })
    (map-set platform-stats { key: "total-workers" } { value: u0 })
    (map-set platform-stats { key: "total-volume" } { value: u0 })
    (ok true)
  )
)

;; Create a new labeling task
(define-public (create-task 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (reward-per-task uint)
  (max-submissions uint)
  (expiry-blocks uint)
  (category (string-ascii 50))
  (difficulty-level uint)
  (required-accuracy uint)
  (data-hash (string-ascii 64))
)
  (let (
    (task-id (var-get next-task-id))
    (total-budget (* reward-per-task max-submissions))
    (platform-fee (/ (* total-budget (var-get platform-fee-rate)) u10000))
    (total-cost (+ total-budget platform-fee))
    (current-block stacks-block-height)
    (expiry-block (+ current-block expiry-blocks))
  )
    (asserts! (and (> reward-per-task u0) (> max-submissions u0)) err-invalid-params)
    (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) err-invalid-params)
    (asserts! (<= required-accuracy u100) err-invalid-params)
    (asserts! (>= (stx-get-balance tx-sender) total-cost) err-insufficient-funds)
    
    ;; Transfer payment to contract
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Create task
    (map-set tasks
      { task-id: task-id }
      {
        requester: tx-sender,
        title: title,
        description: description,
        reward-per-task: reward-per-task,
        total-budget: total-budget,
        max-submissions: max-submissions,
        current-submissions: u0,
        consensus-threshold: (var-get min-consensus-required),
        expiry-block: expiry-block,
        status: status-open,
        created-at: current-block,
        category: category,
        difficulty-level: difficulty-level,
        required-accuracy: required-accuracy,
        data-hash: data-hash
      }
    )
    
    ;; Initialize consensus tracking
    (map-set task-consensus
      { task-id: task-id }
      {
        total-submissions: u0,
        consensus-result: none,
        consensus-confidence: u0,
        consensus-reached: false,
        final-reward-distributed: false
      }
    )
    
    ;; Update requester profile
    (unwrap-panic (update-requester-profile tx-sender))
    
    ;; Update platform statistics
    (unwrap-panic (update-platform-stats "total-tasks" u1))
    (unwrap-panic (update-platform-stats "total-volume" total-budget))
    
    ;; Increment next task ID
    (var-set next-task-id (+ task-id u1))
    
    (ok task-id)
  )
)

;; Worker registers to work on platform
(define-public (register-worker (specialization (string-ascii 50)))
  (let (
    (current-block stacks-block-height)
  )
    (asserts! (is-none (map-get? worker-profiles { worker: tx-sender })) err-invalid-params)
    
    (map-set worker-profiles
      { worker: tx-sender }
      {
        total-tasks-completed: u0,
        total-earnings: u0,
        accuracy-rating: u100, ;; Start with perfect rating
        reputation-score: u100, ;; Start with base reputation
        specialization: specialization,
        joined-at: current-block,
        is-verified: false,
        total-submissions: u0,
        approved-submissions: u0
      }
    )
    
    (unwrap-panic (update-platform-stats "total-workers" u1))
    (ok true)
  )
)

;; Submit work for a task
(define-public (submit-work 
  (task-id uint)
  (result-hash (string-ascii 64))
  (confidence-score uint)
)
  (let (
    (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    (submission-id (var-get next-submission-id))
    (current-block stacks-block-height)
    (worker-profile (unwrap! (map-get? worker-profiles { worker: tx-sender }) err-unauthorized))
  )
    ;; Validation checks
    (asserts! (is-eq (get status task) status-open) err-invalid-status)
    (asserts! (< current-block (get expiry-block task)) err-task-expired)
    (asserts! (< (get current-submissions task) (get max-submissions task)) err-task-completed)
    (asserts! (<= confidence-score u100) err-invalid-params)
    (asserts! (is-none (map-get? task-assignments { task-id: task-id, worker: tx-sender })) err-already-submitted)
    
    ;; Create submission
    (map-set submissions
      { submission-id: submission-id }
      {
        task-id: task-id,
        worker: tx-sender,
        result-hash: result-hash,
        confidence-score: confidence-score,
        submitted-at: current-block,
        status: submission-pending,
        reviewer: none,
        review-score: u0,
        bonus-earned: u0
      }
    )
    
    ;; Create task assignment
    (map-set task-assignments
      { task-id: task-id, worker: tx-sender }
      { assigned-at: current-block, deadline: (get expiry-block task), status: submission-pending }
    )
    
    ;; Update task submission count
    (map-set tasks
      { task-id: task-id }
      (merge task { current-submissions: (+ (get current-submissions task) u1) })
    )
    
    ;; Update worker profile
    (map-set worker-profiles
      { worker: tx-sender }
      (merge worker-profile { total-submissions: (+ (get total-submissions worker-profile) u1) })
    )
    
    ;; Increment submission ID
    (var-set next-submission-id (+ submission-id u1))
    
    ;; Check if we can process consensus
    (try! (check-and-process-consensus task-id))
    
    (ok submission-id)
  )
)

;; Process consensus for a task (called automatically)
(define-private (check-and-process-consensus (task-id uint))
  (let (
    (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    (consensus-data (unwrap! (map-get? task-consensus { task-id: task-id }) err-not-found))
  )
    (if (and 
        (>= (get current-submissions task) (get consensus-threshold task))
        (not (get consensus-reached consensus-data))
      )
      (begin
        ;; Mark consensus as reached (simplified - in real implementation would analyze submissions)
        (map-set task-consensus
          { task-id: task-id }
          (merge consensus-data 
            { consensus-reached: true, consensus-confidence: u85 }
          )
        )
        
        ;; Update task status to completed
        (map-set tasks
          { task-id: task-id }
          (merge task { status: status-completed })
        )
        
        ;; Distribute rewards
        (distribute-task-rewards task-id)
      )
      (ok true)
    )
  )
)

;; Distribute rewards to workers (simplified implementation)
(define-private (distribute-task-rewards (task-id uint))
  (let (
    (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    (reward-per-worker (get reward-per-task task))
  )
    ;; In a real implementation, this would iterate through all submissions
    ;; and distribute rewards based on quality and consensus
    ;; For now, we'll just mark the reward pool as available
    (var-set reward-pool (+ (var-get reward-pool) (get total-budget task)))
    (ok true)
  )
)

;; Claim earned rewards
(define-public (claim-rewards (task-id uint))
  (let (
    (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    (assignment (unwrap! (map-get? task-assignments { task-id: task-id, worker: tx-sender }) err-not-found))
    (earnings (map-get? worker-earnings { worker: tx-sender, task-id: task-id }))
    (worker-profile (unwrap! (map-get? worker-profiles { worker: tx-sender }) err-unauthorized))
  )
    (asserts! (is-eq (get status task) status-completed) err-invalid-status)
    
    (match earnings
      reward-info
      (begin
        (asserts! (not (get claimed reward-info)) err-already-submitted)
        ;; Transfer reward to worker
        (try! (as-contract (stx-transfer? (get amount reward-info) tx-sender tx-sender)))
        
        ;; Mark as claimed
        (map-set worker-earnings
          { worker: tx-sender, task-id: task-id }
          (merge reward-info { claimed: true })
        )
        
        ;; Update worker profile
        (map-set worker-profiles
          { worker: tx-sender }
          (merge worker-profile 
            { 
              total-earnings: (+ (get total-earnings worker-profile) (get amount reward-info)),
              total-tasks-completed: (+ (get total-tasks-completed worker-profile) u1),
              approved-submissions: (+ (get approved-submissions worker-profile) u1)
            }
          )
        )
        
        (ok (get amount reward-info))
      )
      ;; Create earnings record if doesn't exist (simplified)
      (let ((reward-amount (get reward-per-task task)))
        (map-set worker-earnings
          { worker: tx-sender, task-id: task-id }
          { amount: reward-amount, claimed: true, earned-at: stacks-block-height }
        )
        
        (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
        (ok reward-amount)
      )
    )
  )
)

;; Cancel a task (only by requester)
(define-public (cancel-task (task-id uint))
  (let (
    (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get requester task)) err-unauthorized)
    (asserts! (is-eq (get status task) status-open) err-invalid-status)
    
    ;; Update task status
    (map-set tasks
      { task-id: task-id }
      (merge task { status: status-cancelled })
    )
    
    ;; Refund remaining budget to requester
    (let ((refund-amount (get total-budget task)))
      (try! (as-contract (stx-transfer? refund-amount tx-sender (get requester task))))
      (ok refund-amount)
    )
  )
)

;; Update platform fee (only owner)
(define-public (update-platform-fee (new-fee-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-rate u1000) err-invalid-params) ;; Max 10%
    (var-set platform-fee-rate new-fee-rate)
    (ok true)
  )
)

;; Read-only Functions

;; Get task details
(define-read-only (get-task (task-id uint))
  (map-get? tasks { task-id: task-id })
)

;; Get submission details
(define-read-only (get-submission (submission-id uint))
  (map-get? submissions { submission-id: submission-id })
)

;; Get worker profile
(define-read-only (get-worker-profile (worker principal))
  (map-get? worker-profiles { worker: worker })
)

;; Get requester profile
(define-read-only (get-requester-profile (requester principal))
  (map-get? requester-profiles { requester: requester })
)

;; Get task assignment
(define-read-only (get-task-assignment (task-id uint) (worker principal))
  (map-get? task-assignments { task-id: task-id, worker: worker })
)

;; Get task consensus status
(define-read-only (get-task-consensus (task-id uint))
  (map-get? task-consensus { task-id: task-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats (key (string-ascii 20)))
  (map-get? platform-stats { key: key })
)

;; Get current task ID
(define-read-only (get-current-task-id)
  (var-get next-task-id)
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

;; Check if task is active
(define-read-only (is-task-active (task-id uint))
  (match (map-get? tasks { task-id: task-id })
    task
    (and 
      (is-eq (get status task) status-open)
      (< stacks-block-height (get expiry-block task))
      (< (get current-submissions task) (get max-submissions task))
    )
    false
  )
)

;; Private Helper Functions

;; Update requester profile
(define-private (update-requester-profile (requester principal))
  (let (
    (current-profile (map-get? requester-profiles { requester: requester }))
  )
    (match current-profile
      profile
      (begin
        (map-set requester-profiles
          { requester: requester }
          (merge profile 
            { 
              total-tasks-posted: (+ (get total-tasks-posted profile) u1),
              active-tasks: (+ (get active-tasks profile) u1)
            }
          )
        )
        (ok true)
      )
      ;; Create new profile
      (begin
        (map-set requester-profiles
          { requester: requester }
          {
            total-tasks-posted: u1,
            total-spent: u0,
            rating: u100,
            joined-at: stacks-block-height,
            active-tasks: u1,
            completed-tasks: u0
          }
        )
        (ok true)
      )
    )
  )
)

;; Update platform statistics
(define-private (update-platform-stats (key (string-ascii 20)) (increment uint))
  (let (
    (current-value (default-to u0 (get value (map-get? platform-stats { key: key }))))
  )
    (map-set platform-stats
      { key: key }
      { value: (+ current-value increment) }
    )
    (ok true)
  )
)

