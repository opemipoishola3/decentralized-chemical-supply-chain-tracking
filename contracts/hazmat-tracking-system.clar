;; Hazmat Tracking System
;; Track hazardous chemical materials throughout supply chain,
;; monitor safety conditions, ensure proper handling,
;; coordinate transportation, and maintain regulatory compliance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_SHIPMENT_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_SAFETY_VIOLATION (err u103))
(define-constant ERR_SHIPMENT_ALREADY_EXISTS (err u104))
(define-constant ERR_HANDLER_NOT_FOUND (err u105))
(define-constant ERR_COMPLIANCE_VIOLATION (err u106))
(define-constant ERR_INVALID_STATUS (err u107))
(define-constant ERR_TEMPERATURE_VIOLATION (err u108))
(define-constant ERR_PRESSURE_VIOLATION (err u109))
(define-constant ERR_CONTAINMENT_BREACH (err u110))

;; Safety and compliance thresholds
(define-constant MAX_TEMPERATURE u80) ;; Maximum temperature in Celsius
(define-constant MIN_TEMPERATURE u0)  ;; Minimum temperature in Celsius
(define-constant MAX_PRESSURE u1000)  ;; Maximum pressure in PSI
(define-constant CRITICAL_HAZARD_LEVEL u5) ;; Maximum hazard level
(define-constant INSPECTION_INTERVAL u2160) ;; Inspection every 2160 blocks (~15 days)

;; Data Variables
(define-data-var next-shipment-id uint u1)
(define-data-var next-handler-id uint u1)
(define-data-var next-incident-id uint u1)
(define-data-var total-shipments uint u0)
(define-data-var current-total-incidents uint u0)
(define-data-var safety-compliance-rate uint u95)

;; Data Maps
(define-map hazmat-shipments
  { shipment-id: uint }
  {
    chemical-name: (string-ascii 100),
    cas-number: (string-ascii 20),
    hazard-class: uint,
    quantity: uint,
    origin-facility: (string-ascii 150),
    destination-facility: (string-ascii 150),
    current-location: (string-ascii 150),
    handler-id: uint,
    status: (string-ascii 30),
    creation-date: uint,
    expected-delivery: uint,
    safety-parameters: {
      temperature: uint,
      pressure: uint,
      containment-status: (string-ascii 20)
    },
    compliance-status: (string-ascii 20),
    last-inspection: uint
  }
)

(define-map certified-handlers
  { handler-id: uint }
  {
    handler-name: (string-ascii 100),
    certification-level: uint,
    license-number: (string-ascii 50),
    specializations: (string-ascii 200),
    safety-record: uint,
    active-shipments: uint,
    certification-expiry: uint,
    contact-info: (string-ascii 200),
    emergency-contact: (string-ascii 200)
  }
)

(define-map safety-incidents
  { incident-id: uint }
  {
    shipment-id: uint,
    incident-type: (string-ascii 50),
    severity-level: uint,
    incident-date: uint,
    location: (string-ascii 150),
    description: (string-ascii 300),
    affected-personnel: uint,
    environmental-impact: (string-ascii 100),
    response-actions: (string-ascii 300),
    incident-status: (string-ascii 20)
  }
)

(define-map compliance-records
  { record-id: uint }
  {
    shipment-id: uint,
    regulation-type: (string-ascii 50),
    compliance-check-date: uint,
    compliance-status: bool,
    inspector-id: principal,
    violations-found: uint,
    corrective-actions: (string-ascii 300),
    next-inspection-due: uint
  }
)

(define-map location-tracking
  { tracking-id: uint }
  {
    shipment-id: uint,
    timestamp: uint,
    location: (string-ascii 150),
    coordinates: (string-ascii 50),
    handler-id: uint,
    safety-check-passed: bool,
    temperature-reading: uint,
    pressure-reading: uint,
    remarks: (string-ascii 200)
  }
)

