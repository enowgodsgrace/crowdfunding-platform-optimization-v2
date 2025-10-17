;; Campaign Success Predictor
;; Predict crowdfunding campaign success using performance analytics, optimize campaign strategies,
;; track engagement metrics, identify success factors, and maximize funding potential

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u401))
(define-constant ERR_CAMPAIGN_NOT_FOUND (err u404))
(define-constant ERR_INVALID_PARAMETERS (err u402))
(define-constant ERR_CAMPAIGN_ENDED (err u403))
(define-constant ERR_INVALID_SCORE (err u406))
(define-constant ERR_ALREADY_EXISTS (err u409))

;; Success probability thresholds
(define-constant SUCCESS_THRESHOLD_HIGH u80)
(define-constant SUCCESS_THRESHOLD_MEDIUM u60)
(define-constant SUCCESS_THRESHOLD_LOW u40)

;; Campaign status constants
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_FUNDED u2)
(define-constant STATUS_FAILED u3)
(define-constant STATUS_CANCELLED u4)

;; Data structures
(define-map campaigns
  { campaign-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    current-funding: uint,
    start-date: uint,
    end-date: uint,
    category: (string-ascii 50),
    status: uint,
    backers-count: uint,
    success-score: uint,
    created-at: uint,
    updated-at: uint
  }
)

(define-map campaign-metrics
  { campaign-id: uint }
  {
    daily-views: uint,
    social-shares: uint,
    engagement-rate: uint,
    conversion-rate: uint,
    average-pledge: uint,
    funding-velocity: uint,
    days-active: uint,
    media-mentions: uint,
    creator-experience: uint,
    market-competition: uint
  }
)

(define-map success-factors
  { campaign-id: uint, factor-id: uint }
  {
    factor-type: (string-ascii 50),
    weight: uint,
    current-value: uint,
    optimal-value: uint,
    impact-score: uint,
    recommendation: (string-ascii 200)
  }
)

(define-map optimization-suggestions
  { campaign-id: uint, suggestion-id: uint }
  {
    suggestion-type: (string-ascii 50),
    priority: uint,
    description: (string-ascii 300),
    expected-impact: uint,
    implementation-effort: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map engagement-analytics
  { campaign-id: uint, period: uint }
  {
    unique-visitors: uint,
    return-visitors: uint,
    pledge-conversions: uint,
    social-interactions: uint,
    email-opens: uint,
    update-views: uint,
    comment-engagement: uint,
    viral-coefficient: uint
  }
)

(define-map market-analysis
  { campaign-id: uint }
  {
    category-average-funding: uint,
    category-success-rate: uint,
    seasonal-factor: uint,
    competitive-campaigns: uint,
    market-saturation: uint,
    trending-topics: (string-ascii 200),
    optimal-timing: uint
  }
)

;; Data variables
(define-data-var next-campaign-id uint u1)
(define-data-var next-factor-id uint u1)
(define-data-var next-suggestion-id uint u1)
(define-data-var global-success-rate uint u38) ;; Industry average 38%

;; Authorization functions
(define-private (is-campaign-creator (campaign-id uint) (caller principal))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign-data (is-eq (get creator campaign-data) caller)
    false
  )
)

(define-private (is-authorized-analyst (caller principal))
  (or (is-eq caller CONTRACT_OWNER)
      (is-eq caller tx-sender)) ;; For now, any caller can be an analyst
)

;; Helper functions
(define-private (is-valid-score (score uint))
  (and (>= score u0) (<= score u100))
)

(define-private (calculate-funding-percentage (current-funding uint) (funding-goal uint))
  (if (> funding-goal u0)
    (let ((calculated-percentage (/ (* current-funding u100) funding-goal)))
      (if (<= calculated-percentage u100) calculated-percentage u100)
    )
    u0
  )
)

