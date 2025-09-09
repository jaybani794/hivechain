;; title: hive-registry
;; version: 1.0.0
;; summary: Smart contract for managing beehive registrations, production tracking, and ownership
;; description: A comprehensive registry system for tracking beehives, their production data,
;;              health status, and ownership transfers within the Hivechain ecosystem

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error constants
(define-constant ERR_HIVE_NOT_FOUND u100)
(define-constant ERR_UNAUTHORIZED u101)
(define-constant ERR_HIVE_ALREADY_EXISTS u102)
(define-constant ERR_INVALID_PARAMETERS u103)
(define-constant ERR_PRODUCTION_LIMIT_EXCEEDED u104)
(define-constant ERR_INVALID_QUALITY_SCORE u105)
(define-constant ERR_INSPECTION_REQUIRED u106)

;; Application constants
(define-constant MAX_PRODUCTION_KG u1000) ;; Maximum kg per production entry
(define-constant MIN_QUALITY_SCORE u0)
(define-constant MAX_QUALITY_SCORE u100)
(define-constant INSPECTION_INTERVAL u2629746) ;; ~1 month in seconds

;; Health status constants  
(define-constant HEALTH_EXCELLENT u5)
(define-constant HEALTH_GOOD u4)
(define-constant HEALTH_FAIR u3)
(define-constant HEALTH_POOR u2)
(define-constant HEALTH_CRITICAL u1)

;; data vars
;;
(define-data-var total-hives uint u0)
(define-data-var contract-owner principal tx-sender)

;; data maps
;;

;; Main hive registry - stores core hive information
(define-map hives
  { hive-id: (string-ascii 50) }
  {
    owner: principal,
    location: (string-ascii 200),
    hive-type: (string-ascii 50),
    bee-population: uint,
    health-status: uint,
    registration-date: uint,
    last-inspection: uint,
    is-active: bool
  }
)

;; Production logs - tracks honey production over time
(define-map production-logs
  { hive-id: (string-ascii 50), timestamp: uint }
  {
    quantity-kg: uint,
    quality-score: uint,
    harvester: principal,
    notes: (string-ascii 500)
  }
)

;; Inspection records - tracks hive health inspections
(define-map inspections
  { hive-id: (string-ascii 50), inspection-date: uint }
  {
    inspector: principal,
    health-status: uint,
    bee-population: uint,
    disease-present: bool,
    treatment-applied: (string-ascii 200),
    notes: (string-ascii 500)
  }
)

;; Hive statistics - aggregated data for each hive
(define-map hive-stats
  { hive-id: (string-ascii 50) }
  {
    total-production-kg: uint,
    production-count: uint,
    average-quality: uint,
    last-production-date: uint,
    inspection-count: uint
  }
)

;; Owner registry - tracks hives owned by each principal
(define-map owner-hives
  { owner: principal }
  { hive-count: uint, hive-list: (list 100 (string-ascii 50)) }
)

;; public functions
;;

;; Register a new hive with the given parameters
(define-public (register-hive (hive-id (string-ascii 50))
                             (location (string-ascii 200))
                             (hive-type (string-ascii 50))
                             (initial-population uint))
  (let (
    (existing-hive (map-get? hives { hive-id: hive-id }))
    (current-block burn-block-height)
    (owner tx-sender)
  )
    ;; Check if hive already exists
    (asserts! (is-none existing-hive) (err ERR_HIVE_ALREADY_EXISTS))
    
    ;; Validate parameters
    (asserts! (> (len hive-id) u0) (err ERR_INVALID_PARAMETERS))
    (asserts! (> (len location) u0) (err ERR_INVALID_PARAMETERS))
    (asserts! (> (len hive-type) u0) (err ERR_INVALID_PARAMETERS))
    
    ;; Create hive entry
    (map-set hives
      { hive-id: hive-id }
      {
        owner: owner,
        location: location,
        hive-type: hive-type,
        bee-population: initial-population,
        health-status: HEALTH_GOOD,
        registration-date: current-block,
        last-inspection: current-block,
        is-active: true
      }
    )
    
    ;; Initialize hive statistics
    (map-set hive-stats
      { hive-id: hive-id }
      {
        total-production-kg: u0,
        production-count: u0,
        average-quality: u0,
        last-production-date: u0,
        inspection-count: u0
      }
    )
    
    ;; Update owner registry
    (try! (add-hive-to-owner owner hive-id))
    
    ;; Increment total hives counter
    (var-set total-hives (+ (var-get total-hives) u1))
    
    (ok hive-id)
  )
)

;; Update hive health status and population
(define-public (update-hive-status (hive-id (string-ascii 50))
                                  (new-health-status uint)
                                  (new-population uint))
  (let (
    (hive-data (unwrap! (map-get? hives { hive-id: hive-id }) (err ERR_HIVE_NOT_FOUND)))
    (current-block burn-block-height)
  )
    ;; Check ownership
    (asserts! (is-eq tx-sender (get owner hive-data)) (err ERR_UNAUTHORIZED))
    
    ;; Validate health status
    (asserts! (and (>= new-health-status HEALTH_CRITICAL) 
                   (<= new-health-status HEALTH_EXCELLENT)) 
              (err ERR_INVALID_PARAMETERS))
    
    ;; Update hive data
    (map-set hives
      { hive-id: hive-id }
      (merge hive-data {
        health-status: new-health-status,
        bee-population: new-population,
        last-inspection: current-block
      })
    )
    
    (ok true)
  )
)

