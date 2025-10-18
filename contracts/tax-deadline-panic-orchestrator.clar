;; title: tax-deadline-panic-orchestrator
;; version: 1.0.0
;; summary: Converts simple form-filling into months-long anxiety spiral about financial ruin
;; description: This contract manages panic levels, procrastination tracking, and anxiety amplification for tax-related tasks

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PANIC-LEVEL (err u101))
(define-constant ERR-TASK-NOT-FOUND (err u102))
(define-constant ERR-TASK-ALREADY-EXISTS (err u103))
(define-constant ERR-DEADLINE-PASSED (err u104))
(define-constant ERR-INSUFFICIENT-STRESS (err u105))
(define-constant ERR-TASK-ALREADY-AVOIDED (err u106))
(define-constant ERR-EXCUSE-NOT-FOUND (err u107))
(define-constant ERR-SESSION-NOT-FOUND (err u108))
(define-constant ERR-PANIC-NOT-INITIALIZED (err u109))
(define-constant ERR-STATS-NOT-FOUND (err u110))

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var total-panic-sessions uint u0)
(define-data-var global-anxiety-multiplier uint u100)
(define-data-var emergency-mode bool false)
(define-data-var next-task-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var next-excuse-id uint u1)

;; data maps
;; Define panic levels mapping
(define-map panic-levels
  { user: principal }
  {
    current-level: uint,
    max-level: uint,
    stress-points: uint,
    last-update: uint,
    procrastination-streak: uint
  }
)

;; Define tax tasks mapping
(define-map tax-tasks
  { user: principal, task-id: uint }
  {
    description: (string-ascii 256),
    deadline: uint,
    panic-factor: uint,
    complexity-score: uint,
    is-avoided: bool,
    created-at: uint,
    avoidance-count: uint
  }
)

;; Define procrastination records
(define-map procrastination-records
  { user: principal, session-id: uint }
  {
    start-time: uint,
    duration: uint,
    anxiety-generated: uint,
    excuses-used: uint,
    panic-threshold-reached: bool
  }
)

;; Define excuse database
(define-map excuse-library
  { excuse-id: uint }
  {
    excuse-text: (string-ascii 512),
    effectiveness-rating: uint,
    usage-count: uint,
    stress-reduction: uint
  }
)

;; public functions
;; Initialize panic levels for a user
(define-public (initialize-panic-system)
  (let
    (
      (current-user tx-sender)
    )
    (if (is-none (map-get? panic-levels { user: current-user }))
      (begin
        (map-set panic-levels
          { user: current-user }
          {
            current-level: u0,
            max-level: u0,
            stress-points: u0,
            last-update: stacks-block-height,
            procrastination-streak: u0
          }
        )
        (ok "Panic system initialized successfully")
      )
      (ok "Panic system already initialized")
    )
  )
)

;; Add a new tax task to avoid
(define-public (add-tax-task (description (string-ascii 256)) (deadline uint) (panic-factor uint))
  (let
    (
      (current-user tx-sender)
      (task-id (var-get next-task-id))
      (complexity (+ panic-factor (mod stacks-block-height u10)))
    )
    (asserts! (<= panic-factor u100) ERR-INVALID-PANIC-LEVEL)
    (asserts! (> deadline stacks-block-height) ERR-DEADLINE-PASSED)
    
    (map-set tax-tasks
      { user: current-user, task-id: task-id }
      {
        description: description,
        deadline: deadline,
        panic-factor: panic-factor,
        complexity-score: complexity,
        is-avoided: false,
        created-at: stacks-block-height,
        avoidance-count: u0
      }
    )
    
    (var-set next-task-id (+ task-id u1))
    (ok task-id)
  )
)

;; Initiate panic mode for a specific task
(define-public (initiate-panic (task-id uint) (intensity uint))
  (let
    (
      (current-user tx-sender)
      (task (unwrap! (map-get? tax-tasks { user: current-user, task-id: task-id }) ERR-TASK-NOT-FOUND))
      (current-panic (default-to 
        { current-level: u0, max-level: u0, stress-points: u0, last-update: u0, procrastination-streak: u0 }
        (map-get? panic-levels { user: current-user })))
      (new-level (+ (get current-level current-panic) intensity))
      (stress-multiplier (get panic-factor task))
      (total-stress (+ (get stress-points current-panic) (* intensity stress-multiplier)))
    )
    (asserts! (<= intensity u50) ERR-INVALID-PANIC-LEVEL)
    (asserts! (not (get is-avoided task)) ERR-TASK-ALREADY-AVOIDED)
    
    ;; Update panic levels
    (map-set panic-levels
      { user: current-user }
      {
        current-level: new-level,
        max-level: (if (> new-level (get max-level current-panic)) new-level (get max-level current-panic)),
        stress-points: total-stress,
        last-update: stacks-block-height,
        procrastination-streak: (+ (get procrastination-streak current-panic) u1)
      }
    )
    
    ;; Update total panic sessions
    (var-set total-panic-sessions (+ (var-get total-panic-sessions) u1))
    
    (if (> new-level u80)
      (var-set emergency-mode true)
      true
    )
    
    (ok new-level)
  )
)

