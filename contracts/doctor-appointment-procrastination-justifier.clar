;; title: doctor-appointment-procrastination-justifier
;; version: 1.0.0
;; summary: Provides compelling reasons why concerning symptoms are probably nothing and can wait
;; description: This contract manages symptom minimization, excuse generation, and health procrastination tracking

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-SEVERITY (err u201))
(define-constant ERR-SYMPTOM-NOT-FOUND (err u202))
(define-constant ERR-EXCUSE-NOT-FOUND (err u203))
(define-constant ERR-APPOINTMENT-NOT-FOUND (err u204))
(define-constant ERR-ALREADY-JUSTIFIED (err u205))
(define-constant ERR-SEVERITY-TOO-HIGH (err u206))
(define-constant ERR-DIAGNOSIS-NOT-FOUND (err u207))
(define-constant ERR-USER-NOT-FOUND (err u208))
(define-constant ERR-INVALID-CONFIDENCE (err u209))
(define-constant ERR-MAX-JUSTIFICATIONS-REACHED (err u210))

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var total-justifications uint u0)
(define-data-var global-denial-factor uint u75)
(define-data-var hypochondriac-mode bool false)
(define-data-var next-symptom-id uint u1)
(define-data-var next-excuse-id uint u1)
(define-data-var next-appointment-id uint u1)
(define-data-var next-diagnosis-id uint u1)

;; data maps
;; Define symptom tracking
(define-map symptoms
  { user: principal, symptom-id: uint }
  {
    description: (string-ascii 256),
    severity: uint,
    duration-days: uint,
    anxiety-level: uint,
    is-ignored: bool,
    first-noticed: uint,
    justification-count: uint,
    self-diagnosis: (string-ascii 128)
  }
)

;; Define excuse generation system
(define-map medical-excuses
  { excuse-id: uint }
  {
    excuse-text: (string-ascii 512),
    confidence-rating: uint,
    usage-count: uint,
    symptom-category: (string-ascii 64),
    denial-strength: uint
  }
)

;; Define appointment avoidance tracking
(define-map appointment-avoidance
  { user: principal, appointment-id: uint }
  {
    symptom-ids: (list 10 uint),
    scheduled-date: uint,
    postpone-count: uint,
    final-excuse: (string-ascii 256),
    anxiety-reduction: uint,
    is-cancelled: bool,
    last-postponed: uint
  }
)

;; Define self-diagnosis database
(define-map self-diagnoses
  { diagnosis-id: uint }
  {
    condition-name: (string-ascii 128),
    webmd-confidence: uint,
    severity-rating: uint,
    treatment-suggestion: (string-ascii 256),
    doctor-avoidance-score: uint
  }
)

;; Define user procrastination profiles
(define-map user-profiles
  { user: principal }
  {
    total-symptoms-ignored: uint,
    total-appointments-avoided: uint,
    hypochondriac-rating: uint,
    denial-effectiveness: uint,
    last-doctor-visit: uint,
    procrastination-streak: uint
  }
)

;; public functions
;; Initialize user profile
(define-public (initialize-user-profile)
  (let
    (
      (current-user tx-sender)
    )
    (if (is-none (map-get? user-profiles { user: current-user }))
      (begin
        (map-set user-profiles
          { user: current-user }
          {
            total-symptoms-ignored: u0,
            total-appointments-avoided: u0,
            hypochondriac-rating: u50,
            denial-effectiveness: u75,
            last-doctor-visit: (- stacks-block-height u5000),
            procrastination-streak: u0
          }
        )
        (ok "User profile initialized successfully")
      )
      (ok "User profile already exists")
    )
  )
)

;; Log a new symptom to potentially ignore
(define-public (log-symptom (description (string-ascii 256)) (severity uint) (duration-days uint))
  (let
    (
      (current-user tx-sender)
      (symptom-id (var-get next-symptom-id))
      (anxiety (+ (* severity u10) duration-days))
    )
    (asserts! (<= severity u100) ERR-INVALID-SEVERITY)
    
    (map-set symptoms
      { user: current-user, symptom-id: symptom-id }
      {
        description: description,
        severity: severity,
        duration-days: duration-days,
        anxiety-level: anxiety,
        is-ignored: false,
        first-noticed: stacks-block-height,
        justification-count: u0,
        self-diagnosis: "probably-nothing"
      }
    )
    
    (var-set next-symptom-id (+ symptom-id u1))
    (ok symptom-id)
  )
)