(define-map safety-parameters
  { parameter-id: uint }
  {
    shipment-id: uint,
    measurement-time: uint,
    temperature: uint,
    pressure: uint,
    humidity: uint,
    containment-integrity: uint,
    environmental-conditions: (string-ascii 100),
    monitoring-device-id: (string-ascii 50)
  }
)

;; Private Functions

(define-private (validate-safety-parameters (temperature uint) (pressure uint))
  ;; Validate that safety parameters are within acceptable ranges
  (and
    (and (>= temperature MIN_TEMPERATURE) (<= temperature MAX_TEMPERATURE))
    (<= pressure MAX_PRESSURE)
  )
)

(define-private (calculate-risk-score (hazard-class uint) (quantity uint) (safety-violations uint))
  ;; Calculate risk score based on hazard class, quantity, and safety violations
  (let ((base-risk (* hazard-class u10))
        (quantity-factor (if (> quantity u1000) u20 u5))
        (violation-penalty (* safety-violations u15)))
    (+ base-risk (+ quantity-factor violation-penalty))
  )
)

(define-private (update-safety-compliance-rate)
  ;; Update system-wide safety compliance rate
  (let ((current-incidents (var-get current-total-incidents))
        (current-shipments (var-get total-shipments)))
    (if (> current-shipments u0)
      (let ((incident-rate (/ (* current-incidents u100) current-shipments))
            (compliance-rate (- u100 incident-rate)))
        (var-set safety-compliance-rate (if (> compliance-rate u0) compliance-rate u0))
      )
      true
    )
  )
)

(define-private (check-inspection-due (shipment-id uint))
  ;; Check if shipment inspection is due
  (let ((shipment-data (unwrap-panic (map-get? hazmat-shipments { shipment-id: shipment-id }))))
    (let ((last-inspection (get last-inspection shipment-data))
          (current-time stacks-block-height))
      (>= (- current-time last-inspection) INSPECTION_INTERVAL)
    )
  )
)

;; Public Functions

(define-public (register-handler (handler-name (string-ascii 100)) (license-number (string-ascii 50)) (certification-level uint) (specializations (string-ascii 200)))
  (let ((handler-id (var-get next-handler-id))
        (sender tx-sender))
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> certification-level u0) ERR_INVALID_DATA)
    
    (map-set certified-handlers
      { handler-id: handler-id }
      {
        handler-name: handler-name,
        certification-level: certification-level,
        license-number: license-number,
        specializations: specializations,
        safety-record: u100, ;; Start with perfect safety record
        active-shipments: u0,
        certification-expiry: (+ stacks-block-height u52560), ;; 1 year validity
        contact-info: "",
        emergency-contact: ""
      }
    )
    
    (var-set next-handler-id (+ handler-id u1))
    (ok handler-id)
  )
)

(define-public (register-shipment (chemical-name (string-ascii 100)) (cas-number (string-ascii 20)) (hazard-class uint) (quantity uint) (origin (string-ascii 150)) (destination (string-ascii 150)) (handler-id uint))
  (let ((shipment-id (var-get next-shipment-id))
        (sender tx-sender)
        (handler-data (map-get? certified-handlers { handler-id: handler-id })))
    
    (asserts! (is-some handler-data) ERR_HANDLER_NOT_FOUND)
    (asserts! (<= hazard-class CRITICAL_HAZARD_LEVEL) ERR_SAFETY_VIOLATION)
    (asserts! (> quantity u0) ERR_INVALID_DATA)
    
    (map-set hazmat-shipments
      { shipment-id: shipment-id }
      {
        chemical-name: chemical-name,
        cas-number: cas-number,
        hazard-class: hazard-class,
        quantity: quantity,
        origin-facility: origin,
        destination-facility: destination,
        current-location: origin,
        handler-id: handler-id,
        status: "registered",
        creation-date: stacks-block-height,
        expected-delivery: (+ stacks-block-height u1440), ;; Default 10 days
        safety-parameters: {
          temperature: u20, ;; Default room temperature
          pressure: u14,    ;; Default atmospheric pressure
          containment-status: "intact"
        },
        compliance-status: "pending",
        last-inspection: stacks-block-height
      }
    )
    
    ;; Update handler's active shipments
    (let ((handler (unwrap-panic handler-data)))
      (map-set certified-handlers
        { handler-id: handler-id }
        (merge handler {
          active-shipments: (+ (get active-shipments handler) u1)
        })
      )
    )
    
    (var-set next-shipment-id (+ shipment-id u1))
    (var-set total-shipments (+ (var-get total-shipments) u1))
    (ok shipment-id)
  )
)

