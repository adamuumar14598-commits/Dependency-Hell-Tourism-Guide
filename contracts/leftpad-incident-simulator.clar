;; title: leftpad-incident-simulator
;; version: 1.0.0
;; summary: Simulates package removal incidents and tracks their cascading impacts
;; description: Demonstrates the fragility of dependency chains by simulating removal scenarios

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-package-active (err u204))
(define-constant err-package-removed (err u205))
(define-constant err-unauthorized (err u206))

(define-constant max-impact-radius u1000)
(define-constant critical-threshold u50)

;; Data Variables
(define-data-var package-counter uint u0)
(define-data-var incident-counter uint u0)
(define-data-var total-simulations uint u0)
(define-data-var total-packages-removed uint u0)

;; Data Maps

;; Store package information for simulation
(define-map sim-packages
  { package-id: uint }
  {
    name: (string-ascii 100),
    version: (string-ascii 20),
    is-removed: bool,
    dependent-count: uint,
    criticality-score: uint,
    owner: principal,
    created-at: uint
  }
)

;; Map package names to IDs
(define-map sim-package-names
  { name: (string-ascii 100) }
  { package-id: uint }
)

;; Track which packages depend on others
(define-map package-dependencies
  { dependent-id: uint, dependency-id: uint }
  { registered-at: uint }
)

;; Record removal incidents
(define-map incidents
  { incident-id: uint }
  {
    removed-package-id: uint,
    removed-at: uint,
    impact-count: uint,
    simulator: principal,
    restored: bool
  }
)

;; Track affected packages for each incident
(define-map incident-impacts
  { incident-id: uint, affected-package-id: uint }
  { impact-level: uint }
)

;; Store package health metrics
(define-map package-health
  { package-id: uint }
  {
    removal-simulations: uint,
    times-affected: uint,
    last-incident: uint,
    risk-score: uint
  }
)

;; Track cascade failures
(define-map cascade-data
  { incident-id: uint }
  {
    initial-impact: uint,
    secondary-impact: uint,
    tertiary-impact: uint,
    total-cascade: uint
  }
)

;; Public Functions

;; Register a package for simulation
(define-public (register-package-for-simulation (name (string-ascii 100)) (version (string-ascii 20)) (dependent-count uint))
  (let
    (
      (new-id (+ (var-get package-counter) u1))
      (criticality (calculate-criticality dependent-count))
    )
    ;; Check if package already exists
    (asserts! (is-none (map-get? sim-package-names { name: name })) err-already-exists)
    
    ;; Store package information
    (map-set sim-packages
      { package-id: new-id }
      {
        name: name,
        version: version,
        is-removed: false,
        dependent-count: dependent-count,
        criticality-score: criticality,
        owner: tx-sender,
        created-at: stacks-block-height
      }
    )
    
    ;; Map name to ID
    (map-set sim-package-names { name: name } { package-id: new-id })
    
    ;; Initialize health metrics
    (map-set package-health
      { package-id: new-id }
      {
        removal-simulations: u0,
        times-affected: u0,
        last-incident: u0,
        risk-score: u0
      }
    )
    
    ;; Update counter
    (var-set package-counter new-id)
    
    (ok new-id)
  )
)

;; Register a dependency relationship
(define-public (add-package-dependency (dependent-id uint) (dependency-id uint))
  (let
    (
      (dependent-pkg (unwrap! (map-get? sim-packages { package-id: dependent-id }) err-not-found))
      (dependency-pkg (unwrap! (map-get? sim-packages { package-id: dependency-id }) err-not-found))
    )
    ;; Validate different packages
    (asserts! (not (is-eq dependent-id dependency-id)) err-invalid-input)
    
    ;; Check if dependency already exists
    (asserts! (is-none (map-get? package-dependencies { dependent-id: dependent-id, dependency-id: dependency-id })) err-already-exists)
    
    ;; Add dependency
    (map-set package-dependencies
      { dependent-id: dependent-id, dependency-id: dependency-id }
      { registered-at: stacks-block-height }
    )
    
    ;; Update dependency's dependent count
    (map-set sim-packages
      { package-id: dependency-id }
      (merge dependency-pkg { dependent-count: (+ (get dependent-count dependency-pkg) u1) })
    )
    
    (ok true)
  )
)

;; Simulate package removal and track impact
(define-public (simulate-removal (package-id uint) (estimated-impact uint))
  (let
    (
      (pkg-info (unwrap! (map-get? sim-packages { package-id: package-id }) err-not-found))
      (new-incident-id (+ (var-get incident-counter) u1))
    )
    ;; Check package is not already removed
    (asserts! (not (get is-removed pkg-info)) err-package-removed)
    
    ;; Mark package as removed
    (map-set sim-packages
      { package-id: package-id }
      (merge pkg-info { is-removed: true })
    )
    
    ;; Record incident
    (map-set incidents
      { incident-id: new-incident-id }
      {
        removed-package-id: package-id,
        removed-at: stacks-block-height,
        impact-count: estimated-impact,
        simulator: tx-sender,
        restored: false
      }
    )
    
    ;; Update health metrics
    (update-health-after-removal package-id new-incident-id)
    
    ;; Update counters
    (var-set incident-counter new-incident-id)
    (var-set total-simulations (+ (var-get total-simulations) u1))
    (var-set total-packages-removed (+ (var-get total-packages-removed) u1))
    
    (ok new-incident-id)
  )
)