;; Generate excuse for ignoring symptom
(define-public (generate-excuse (symptom-id uint) (excuse-type (string-ascii 64)))
  (let
    (
      (current-user tx-sender)
      (symptom (unwrap! (map-get? symptoms { user: current-user, symptom-id: symptom-id }) ERR-SYMPTOM-NOT-FOUND))
      (new-excuse-id (var-get next-excuse-id))
      (base-confidence (var-get global-denial-factor))
      (severity (get severity symptom))
      (confidence (if (< severity u30) 
                    (+ base-confidence u20) 
                    (if (> severity u70) 
                      (- base-confidence u30) 
                      base-confidence)))
    )
    (asserts! (< (get justification-count symptom) u5) ERR-MAX-JUSTIFICATIONS-REACHED)
    (asserts! (<= severity u80) ERR-SEVERITY-TOO-HIGH)
    
    (map-set medical-excuses
      { excuse-id: new-excuse-id }
      {
        excuse-text: "It's probably just stress, dehydration, or lack of sleep",
        confidence-rating: confidence,
        usage-count: u0,
        symptom-category: excuse-type,
        denial-strength: (+ confidence (mod stacks-block-height u25))
      }
    )
    
    ;; Update symptom with justification
    (map-set symptoms
      { user: current-user, symptom-id: symptom-id }
      (merge symptom { 
        justification-count: (+ (get justification-count symptom) u1),
        is-ignored: true
      })
    )
    
    (var-set next-excuse-id (+ new-excuse-id u1))
    (var-set total-justifications (+ (var-get total-justifications) u1))
    (ok new-excuse-id)
  )
)

;; Schedule appointment avoidance
(define-public (schedule-appointment-avoidance (symptom-ids (list 10 uint)) (scheduled-date uint))
  (let
    (
      (current-user tx-sender)
      (appointment-id (var-get next-appointment-id))
      (profile (unwrap! (map-get? user-profiles { user: current-user }) ERR-USER-NOT-FOUND))
    )
    (asserts! (> scheduled-date stacks-block-height) (err u211))
    
    (map-set appointment-avoidance
      { user: current-user, appointment-id: appointment-id }
      {
        symptom-ids: symptom-ids,
        scheduled-date: scheduled-date,
        postpone-count: u0,
        final-excuse: "I'm feeling much better now, probably don't need it",
        anxiety-reduction: u0,
        is-cancelled: false,
        last-postponed: stacks-block-height
      }
    )
    
    (var-set next-appointment-id (+ appointment-id u1))
    (ok appointment-id)
  )
)

;; Postpone appointment with excuse
(define-public (postpone-appointment (appointment-id uint) (excuse (string-ascii 256)))
  (let
    (
      (current-user tx-sender)
      (appointment (unwrap! (map-get? appointment-avoidance { user: current-user, appointment-id: appointment-id }) ERR-APPOINTMENT-NOT-FOUND))
      (new-postpone-count (+ (get postpone-count appointment) u1))
      (anxiety-relief (* new-postpone-count u15))
      (profile (unwrap! (map-get? user-profiles { user: current-user }) ERR-USER-NOT-FOUND))
    )
    (asserts! (not (get is-cancelled appointment)) (err u212))
    (asserts! (< (get postpone-count appointment) u10) (err u213))
    
    ;; Update appointment with postponement
    (map-set appointment-avoidance
      { user: current-user, appointment-id: appointment-id }
      (merge appointment {
        postpone-count: new-postpone-count,
        final-excuse: excuse,
        anxiety-reduction: anxiety-relief,
        last-postponed: stacks-block-height
      })
    )
    
    ;; Update user profile
    (map-set user-profiles
      { user: current-user }
      (merge profile {
        total-appointments-avoided: (+ (get total-appointments-avoided profile) u1),
        procrastination-streak: (+ (get procrastination-streak profile) u1)
      })
    )
    
    (ok "Appointment successfully postponed")
  )
)

;; Perform self-diagnosis to avoid doctor
(define-public (perform-self-diagnosis (symptom-id uint) (webmd-search (string-ascii 128)))
  (let
    (
      (current-user tx-sender)
      (symptom (unwrap! (map-get? symptoms { user: current-user, symptom-id: symptom-id }) ERR-SYMPTOM-NOT-FOUND))
      (diagnosis-id (var-get next-diagnosis-id))
      (confidence (if (> (get severity symptom) u50) u30 u80))
      (avoidance-score (+ (* confidence u2) (mod stacks-block-height u50)))
    )
    ;; Create self-diagnosis entry
    (map-set self-diagnoses
      { diagnosis-id: diagnosis-id }
      {
        condition-name: webmd-search,
        webmd-confidence: confidence,
        severity-rating: (get severity symptom),
        treatment-suggestion: "drink more water and get better sleep",
        doctor-avoidance-score: avoidance-score
      }
    )
    
    ;; Update symptom with self-diagnosis
    (map-set symptoms
      { user: current-user, symptom-id: symptom-id }
      (merge symptom { self-diagnosis: webmd-search })
    )
    
    (var-set next-diagnosis-id (+ diagnosis-id u1))
    (ok diagnosis-id)
  )
)

