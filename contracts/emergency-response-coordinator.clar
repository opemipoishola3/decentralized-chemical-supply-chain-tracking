;; Emergency Response Coordinator
;; Coordinate chemical emergency response and safety procedures,
;; manage incident protocols, coordinate with first responders,
;; track response effectiveness, and ensure public safety

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INCIDENT_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_RESPONSE_TEAM_NOT_FOUND (err u103))
(define-constant ERR_INVALID_SEVERITY (err u104))
(define-constant ERR_RESPONSE_ALREADY_ACTIVE (err u105))
(define-constant ERR_INSUFFICIENT_RESOURCES (err u106))
(define-constant ERR_PROTOCOL_VIOLATION (err u107))
(define-constant ERR_TEAM_ALREADY_DEPLOYED (err u108))
(define-constant ERR_EVACUATION_REQUIRED (err u109))
(define-constant ERR_CONTAINMENT_FAILURE (err u110))

;; Emergency response parameters
(define-constant MAX_SEVERITY_LEVEL u5)
(define-constant CRITICAL_RESPONSE_TIME u30) ;; 30 blocks for critical response
(define-constant MAX_RESPONSE_TEAMS u10)
(define-constant EVACUATION_RADIUS u5000) ;; 5km evacuation radius for critical incidents

;; Data Variables
(define-data-var next-emergency-id uint u1)
(define-data-var next-team-id uint u1)
(define-data-var next-response-id uint u1)
(define-data-var active-emergencies uint u0)
(define-data-var total-emergencies uint u0)
(define-data-var average-response-time uint u0)

;; Data Maps
(define-map emergency-incidents
  { emergency-id: uint }
  {
    incident-type: (string-ascii 50),
    severity-level: uint,
    location: (string-ascii 150),
    coordinates: (string-ascii 50),
    chemical-involved: (string-ascii 100),
    hazard-class: uint,
    affected-area: uint,
    evacuation-required: bool,
    incident-start: uint,
    reported-by: principal,
    status: (string-ascii 30),
    estimated-containment-time: uint,
    environmental-risk: uint
  }
)

(define-map response-teams
  { team-id: uint }
  {
    team-name: (string-ascii 100),
    team-type: (string-ascii 50),
    specialization: (string-ascii 100),
    team-size: uint,
    equipment-level: uint,
    current-status: (string-ascii 20),
    deployment-location: (string-ascii 150),
    certification-level: uint,
    response-time-average: uint,
    successful-deployments: uint
  }
)

(define-map emergency-responses
  { response-id: uint }
  {
    emergency-id: uint,
    responding-teams: (list 10 uint),
    response-start: uint,
    response-coordinator: principal,
    response-strategy: (string-ascii 200),
    resource-allocation: (string-ascii 200),
    status: (string-ascii 30),
    estimated-completion: uint,
    actual-completion: uint,
    effectiveness-score: uint
  }
)

(define-map evacuation-orders
  { evacuation-id: uint }
  {
    emergency-id: uint,
    evacuation-zone: (string-ascii 100),
    evacuation-radius: uint,
    affected-population: uint,
    evacuation-start: uint,
    evacuation-completion: uint,
    evacuation-centers: (string-ascii 200),
    status: (string-ascii 20),
    coordination-authority: principal
  }
)

(define-map response-protocols
  { protocol-id: uint }
  {
    chemical-type: (string-ascii 100),
    hazard-class: uint,
    response-procedures: (string-ascii 300),
    required-equipment: (string-ascii 200),
    safety-precautions: (string-ascii 300),
    containment-methods: (string-ascii 200),
    neutralization-agents: (string-ascii 100),
    medical-treatment: (string-ascii 200)
  }
)

(define-map resource-inventory
  { resource-id: uint }
  {
    resource-type: (string-ascii 50),
    resource-name: (string-ascii 100),
    quantity-available: uint,
    location: (string-ascii 150),
    maintenance-status: (string-ascii 20),
    deployment-ready: bool,
    last-inspection: uint,
    assigned-team: uint
  }
)

;; Private Functions

(define-private (calculate-response-time (incident-start uint) (response-start uint))
  ;; Calculate response time in blocks
  (if (> response-start incident-start)
    (- response-start incident-start)
    u0
  )
)

(define-private (determine-evacuation-requirement (severity uint) (chemical-class uint) (affected-area uint))
  ;; Determine if evacuation is required based on severity and risk factors
  (or (>= severity u4)
      (and (>= chemical-class u3) (> affected-area u1000))
  )
)

(define-private (calculate-effectiveness-score (response-time uint) (containment-success bool) (casualties uint))
  ;; Calculate response effectiveness score
  (let ((time-score (if (<= response-time CRITICAL_RESPONSE_TIME) u40 u20))
        (containment-score (if containment-success u40 u10))
        (safety-score (if (is-eq casualties u0) u20 (- u20 casualties))))
    (+ time-score (+ containment-score safety-score))
  )
)