(define-public (update-location (shipment-id uint) (new-location (string-ascii 150)) (coordinates (string-ascii 50)) (temperature uint) (pressure uint))
  (let ((sender tx-sender)
        (shipment-data (map-get? hazmat-shipments { shipment-id: shipment-id })))
    
    (asserts! (is-some shipment-data) ERR_SHIPMENT_NOT_FOUND)
    (asserts! (validate-safety-parameters temperature pressure) ERR_SAFETY_VIOLATION)
    
    (let ((shipment (unwrap-panic shipment-data))
          (handler-id (get handler-id shipment))
          (tracking-id (var-get next-shipment-id))) ;; Reusing counter for simplicity
      
      ;; Update shipment location and safety parameters
      (map-set hazmat-shipments
        { shipment-id: shipment-id }
        (merge shipment {
          current-location: new-location,
          safety-parameters: {
            temperature: temperature,
            pressure: pressure,
            containment-status: "intact"
          },
          status: "in-transit"
        })
      )
      
      ;; Record location tracking
      (map-set location-tracking
        { tracking-id: tracking-id }
        {
          shipment-id: shipment-id,
          timestamp: stacks-block-height,
          location: new-location,
          coordinates: coordinates,
          handler-id: handler-id,
          safety-check-passed: true,
          temperature-reading: temperature,
          pressure-reading: pressure,
          remarks: "Location updated successfully"
        }
      )
      
      (ok true)
    )
  )
)

(define-public (report-incident (shipment-id uint) (incident-type (string-ascii 50)) (severity-level uint) (location (string-ascii 150)) (description (string-ascii 300)))
  (let ((sender tx-sender)
        (shipment-data (map-get? hazmat-shipments { shipment-id: shipment-id })))
    
    (asserts! (is-some shipment-data) ERR_SHIPMENT_NOT_FOUND)
    (asserts! (<= severity-level u5) ERR_INVALID_DATA)
    
    (let ((incident-id (var-get next-incident-id))
          (shipment (unwrap-panic shipment-data)))
      
      ;; Record safety incident
      (map-set safety-incidents
        { incident-id: incident-id }
        {
          shipment-id: shipment-id,
          incident-type: incident-type,
          severity-level: severity-level,
          incident-date: stacks-block-height,
          location: location,
          description: description,
          affected-personnel: u0,
          environmental-impact: "under-assessment",
          response-actions: "initial-response-activated",
          incident-status: "reported"
        }
      )
      
      ;; Update shipment status
      (map-set hazmat-shipments
        { shipment-id: shipment-id }
        (merge shipment {
          status: "incident-reported",
          compliance-status: "under-investigation"
        })
      )
      
      ;; Update handler's safety record
      (let ((handler-data (unwrap-panic (map-get? certified-handlers { handler-id: (get handler-id shipment) }))))
        (map-set certified-handlers
          { handler-id: (get handler-id shipment) }
          (merge handler-data {
            safety-record: (if (> (get safety-record handler-data) u10) (- (get safety-record handler-data) u10) u0)
          })
        )
      )
      
      (var-set next-incident-id (+ incident-id u1))
      (var-set current-total-incidents (+ (var-get current-total-incidents) u1))
      (update-safety-compliance-rate)
      (ok incident-id)
    )
  )
)