;; Use excuse to justify procrastination
(define-public (use-excuse (excuse-id uint) (symptom-id uint))
  (let
    (
      (current-user tx-sender)
      (excuse (unwrap! (map-get? medical-excuses { excuse-id: excuse-id }) ERR-EXCUSE-NOT-FOUND))
      (symptom (unwrap! (map-get? symptoms { user: current-user, symptom-id: symptom-id }) ERR-SYMPTOM-NOT-FOUND))
      (profile (unwrap! (map-get? user-profiles { user: current-user }) ERR-USER-NOT-FOUND))
      (effectiveness (get denial-strength excuse))
    )
    ;; Update excuse usage
    (map-set medical-excuses
      { excuse-id: excuse-id }
      (merge excuse { usage-count: (+ (get usage-count excuse) u1) })
    )
    
    ;; Update user profile with increased denial effectiveness
    (map-set user-profiles
      { user: current-user }
      (merge profile {
        total-symptoms-ignored: (+ (get total-symptoms-ignored profile) u1),
        denial-effectiveness: (if (< (get denial-effectiveness profile) u95)
                                (+ (get denial-effectiveness profile) u5)
                                u100)
      })
    )
    
    (ok "Excuse successfully applied - symptom ignored")
  )
)

;; Cancel appointment permanently
(define-public (cancel-appointment (appointment-id uint) (final-reason (string-ascii 256)))
  (let
    (
      (current-user tx-sender)
      (appointment (unwrap! (map-get? appointment-avoidance { user: current-user, appointment-id: appointment-id }) ERR-APPOINTMENT-NOT-FOUND))
      (profile (unwrap! (map-get? user-profiles { user: current-user }) ERR-USER-NOT-FOUND))
    )
    (asserts! (not (get is-cancelled appointment)) (err u214))
    
    ;; Mark appointment as cancelled
    (map-set appointment-avoidance
      { user: current-user, appointment-id: appointment-id }
      (merge appointment {
        is-cancelled: true,
        final-excuse: final-reason,
        anxiety-reduction: u100
      })
    )
    
    ;; Update profile with successful avoidance
    (map-set user-profiles
      { user: current-user }
      (merge profile {
        total-appointments-avoided: (+ (get total-appointments-avoided profile) u1),
        procrastination-streak: (+ (get procrastination-streak profile) u1)
      })
    )
    
    (ok "Appointment successfully cancelled - Health responsibility avoided")
  )
)

;; Activate hypochondriac mode for maximum anxiety
(define-public (activate-hypochondriac-mode)
  (let
    (
      (current-user tx-sender)
      (profile (unwrap! (map-get? user-profiles { user: current-user }) ERR-USER-NOT-FOUND))
    )
    (asserts! (> (get total-symptoms-ignored profile) u10) (err u215))
    
    (var-set hypochondriac-mode true)
    (var-set global-denial-factor u25)
    
    (map-set user-profiles
      { user: current-user }
      (merge profile { hypochondriac-rating: u100 })
    )
    
    (ok "Hypochondriac mode activated - Maximum health anxiety achieved")
  )
)

;; read only functions
(define-read-only (get-symptom (user principal) (symptom-id uint))
  (map-get? symptoms { user: user, symptom-id: symptom-id })
)

(define-read-only (get-medical-excuse (excuse-id uint))
  (map-get? medical-excuses { excuse-id: excuse-id })
)

(define-read-only (get-appointment (user principal) (appointment-id uint))
  (map-get? appointment-avoidance { user: user, appointment-id: appointment-id })
)

(define-read-only (get-self-diagnosis (diagnosis-id uint))
  (map-get? self-diagnoses { diagnosis-id: diagnosis-id })
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-global-stats)
  {
    total-justifications: (var-get total-justifications),
    denial-factor: (var-get global-denial-factor),
    hypochondriac-mode: (var-get hypochondriac-mode)
  }
)

(define-read-only (calculate-procrastination-score (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles { user: user }) (some u0)))
    )
    (some (+ 
      (* (get total-symptoms-ignored profile) u10)
      (* (get total-appointments-avoided profile) u25)
      (get procrastination-streak profile)
    ))
  )
)

(define-read-only (is-hypochondriac-mode)
  (var-get hypochondriac-mode)
)