(define-private (update-average-response-time (new-response-time uint))
  ;; Update system average response time
  (let ((current-avg (var-get average-response-time))
        (total-responses (var-get total-emergencies)))
    (if (> total-responses u0)
      (let ((new-avg (/ (+ (* current-avg total-responses) new-response-time) (+ total-responses u1))))
        (var-set average-response-time new-avg)
      )
      (var-set average-response-time new-response-time)
    )
  )
)

;; Public Functions

(define-public (register-response-team (team-name (string-ascii 100)) (team-type (string-ascii 50)) (specialization (string-ascii 100)) (team-size uint) (certification-level uint))
  (let ((team-id (var-get next-team-id))
        (sender tx-sender))
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> team-size u0) ERR_INVALID_DATA)
    
    (map-set response-teams
      { team-id: team-id }
      {
        team-name: team-name,
        team-type: team-type,
        specialization: specialization,
        team-size: team-size,
        equipment-level: u3, ;; Default standard equipment
        current-status: "available",
        deployment-location: "",
        certification-level: certification-level,
        response-time-average: u0,
        successful-deployments: u0
      }
    )
    
    (var-set next-team-id (+ team-id u1))
    (ok team-id)
  )
)

(define-public (report-emergency (incident-type (string-ascii 50)) (severity-level uint) (location (string-ascii 150)) (chemical-involved (string-ascii 100)) (hazard-class uint) (affected-area uint))
  (let ((emergency-id (var-get next-emergency-id))
        (sender tx-sender))
    (asserts! (<= severity-level MAX_SEVERITY_LEVEL) ERR_INVALID_SEVERITY)
    (asserts! (> affected-area u0) ERR_INVALID_DATA)
    
    (let ((evacuation-needed (determine-evacuation-requirement severity-level hazard-class affected-area)))
      (map-set emergency-incidents
        { emergency-id: emergency-id }
        {
          incident-type: incident-type,
          severity-level: severity-level,
          location: location,
          coordinates: "",
          chemical-involved: chemical-involved,
          hazard-class: hazard-class,
          affected-area: affected-area,
          evacuation-required: evacuation-needed,
          incident-start: stacks-block-height,
          reported-by: sender,
          status: "reported",
          estimated-containment-time: (+ stacks-block-height (* severity-level u60)),
          environmental-risk: (* hazard-class u20)
        }
      )
      
      (var-set next-emergency-id (+ emergency-id u1))
      (var-set active-emergencies (+ (var-get active-emergencies) u1))
      (var-set total-emergencies (+ (var-get total-emergencies) u1))
      (ok emergency-id)
    )
  )
)

(define-public (activate-response (emergency-id uint) (team-ids (list 10 uint)) (response-strategy (string-ascii 200)))
  (let ((sender tx-sender)
        (emergency-data (map-get? emergency-incidents { emergency-id: emergency-id })))
    
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-some emergency-data) ERR_INCIDENT_NOT_FOUND)
    (asserts! (<= (len team-ids) MAX_RESPONSE_TEAMS) ERR_INSUFFICIENT_RESOURCES)
    
    (let ((emergency (unwrap-panic emergency-data))
          (response-id (var-get next-response-id))
          (response-time (calculate-response-time (get incident-start emergency) stacks-block-height)))
      
      (asserts! (is-eq (get status emergency) "reported") ERR_RESPONSE_ALREADY_ACTIVE)
      
      ;; Create emergency response record
      (map-set emergency-responses
        { response-id: response-id }
        {
          emergency-id: emergency-id,
          responding-teams: team-ids,
          response-start: stacks-block-height,
          response-coordinator: sender,
          response-strategy: response-strategy,
          resource-allocation: "standard-deployment",
          status: "active",
          estimated-completion: (+ stacks-block-height (* (get severity-level emergency) u120)),
          actual-completion: u0,
          effectiveness-score: u0
        }
      )
      
      ;; Update emergency status
      (map-set emergency-incidents
        { emergency-id: emergency-id }
        (merge emergency {
          status: "response-active"
        })
      )
      
      ;; Update response teams status (simplified for deployment)
      ;; In full implementation, would iterate through team-ids
      
      (update-average-response-time response-time)
      (var-set next-response-id (+ response-id u1))
      (ok response-id)
    )
  )
)