(define-private (calculate-success-probability 
  (funding-percentage uint)
  (days-remaining uint)
  (backers-count uint)
  (engagement-rate uint)
  (funding-velocity uint)
)
  (let (
    (funding-score (if (>= funding-percentage u50) u25 (/ funding-percentage u2)))
    (time-score (if (> days-remaining u14) u20 (/ days-remaining u1)))
    (backer-score (if (>= backers-count u100) u20 (/ backers-count u5)))
    (engagement-score (/ engagement-rate u5))
    (velocity-score (if (>= funding-velocity u10) u15 (/ funding-velocity u1)))
  )
    (+ funding-score time-score backer-score engagement-score velocity-score)
  )
)

(define-private (get-current-time)
  block-height ;; Using block height as time proxy
)

;; Public functions

;; Register new campaign for analysis
(define-public (register-campaign
  (creator principal)
  (title (string-ascii 100))
  (description (string-ascii 500))
  (funding-goal uint)
  (start-date uint)
  (end-date uint)
  (category (string-ascii 50))
)
  (let (
    (campaign-id (var-get next-campaign-id))
    (current-time (get-current-time))
  )
    (asserts! (> end-date start-date) ERR_INVALID_PARAMETERS)
    (asserts! (> funding-goal u0) ERR_INVALID_PARAMETERS)
    (asserts! (> (len title) u0) ERR_INVALID_PARAMETERS)
    
    (map-set campaigns
      { campaign-id: campaign-id }
      {
        creator: creator,
        title: title,
        description: description,
        funding-goal: funding-goal,
        current-funding: u0,
        start-date: start-date,
        end-date: end-date,
        category: category,
        status: STATUS_ACTIVE,
        backers-count: u0,
        success-score: u50, ;; Default initial score
        created-at: current-time,
        updated-at: current-time
      }
    )
    
    ;; Initialize metrics
    (map-set campaign-metrics
      { campaign-id: campaign-id }
      {
        daily-views: u0,
        social-shares: u0,
        engagement-rate: u0,
        conversion-rate: u0,
        average-pledge: u0,
        funding-velocity: u0,
        days-active: u0,
        media-mentions: u0,
        creator-experience: u1, ;; Default experience level
        market-competition: u5
      }
    )
    
    (var-set next-campaign-id (+ campaign-id u1))
    (ok campaign-id)
  )
)

;; Update campaign funding progress
(define-public (update-campaign-progress
  (campaign-id uint)
  (current-funding uint)
  (backers-count uint)
)
  (let (
    (campaign-data (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR_CAMPAIGN_NOT_FOUND))
    (current-time (get-current-time))
  )
    (asserts! (is-campaign-creator campaign-id tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (>= current-funding (get current-funding campaign-data)) ERR_INVALID_PARAMETERS)
    
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign-data {
        current-funding: current-funding,
        backers-count: backers-count,
        updated-at: current-time
      })
    )
    
    ;; Trigger success score recalculation
    (try! (recalculate-success-score campaign-id))
    (ok true)
  )
)

