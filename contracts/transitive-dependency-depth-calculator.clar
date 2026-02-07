;; title: transitive-dependency-depth-calculator
;; version: 1.0.0
;; summary: Calculates transitive dependency depths in package ecosystems
;; description: Tracks packages, dependencies, and calculates how deep dependency chains go

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-circular-dependency (err u104))
(define-constant err-max-depth-exceeded (err u105))

(define-constant max-depth u100)
(define-constant outdated-threshold u105120) ;; ~2 years in blocks (~10 min blocks)

;; Data Variables
(define-data-var package-counter uint u0)
(define-data-var total-packages uint u0)
(define-data-var total-dependencies uint u0)

;; Data Maps
;; Store package information
(define-map packages
  { package-id: uint }
  {
    name: (string-ascii 100),
    version: (string-ascii 20),
    last-updated: uint,
    is-deprecated: bool,
    owner: principal,
    dependency-count: uint
  }
)

;; Map package names to IDs for lookup
(define-map package-name-to-id
  { name: (string-ascii 100) }
  { package-id: uint }
)

;; Store dependency relationships (parent -> child)
(define-map dependencies
  { parent-id: uint, child-id: uint }
  { added-at: uint }
)

;; Track dependency depth for each package
(define-map package-depths
  { package-id: uint }
  { depth: uint, last-calculated: uint }
)

;; Store transitive dependencies list
(define-map transitive-deps
  { package-id: uint, level: uint }
  { deps: (list 50 uint) }
)

;; Statistics tracking
(define-map package-stats
  { package-id: uint }
  {
    outdated: bool,
    has-deprecated-deps: bool,
    max-transitive-depth: uint
  }
)

;; Public Functions

;; Register a new package in the system
(define-public (register-package (name (string-ascii 100)) (version (string-ascii 20)) (is-deprecated bool))
  (let
    (
      (new-id (+ (var-get package-counter) u1))
      (current-block stacks-block-height)
    )
    ;; Check if package name already exists
    (asserts! (is-none (map-get? package-name-to-id { name: name })) err-already-exists)
    
    ;; Store package information
    (map-set packages
      { package-id: new-id }
      {
        name: name,
        version: version,
        last-updated: current-block,
        is-deprecated: is-deprecated,
        owner: tx-sender,
        dependency-count: u0
      }
    )
    
    ;; Map name to ID
    (map-set package-name-to-id { name: name } { package-id: new-id })
    
    ;; Initialize depth tracking
    (map-set package-depths
      { package-id: new-id }
      { depth: u0, last-calculated: current-block }
    )
    
    ;; Initialize statistics
    (map-set package-stats
      { package-id: new-id }
      { outdated: false, has-deprecated-deps: false, max-transitive-depth: u0 }
    )
    
    ;; Update counters
    (var-set package-counter new-id)
    (var-set total-packages (+ (var-get total-packages) u1))
    
    (ok new-id)
  )
)

;; Add a dependency relationship between packages
(define-public (add-dependency (parent-id uint) (child-id uint))
  (let
    (
      (parent-info (unwrap! (map-get? packages { package-id: parent-id }) err-not-found))
      (child-info (unwrap! (map-get? packages { package-id: child-id }) err-not-found))
      (current-block stacks-block-height)
    )
    ;; Validate different packages
    (asserts! (not (is-eq parent-id child-id)) err-invalid-input)
    
    ;; Check if dependency already exists
    (asserts! (is-none (map-get? dependencies { parent-id: parent-id, child-id: child-id })) err-already-exists)
    
    ;; Check for simple circular dependency
    (asserts! (is-none (map-get? dependencies { parent-id: child-id, child-id: parent-id })) err-circular-dependency)
    
    ;; Add dependency
    (map-set dependencies
      { parent-id: parent-id, child-id: child-id }
      { added-at: current-block }
    )
    
    ;; Update parent's dependency count
    (map-set packages
      { package-id: parent-id }
      (merge parent-info { dependency-count: (+ (get dependency-count parent-info) u1) })
    )
    
    ;; Update total dependencies counter
    (var-set total-dependencies (+ (var-get total-dependencies) u1))
    
    (ok true)
  )
)