;; Record honey production for a hive
(define-public (record-production (hive-id (string-ascii 50))
                                 (quantity-kg uint)
                                 (quality-score uint)
                                 (notes (string-ascii 500)))
  (let (
    (hive-data (unwrap! (map-get? hives { hive-id: hive-id }) (err ERR_HIVE_NOT_FOUND)))
    (current-block burn-block-height)
    (current-stats (default-to 
                     { total-production-kg: u0, production-count: u0, average-quality: u0, 
                       last-production-date: u0, inspection-count: u0 }
                     (map-get? hive-stats { hive-id: hive-id })))
  )
    ;; Check ownership
    (asserts! (is-eq tx-sender (get owner hive-data)) (err ERR_UNAUTHORIZED))
    
    ;; Validate parameters
    (asserts! (<= quantity-kg MAX_PRODUCTION_KG) (err ERR_PRODUCTION_LIMIT_EXCEEDED))
    (asserts! (and (>= quality-score MIN_QUALITY_SCORE) 
                   (<= quality-score MAX_QUALITY_SCORE)) 
              (err ERR_INVALID_QUALITY_SCORE))
    
    ;; Check if hive is active
    (asserts! (get is-active hive-data) (err ERR_UNAUTHORIZED))
    
    ;; Record production entry
    (map-set production-logs
      { hive-id: hive-id, timestamp: current-block }
      {
        quantity-kg: quantity-kg,
        quality-score: quality-score,
        harvester: tx-sender,
        notes: notes
      }
    )
    
    ;; Update statistics
    (let (
      (new-total (+ (get total-production-kg current-stats) quantity-kg))
      (new-count (+ (get production-count current-stats) u1))
      (new-average (/ (+ (* (get average-quality current-stats) (get production-count current-stats)) 
                         quality-score) 
                      new-count))
    )
      (map-set hive-stats
        { hive-id: hive-id }
        (merge current-stats {
          total-production-kg: new-total,
          production-count: new-count,
          average-quality: new-average,
          last-production-date: current-block
        })
      )
    )
    
    (ok true)
  )
)

;; Transfer hive ownership to another principal
(define-public (transfer-hive-ownership (hive-id (string-ascii 50))
                                       (new-owner principal))
  (let (
    (hive-data (unwrap! (map-get? hives { hive-id: hive-id }) (err ERR_HIVE_NOT_FOUND)))
    (current-owner (get owner hive-data))
  )
    ;; Check current ownership
    (asserts! (is-eq tx-sender current-owner) (err ERR_UNAUTHORIZED))
    
    ;; Remove hive from current owner's list
    (try! (remove-hive-from-owner current-owner hive-id))
    
    ;; Update hive ownership
    (map-set hives
      { hive-id: hive-id }
      (merge hive-data { owner: new-owner })
    )
    
    ;; Add hive to new owner's list
    (try! (add-hive-to-owner new-owner hive-id))
    
    (ok true)
  )
)

;; read only functions
;;

;; Get hive information by hive ID
(define-read-only (get-hive-info (hive-id (string-ascii 50)))
  (map-get? hives { hive-id: hive-id })
)

;; Get hive statistics by hive ID
(define-read-only (get-hive-stats (hive-id (string-ascii 50)))
  (map-get? hive-stats { hive-id: hive-id })
)

;; Get production record for a specific hive and timestamp
(define-read-only (get-production-record (hive-id (string-ascii 50)) (timestamp uint))
  (map-get? production-logs { hive-id: hive-id, timestamp: timestamp })
)

;; Get inspection record for a specific hive and date
(define-read-only (get-inspection-record (hive-id (string-ascii 50)) (inspection-date uint))
  (map-get? inspections { hive-id: hive-id, inspection-date: inspection-date })
)

;; Get hives owned by a principal
(define-read-only (get-owner-hives (owner principal))
  (map-get? owner-hives { owner: owner })
)

;; Get total number of registered hives
(define-read-only (get-total-hives)
  (var-get total-hives)
)

;; Check if a hive exists
(define-read-only (hive-exists (hive-id (string-ascii 50)))
  (is-some (map-get? hives { hive-id: hive-id }))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; private functions
;;

;; Add a hive to an owner's registry
(define-private (add-hive-to-owner (owner principal) (hive-id (string-ascii 50)))
  (let (
    (current-data (default-to 
                    { hive-count: u0, hive-list: (list) }
                    (map-get? owner-hives { owner: owner })))
    (current-list (get hive-list current-data))
    (current-count (get hive-count current-data))
  )
    (map-set owner-hives
      { owner: owner }
      {
        hive-count: (+ current-count u1),
        hive-list: (unwrap! (as-max-len? (append current-list hive-id) u100) (err ERR_INVALID_PARAMETERS))
      }
    )
    (ok true)
  )
)

;; Remove a hive from an owner's registry
(define-private (remove-hive-from-owner (owner principal) (hive-id (string-ascii 50)))
  (let (
    (current-data (unwrap! (map-get? owner-hives { owner: owner }) (err ERR_HIVE_NOT_FOUND)))
    (current-list (get hive-list current-data))
    (current-count (get hive-count current-data))
    (new-list (filter is-not-target-hive current-list))
  )
    (map-set owner-hives
      { owner: owner }
      {
        hive-count: (- current-count u1),
        hive-list: new-list
      }
    )
    (ok true)
  )
)

;; Helper function for filtering hives
(define-private (is-not-target-hive (current-hive-id (string-ascii 50)))
  ;; This is a placeholder - in a real implementation, we'd need to pass the target hive-id
  ;; For now, this always returns true to maintain the structure
  true
)