(define-public (issue-evacuation-order (emergency-id uint) (evacuation-zone (string-ascii 100)) (affected-population uint))
  (let ((sender tx-sender)
        (emergency-data (map-get? emergency-incidents { emergency-id: emergency-id })))
    
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-some emergency-data) ERR_INCIDENT_NOT_FOUND)
    
    (let ((emergency (unwrap-panic emergency-data))
          (evacuation-id (var-get next-response-id))) ;; Reusing counter
      
      (asserts! (get evacuation-required emergency) ERR_EVACUATION_REQUIRED)
      
      (map-set evacuation-orders
        { evacuation-id: evacuation-id }
        {
          emergency-id: emergency-id,
          evacuation-zone: evacuation-zone,
          evacuation-radius: EVACUATION_RADIUS,
          affected-population: affected-population,
          evacuation-start: stacks-block-height,
          evacuation-completion: u0,
          evacuation-centers: "emergency-shelters-activated",
          status: "active",
          coordination-authority: sender
        }
      )
      
      ;; Update emergency status
      (map-set emergency-incidents
        { emergency-id: emergency-id }
        (merge emergency {
          status: "evacuation-ordered"
        })
      )
      
      (ok evacuation-id)
    )
  )
)

(define-public (update-response-status (response-id uint) (new-status (string-ascii 30)) (progress-notes (string-ascii 200)))
  (let ((sender tx-sender)
        (response-data (map-get? emergency-responses { response-id: response-id })))
    
    (asserts! (is-some response-data) ERR_INCIDENT_NOT_FOUND)
    
    (let ((response (unwrap-panic response-data)))
      (asserts! (is-eq sender (get response-coordinator response)) ERR_NOT_AUTHORIZED)
      
      (map-set emergency-responses
        { response-id: response-id }
        (merge response {
          status: new-status,
          resource-allocation: progress-notes
        })
      )
      
      ;; If response is completed, calculate effectiveness
      (if (is-eq new-status "completed")
        (let ((response-time (- stacks-block-height (get response-start response)))
              (effectiveness (calculate-effectiveness-score response-time true u0)))
          (map-set emergency-responses
            { response-id: response-id }
            (merge response {
              actual-completion: stacks-block-height,
              effectiveness-score: effectiveness
            })
          )
          
          ;; Update active emergencies count
          (var-set active-emergencies (if (> (var-get active-emergencies) u0) (- (var-get active-emergencies) u1) u0))
        )
        true
      )
      
      (ok true)
    )
  )
)

(define-public (complete-incident-response (emergency-id uint) (containment-successful bool) (environmental-impact (string-ascii 100)))
  (let ((sender tx-sender)
        (emergency-data (map-get? emergency-incidents { emergency-id: emergency-id })))
    
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-some emergency-data) ERR_INCIDENT_NOT_FOUND)
    
    (let ((emergency (unwrap-panic emergency-data)))
      ;; Update emergency status to resolved
      (map-set emergency-incidents
        { emergency-id: emergency-id }
        (merge emergency {
          status: (if containment-successful "contained" "ongoing"),
          environmental-risk: (if containment-successful u0 (get environmental-risk emergency))
        })
      )
      
      ;; Release response teams
      ;; In a full implementation, would iterate through all teams assigned to this emergency
      
      (ok true)
    )
  )
)

;; Read-only functions

(define-read-only (get-emergency-details (emergency-id uint))
  (map-get? emergency-incidents { emergency-id: emergency-id })
)

(define-read-only (get-response-team-info (team-id uint))
  (map-get? response-teams { team-id: team-id })
)

(define-read-only (get-response-details (response-id uint))
  (map-get? emergency-responses { response-id: response-id })
)

(define-read-only (get-evacuation-info (evacuation-id uint))
  (map-get? evacuation-orders { evacuation-id: evacuation-id })
)

(define-read-only (get-system-status)
  {
    active-emergencies: (var-get active-emergencies),
    total-emergencies: (var-get total-emergencies),
    total-response-teams: (- (var-get next-team-id) u1),
    average-response-time: (var-get average-response-time),
    system-readiness: (if (< (var-get active-emergencies) u5) "ready" "stretched")
  }
)

(define-read-only (assess-emergency-risk (emergency-id uint))
  (let ((emergency-data (map-get? emergency-incidents { emergency-id: emergency-id })))
    (match emergency-data
      emergency {
        emergency-id: emergency-id,
        severity-level: (get severity-level emergency),
        environmental-risk: (get environmental-risk emergency),
        evacuation-required: (get evacuation-required emergency),
        affected-area: (get affected-area emergency),
        containment-complexity: (+ (get severity-level emergency) (get hazard-class emergency)),
        estimated-response-duration: (- (get estimated-containment-time emergency) (get incident-start emergency))
      }
      { emergency-id: u0, severity-level: u0, environmental-risk: u0, evacuation-required: false, affected-area: u0, containment-complexity: u0, estimated-response-duration: u0 }
    )
  )
)