(define-public (conduct-inspection (shipment-id uint) (compliance-status bool) (violations-found uint))
  (let ((sender tx-sender)
        (shipment-data (map-get? hazmat-shipments { shipment-id: shipment-id })))
    
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-some shipment-data) ERR_SHIPMENT_NOT_FOUND)
    
    (let ((shipment (unwrap-panic shipment-data))
          (record-id (var-get next-incident-id))) ;; Reusing counter
      
      ;; Record compliance inspection
      (map-set compliance-records
        { record-id: record-id }
        {
          shipment-id: shipment-id,
          regulation-type: "hazmat-transportation",
          compliance-check-date: stacks-block-height,
          compliance-status: compliance-status,
          inspector-id: sender,
          violations-found: violations-found,
          corrective-actions: (if compliance-status "none-required" "corrective-actions-issued"),
          next-inspection-due: (+ stacks-block-height INSPECTION_INTERVAL)
        }
      )
      
      ;; Update shipment compliance status and inspection date
      (map-set hazmat-shipments
        { shipment-id: shipment-id }
        (merge shipment {
          compliance-status: (if compliance-status "compliant" "non-compliant"),
          last-inspection: stacks-block-height
        })
      )
      
      (ok record-id)
    )
  )
)

(define-public (complete-delivery (shipment-id uint))
  (let ((sender tx-sender)
        (shipment-data (map-get? hazmat-shipments { shipment-id: shipment-id })))
    
    (asserts! (is-some shipment-data) ERR_SHIPMENT_NOT_FOUND)
    
    (let ((shipment (unwrap-panic shipment-data))
          (handler-id (get handler-id shipment)))
      
      ;; Update shipment status
      (map-set hazmat-shipments
        { shipment-id: shipment-id }
        (merge shipment {
          status: "delivered",
          current-location: (get destination-facility shipment)
        })
      )
      
      ;; Update handler's active shipments
      (let ((handler-data (unwrap-panic (map-get? certified-handlers { handler-id: handler-id }))))
        (map-set certified-handlers
          { handler-id: handler-id }
          (merge handler-data {
            active-shipments: (if (> (get active-shipments handler-data) u0) (- (get active-shipments handler-data) u1) u0)
          })
        )
      )
      
      (ok true)
    )
  )
)

;; Read-only functions

(define-read-only (get-shipment-details (shipment-id uint))
  (map-get? hazmat-shipments { shipment-id: shipment-id })
)

(define-read-only (get-handler-info (handler-id uint))
  (map-get? certified-handlers { handler-id: handler-id })
)

(define-read-only (get-incident-details (incident-id uint))
  (map-get? safety-incidents { incident-id: incident-id })
)

(define-read-only (get-compliance-record (record-id uint))
  (map-get? compliance-records { record-id: record-id })
)

(define-read-only (get-tracking-history (tracking-id uint))
  (map-get? location-tracking { tracking-id: tracking-id })
)

(define-read-only (get-system-metrics)
  {
    total-shipments: (var-get total-shipments),
    current-total-incidents: (var-get current-total-incidents),
    total-handlers: (- (var-get next-handler-id) u1),
    safety-compliance-rate: (var-get safety-compliance-rate),
    active-shipments: (- (var-get next-shipment-id) u1)
  }
)

(define-read-only (check-shipment-safety (shipment-id uint))
  (let ((shipment-data (map-get? hazmat-shipments { shipment-id: shipment-id })))
    (match shipment-data
      shipment {
        shipment-id: shipment-id,
        safety-status: (get compliance-status shipment),
        current-temperature: (get temperature (get safety-parameters shipment)),
        current-pressure: (get pressure (get safety-parameters shipment)),
        containment-status: (get containment-status (get safety-parameters shipment)),
        inspection-due: (check-inspection-due shipment-id),
        risk-score: (calculate-risk-score (get hazard-class shipment) (get quantity shipment) u0)
      }
      { shipment-id: u0, safety-status: "not-found", current-temperature: u0, current-pressure: u0, containment-status: "unknown", inspection-due: false, risk-score: u0 }
    )
  )
)