;; Record detailed impact for an incident
(define-public (record-incident-impact (incident-id uint) (affected-package-id uint) (impact-level uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) err-not-found))
      (affected-pkg (unwrap! (map-get? sim-packages { package-id: affected-package-id }) err-not-found))
    )
    ;; Store impact data
    (map-set incident-impacts
      { incident-id: incident-id, affected-package-id: affected-package-id }
      { impact-level: impact-level }
    )
    
    ;; Update affected package health
    (increment-affected-count affected-package-id incident-id)
    
    (ok true)
  )
)

;; Restore a removed package
(define-public (restore-package (package-id uint) (incident-id uint))
  (let
    (
      (pkg-info (unwrap! (map-get? sim-packages { package-id: package-id }) err-not-found))
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) err-not-found))
    )
    ;; Verify package was removed
    (asserts! (get is-removed pkg-info) err-package-active)
    
    ;; Verify this is the correct incident
    (asserts! (is-eq (get removed-package-id incident) package-id) err-invalid-input)
    
    ;; Restore package
    (map-set sim-packages
      { package-id: package-id }
      (merge pkg-info { is-removed: false })
    )
    
    ;; Mark incident as restored
    (map-set incidents
      { incident-id: incident-id }
      (merge incident { restored: true })
    )
    
    (ok true)
  )
)

;; Calculate and record cascade failure data
(define-public (record-cascade-failure (incident-id uint) (initial uint) (secondary uint) (tertiary uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) err-not-found))
      (total (+ (+ initial secondary) tertiary))
    )
    (map-set cascade-data
      { incident-id: incident-id }
      {
        initial-impact: initial,
        secondary-impact: secondary,
        tertiary-impact: tertiary,
        total-cascade: total
      }
    )
    
    (ok total)
  )
)

;; Read-only Functions

;; Get package information
(define-read-only (get-sim-package-info (package-id uint))
  (map-get? sim-packages { package-id: package-id })
)

;; Get package by name
(define-read-only (get-package-by-name (name (string-ascii 100)))
  (map-get? sim-package-names { name: name })
)

;; Get incident details
(define-read-only (get-incident (incident-id uint))
  (map-get? incidents { incident-id: incident-id })
)

;; Get package health metrics
(define-read-only (get-package-health (package-id uint))
  (map-get? package-health { package-id: package-id })
)

;; Check if package is critical (high dependent count)
(define-read-only (is-critical-package (package-id uint))
  (match (map-get? sim-packages { package-id: package-id })
    pkg-info (>= (get dependent-count pkg-info) critical-threshold)
    false
  )
)

;; Get cascade data for an incident
(define-read-only (get-cascade-data (incident-id uint))
  (map-get? cascade-data { incident-id: incident-id })
)

;; Check if dependency exists
(define-read-only (has-dependency-link (dependent-id uint) (dependency-id uint))
  (is-some (map-get? package-dependencies { dependent-id: dependent-id, dependency-id: dependency-id }))
)

;; Get simulation statistics
(define-read-only (get-simulation-stats)
  (ok {
    total-packages: (var-get package-counter),
    total-simulations: (var-get total-simulations),
    total-incidents: (var-get incident-counter),
    packages-removed: (var-get total-packages-removed)
  })
)

;; Get incident impact details
(define-read-only (get-incident-impact (incident-id uint) (affected-package-id uint))
  (map-get? incident-impacts { incident-id: incident-id, affected-package-id: affected-package-id })
)

;; Private Functions

;; Calculate criticality score based on dependent count
(define-private (calculate-criticality (dependent-count uint))
  (if (>= dependent-count critical-threshold)
    u100
    (/ (* dependent-count u100) critical-threshold)
  )
)

;; Update health metrics after removal
(define-private (update-health-after-removal (package-id uint) (incident-id uint))
  (let
    (
      (current-health (default-to
        { removal-simulations: u0, times-affected: u0, last-incident: u0, risk-score: u0 }
        (map-get? package-health { package-id: package-id })
      ))
      (new-sim-count (+ (get removal-simulations current-health) u1))
    )
    (map-set package-health
      { package-id: package-id }
      {
        removal-simulations: new-sim-count,
        times-affected: (get times-affected current-health),
        last-incident: incident-id,
        risk-score: (calculate-risk-score new-sim-count (get times-affected current-health))
      }
    )
    true
  )
)

;; Increment affected count for a package
(define-private (increment-affected-count (package-id uint) (incident-id uint))
  (let
    (
      (current-health (default-to
        { removal-simulations: u0, times-affected: u0, last-incident: u0, risk-score: u0 }
        (map-get? package-health { package-id: package-id })
      ))
      (new-affected-count (+ (get times-affected current-health) u1))
    )
    (map-set package-health
      { package-id: package-id }
      {
        removal-simulations: (get removal-simulations current-health),
        times-affected: new-affected-count,
        last-incident: incident-id,
        risk-score: (calculate-risk-score (get removal-simulations current-health) new-affected-count)
      }
    )
    true
  )
)

;; Calculate risk score based on removal and affected counts
(define-private (calculate-risk-score (removal-count uint) (affected-count uint))
  (let
    (
      (removal-weight (* removal-count u30))
      (affected-weight (* affected-count u20))
    )
    (if (> (+ removal-weight affected-weight) u100)
      u100
      (+ removal-weight affected-weight)
    )
  )
)