;; Update campaign metrics
(define-public (update-campaign-metrics
  (campaign-id uint)
  (daily-views uint)
  (social-shares uint)
  (engagement-rate uint)
  (conversion-rate uint)
  (funding-velocity uint)
)
  (let (
    (metrics-data (unwrap! (map-get? campaign-metrics { campaign-id: campaign-id }) ERR_CAMPAIGN_NOT_FOUND))
  )
    (asserts! (is-authorized-analyst tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (is-valid-score engagement-rate) ERR_INVALID_SCORE)
    (asserts! (is-valid-score conversion-rate) ERR_INVALID_SCORE)
    
    (map-set campaign-metrics
      { campaign-id: campaign-id }
      (merge metrics-data {
        daily-views: daily-views,
        social-shares: social-shares,
        engagement-rate: engagement-rate,
        conversion-rate: conversion-rate,
        funding-velocity: funding-velocity,
        average-pledge: (if (> (get backers-count (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR_CAMPAIGN_NOT_FOUND)) u0)
          (/ (get current-funding (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR_CAMPAIGN_NOT_FOUND))
             (get backers-count (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR_CAMPAIGN_NOT_FOUND)))
          u0
        )
      })
    )
    
    ;; Trigger success score recalculation
    (try! (recalculate-success-score campaign-id))
    (ok true)
  )
)

;; Add success factor analysis
(define-public (add-success-factor
  (campaign-id uint)
  (factor-type (string-ascii 50))
  (weight uint)
  (current-value uint)
  (optimal-value uint)
  (recommendation (string-ascii 200))
)
  (let (
    (factor-id (var-get next-factor-id))
    (impact-score (if (> optimal-value u0)
      (let ((performance-ratio (/ (* current-value u100) optimal-value)))
        (if (>= performance-ratio u80) u5 
          (if (>= performance-ratio u60) u4
            (if (>= performance-ratio u40) u3
              (if (>= performance-ratio u20) u2 u1)
            )
          )
        )
      )
      u3
    ))
  )
    (asserts! (is-some (map-get? campaigns { campaign-id: campaign-id })) ERR_CAMPAIGN_NOT_FOUND)
    (asserts! (is-authorized-analyst tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (> (len factor-type) u0) ERR_INVALID_PARAMETERS)
    (asserts! (is-valid-score weight) ERR_INVALID_PARAMETERS)
    
    (map-set success-factors
      { campaign-id: campaign-id, factor-id: factor-id }
      {
        factor-type: factor-type,
        weight: weight,
        current-value: current-value,
        optimal-value: optimal-value,
        impact-score: impact-score,
        recommendation: recommendation
      }
    )
    
    (var-set next-factor-id (+ factor-id u1))
    (ok factor-id)
  )
)

;; Generate optimization suggestion
(define-public (add-optimization-suggestion
  (campaign-id uint)
  (suggestion-type (string-ascii 50))
  (priority uint)
  (description (string-ascii 300))
  (expected-impact uint)
  (implementation-effort uint)
)
  (let (
    (suggestion-id (var-get next-suggestion-id))
    (current-time (get-current-time))
  )
    (asserts! (is-some (map-get? campaigns { campaign-id: campaign-id })) ERR_CAMPAIGN_NOT_FOUND)
    (asserts! (is-authorized-analyst tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (and (>= priority u1) (<= priority u5)) ERR_INVALID_PARAMETERS)
    (asserts! (is-valid-score expected-impact) ERR_INVALID_PARAMETERS)
    
    (map-set optimization-suggestions
      { campaign-id: campaign-id, suggestion-id: suggestion-id }
      {
        suggestion-type: suggestion-type,
        priority: priority,
        description: description,
        expected-impact: expected-impact,
        implementation-effort: implementation-effort,
        status: "pending",
        created-at: current-time
      }
    )
    
    (var-set next-suggestion-id (+ suggestion-id u1))
    (ok suggestion-id)
  )
)

;; Update engagement analytics
(define-public (update-engagement-analytics
  (campaign-id uint)
  (period uint)
  (unique-visitors uint)
  (return-visitors uint)
  (pledge-conversions uint)
  (social-interactions uint)
  (viral-coefficient uint)
)
  (begin
    (asserts! (is-some (map-get? campaigns { campaign-id: campaign-id })) ERR_CAMPAIGN_NOT_FOUND)
    (asserts! (is-authorized-analyst tx-sender) ERR_NOT_AUTHORIZED)
    
    (map-set engagement-analytics
      { campaign-id: campaign-id, period: period }
      {
        unique-visitors: unique-visitors,
        return-visitors: return-visitors,
        pledge-conversions: pledge-conversions,
        social-interactions: social-interactions,
        email-opens: u0, ;; Default value
        update-views: u0, ;; Default value
        comment-engagement: u0, ;; Default value
        viral-coefficient: viral-coefficient
      }
    )
    (ok true)
  )
)

;; Recalculate campaign success score
(define-private (recalculate-success-score (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign-data (
      match (map-get? campaign-metrics { campaign-id: campaign-id })
        metrics-data (
          let (
            (current-time (get-current-time))
            (funding-percentage (calculate-funding-percentage 
              (get current-funding campaign-data) 
              (get funding-goal campaign-data)
            ))
            (days-remaining (if (> (get end-date campaign-data) current-time)
              (- (get end-date campaign-data) current-time)
              u0
            ))
            (success-probability (calculate-success-probability
              funding-percentage
              days-remaining
              (get backers-count campaign-data)
              (get engagement-rate metrics-data)
              (get funding-velocity metrics-data)
            ))
          )
            (begin
              (map-set campaigns
                { campaign-id: campaign-id }
                (merge campaign-data {
                  success-score: success-probability,
                  updated-at: current-time
                })
              )
              (ok success-probability)
            )
          )
        ERR_CAMPAIGN_NOT_FOUND
      )
    ERR_CAMPAIGN_NOT_FOUND
  )
)

;; Update campaign status
(define-public (update-campaign-status (campaign-id uint) (new-status uint))
  (let (
    (campaign-data (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR_CAMPAIGN_NOT_FOUND))
    (current-time (get-current-time))
  )
    (asserts! (is-campaign-creator campaign-id tx-sender) ERR_NOT_AUTHORIZED)
    
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign-data {
        status: new-status,
        updated-at: current-time
      })
    )
    (ok true)
  )
)

;; Read-only functions

;; Get campaign details
(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

;; Get campaign metrics
(define-read-only (get-campaign-metrics (campaign-id uint))
  (map-get? campaign-metrics { campaign-id: campaign-id })
)

;; Get success factor
(define-read-only (get-success-factor (campaign-id uint) (factor-id uint))
  (map-get? success-factors { campaign-id: campaign-id, factor-id: factor-id })
)

;; Get optimization suggestion
(define-read-only (get-optimization-suggestion (campaign-id uint) (suggestion-id uint))
  (map-get? optimization-suggestions { campaign-id: campaign-id, suggestion-id: suggestion-id })
)

;; Get engagement analytics for period
(define-read-only (get-engagement-analytics (campaign-id uint) (period uint))
  (map-get? engagement-analytics { campaign-id: campaign-id, period: period })
)

;; Get campaign success prediction
(define-read-only (get-success-prediction (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign-data {
      exists: true,
      success-score: (get success-score campaign-data),
      funding-percentage: (calculate-funding-percentage 
        (get current-funding campaign-data)
        (get funding-goal campaign-data)
      ),
      status: (get status campaign-data),
      prediction-level: (let ((score (get success-score campaign-data)))
        (if (>= score SUCCESS_THRESHOLD_HIGH) "high"
          (if (>= score SUCCESS_THRESHOLD_MEDIUM) "medium"
            (if (>= score SUCCESS_THRESHOLD_LOW) "low" "critical")
          )
        )
      )
    }
    { exists: false, success-score: u0, funding-percentage: u0, status: u0, prediction-level: "unknown" }
  )
)

;; Get next campaign ID
(define-read-only (get-next-campaign-id)
  (var-get next-campaign-id)
)

;; Check if campaign is active
(define-read-only (is-campaign-active (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign-data (and 
      (is-eq (get status campaign-data) STATUS_ACTIVE)
      (> (get end-date campaign-data) (get-current-time))
    )
    false
  )
)

;; Get campaign performance summary
(define-read-only (get-performance-summary (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign-data (
      match (map-get? campaign-metrics { campaign-id: campaign-id })
        metrics-data {
          campaign-exists: true,
          funding-progress: (calculate-funding-percentage 
            (get current-funding campaign-data)
            (get funding-goal campaign-data)
          ),
          backers-count: (get backers-count campaign-data),
          success-score: (get success-score campaign-data),
          engagement-rate: (get engagement-rate metrics-data),
          funding-velocity: (get funding-velocity metrics-data),
          status: (get status campaign-data)
        }
        {
          campaign-exists: false,
          funding-progress: u0,
          backers-count: u0,
          success-score: u0,
          engagement-rate: u0,
          funding-velocity: u0,
          status: u0
        }
    )
    {
      campaign-exists: false,
      funding-progress: u0,
      backers-count: u0,
      success-score: u0,
      engagement-rate: u0,
      funding-velocity: u0,
      status: u0
    }
  )
)