;; Start a procrastination session
(define-public (start-procrastination-session (task-id uint))
  (let
    (
      (current-user tx-sender)
      (session-id (var-get next-session-id))
      (task (unwrap! (map-get? tax-tasks { user: current-user, task-id: task-id }) ERR-TASK-NOT-FOUND))
    )
    ;; Record the start of procrastination
    (map-set procrastination-records
      { user: current-user, session-id: session-id }
      {
        start-time: stacks-block-height,
        duration: u0,
        anxiety-generated: u0,
        excuses-used: u0,
        panic-threshold-reached: false
      }
    )
    
    ;; Mark task as avoided
    (map-set tax-tasks
      { user: current-user, task-id: task-id }
      (merge task { is-avoided: true, avoidance-count: (+ (get avoidance-count task) u1) })
    )
    
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

;; Add excuse to the library
(define-public (add-excuse (excuse-text (string-ascii 512)) (effectiveness uint))
  (let
    (
      (excuse-id (var-get next-excuse-id))
    )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (<= effectiveness u100) ERR-INVALID-PANIC-LEVEL)
    
    (map-set excuse-library
      { excuse-id: excuse-id }
      {
        excuse-text: excuse-text,
        effectiveness-rating: effectiveness,
        usage-count: u0,
        stress-reduction: (/ effectiveness u5)
      }
    )
    
    (var-set next-excuse-id (+ excuse-id u1))
    (ok excuse-id)
  )
)

;; Use an excuse from the library
(define-public (use-excuse (excuse-id uint) (session-id uint))
  (let
    (
      (current-user tx-sender)
      (excuse (unwrap! (map-get? excuse-library { excuse-id: excuse-id }) ERR-EXCUSE-NOT-FOUND))
      (session (unwrap! (map-get? procrastination-records { user: current-user, session-id: session-id }) ERR-SESSION-NOT-FOUND))
      (current-panic (unwrap! (map-get? panic-levels { user: current-user }) ERR-PANIC-NOT-INITIALIZED))
      (stress-reduction (get stress-reduction excuse))
      (new-stress (if (> (get stress-points current-panic) stress-reduction)
                    (- (get stress-points current-panic) stress-reduction)
                    u0))
    )
    ;; Update excuse usage
    (map-set excuse-library
      { excuse-id: excuse-id }
      (merge excuse { usage-count: (+ (get usage-count excuse) u1) })
    )
    
    ;; Update session with excuse usage
    (map-set procrastination-records
      { user: current-user, session-id: session-id }
      (merge session { excuses-used: (+ (get excuses-used session) u1) })
    )
    
    ;; Reduce stress temporarily
    (map-set panic-levels
      { user: current-user }
      (merge current-panic { stress-points: new-stress })
    )
    
    (ok "Excuse applied successfully")
  )
)

;; Calculate avoidance penalty based on deadline proximity
(define-public (calculate-avoidance-penalty (task-id uint))
  (let
    (
      (current-user tx-sender)
      (task (unwrap! (map-get? tax-tasks { user: current-user, task-id: task-id }) ERR-TASK-NOT-FOUND))
      (deadline (get deadline task))
      (blocks-remaining (if (> deadline stacks-block-height) (- deadline stacks-block-height) u0))
      (panic-factor (get panic-factor task))
      (avoidance-count (get avoidance-count task))
      (penalty (* (* panic-factor avoidance-count) (if (< blocks-remaining u10) u10 u1)))
    )
    (ok penalty)
  )
)

;; Emergency panic mode activation
(define-public (activate-emergency-panic)
  (let
    (
      (current-user tx-sender)
      (current-panic (unwrap! (map-get? panic-levels { user: current-user }) ERR-PANIC-NOT-INITIALIZED))
    )
    (asserts! (> (get stress-points current-panic) u500) ERR-INSUFFICIENT-STRESS)
    
    (var-set emergency-mode true)
    (var-set global-anxiety-multiplier (* (var-get global-anxiety-multiplier) u2))
    
    (map-set panic-levels
      { user: current-user }
      (merge current-panic {
        current-level: u100,
        stress-points: (* (get stress-points current-panic) u2)
      })
    )
    
    (ok "Emergency panic mode activated - Maximum anxiety achieved")
  )
)

;; read only functions
(define-read-only (get-panic-level (user principal))
  (map-get? panic-levels { user: user })
)

(define-read-only (get-tax-task (user principal) (task-id uint))
  (map-get? tax-tasks { user: user, task-id: task-id })
)

(define-read-only (get-procrastination-session (user principal) (session-id uint))
  (map-get? procrastination-records { user: user, session-id: session-id })
)

(define-read-only (get-excuse (excuse-id uint))
  (map-get? excuse-library { excuse-id: excuse-id })
)

(define-read-only (get-global-stats)
  {
    total-panic-sessions: (var-get total-panic-sessions),
    anxiety-multiplier: (var-get global-anxiety-multiplier),
    emergency-mode: (var-get emergency-mode)
  }
)

(define-read-only (is-emergency-mode)
  (var-get emergency-mode)
)