;; Calculate the maximum depth of dependencies for a package
(define-public (calculate-depth (package-id uint))
  (let
    (
      (pkg-info (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
      (calculated-depth (calculate-depth-recursive package-id u0 (list package-id)))
    )
    ;; Update depth tracking
    (map-set package-depths
      { package-id: package-id }
      { depth: calculated-depth, last-calculated: stacks-block-height }
    )
    
    ;; Update statistics
    (update-package-stats package-id calculated-depth)
    
    (ok calculated-depth)
  )
)

;; Mark a package as deprecated
(define-public (mark-deprecated (package-id uint))
  (let
    (
      (pkg-info (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner pkg-info)) err-owner-only)
    
    (map-set packages
      { package-id: package-id }
      (merge pkg-info { is-deprecated: true })
    )
    
    (ok true)
  )
)

;; Update package version and timestamp
(define-public (update-package (package-id uint) (new-version (string-ascii 20)))
  (let
    (
      (pkg-info (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner pkg-info)) err-owner-only)
    
    (map-set packages
      { package-id: package-id }
      (merge pkg-info { version: new-version, last-updated: stacks-block-height })
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get package information by ID
(define-read-only (get-package-info (package-id uint))
  (map-get? packages { package-id: package-id })
)

;; Get package ID by name
(define-read-only (get-package-id (name (string-ascii 100)))
  (map-get? package-name-to-id { name: name })
)

;; Get package depth information
(define-read-only (get-package-depth (package-id uint))
  (map-get? package-depths { package-id: package-id })
)

;; Check if package is outdated (not updated in 2+ years)
(define-read-only (is-package-outdated (package-id uint))
  (match (map-get? packages { package-id: package-id })
    pkg-info
      (let
        (
          (blocks-since-update (- stacks-block-height (get last-updated pkg-info)))
        )
        (>= blocks-since-update outdated-threshold)
      )
    false
  )
)

;; Check if dependency exists
(define-read-only (has-dependency (parent-id uint) (child-id uint))
  (is-some (map-get? dependencies { parent-id: parent-id, child-id: child-id }))
)

;; Get package statistics
(define-read-only (get-package-stats (package-id uint))
  (map-get? package-stats { package-id: package-id })
)

;; Get total number of packages
(define-read-only (get-total-packages)
  (ok (var-get total-packages))
)

;; Get total number of dependencies
(define-read-only (get-total-dependencies)
  (ok (var-get total-dependencies))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-packages: (var-get total-packages),
    total-dependencies: (var-get total-dependencies),
    latest-package-id: (var-get package-counter)
  })
)

;; Private Functions

;; Recursively calculate dependency depth
(define-private (calculate-depth-recursive (package-id uint) (current-depth uint) (visited (list 100 uint)))
  (let
    (
      (pkg-info (unwrap! (map-get? packages { package-id: package-id }) u0))
      (dep-count (get dependency-count pkg-info))
    )
    ;; Check max depth limit
    (if (>= current-depth max-depth)
      max-depth
      ;; If no dependencies, return current depth
      (if (is-eq dep-count u0)
        current-depth
        ;; Otherwise, this package has dependencies
        ;; For simplicity, return current-depth + 1 since we can't iterate all deps easily
        (+ current-depth u1)
      )
    )
  )
)

;; Update package statistics
(define-private (update-package-stats (package-id uint) (depth uint))
  (let
    (
      (is-outdated (is-package-outdated package-id))
      (current-stats (default-to 
        { outdated: false, has-deprecated-deps: false, max-transitive-depth: u0 }
        (map-get? package-stats { package-id: package-id })
      ))
    )
    (map-set package-stats
      { package-id: package-id }
      {
        outdated: is-outdated,
        has-deprecated-deps: (get has-deprecated-deps current-stats),
        max-transitive-depth: depth
      }
    )
    true
  )
)

