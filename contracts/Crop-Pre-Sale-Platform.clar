(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_CROP_NOT_FOUND (err u102))
(define-constant ERR_INSUFFICIENT_QUANTITY (err u103))
(define-constant ERR_ALREADY_DELIVERED (err u104))
(define-constant ERR_NOT_HARVEST_TIME (err u105))
(define-constant ERR_ALREADY_REFUNDED (err u106))
(define-constant ERR_CANNOT_REFUND (err u107))
(define-constant ERR_INVALID_PRICE (err u108))
(define-constant ERR_ALREADY_REVIEWED (err u109))
(define-constant ERR_NOT_DELIVERED (err u110))
(define-constant ERR_INVALID_RATING (err u111))

(define-constant ERR_NO_INSURANCE (err u112))
(define-constant ERR_CLAIM_EXISTS (err u113))
(define-constant ERR_CLAIM_EXPIRED (err u114))
(define-constant ERR_CLAIM_NOT_FOUND (err u115))
(define-constant ERR_MEDIATION_ACTIVE (err u116))

(define-constant ERR_INVALID_DISCOUNT (err u117))
(define-constant ERR_BUNDLE_NOT_FOUND (err u118))
(define-constant ERR_BUNDLE_INACTIVE (err u119))
(define-constant ERR_BUNDLE_LIMIT (err u120))

(define-data-var next-bundle-id uint u1)

(define-data-var next-insurance-id uint u1)
(define-data-var next-claim-id uint u1)

(define-data-var next-review-id uint u1)
(define-data-var next-crop-id uint u1)
(define-data-var next-order-id uint u1)

(define-map crops
  uint
  {
    farmer: principal,
    name: (string-ascii 50),
    description: (string-ascii 200),
    price-per-unit: uint,
    total-quantity: uint,
    available-quantity: uint,
    harvest-block: uint,
    delivery-deadline: uint,
    is-active: bool
  }
)

(define-map orders
  uint
  {
    buyer: principal,
    crop-id: uint,
    quantity: uint,
    total-paid: uint,
    is-delivered: bool,
    is-refunded: bool,
    order-block: uint
  }
)

(define-map farmer-crops
  principal
  (list 100 uint)
)

(define-map buyer-orders
  principal
  (list 100 uint)
)

(define-public (create-crop 
  (name (string-ascii 50))
  (description (string-ascii 200))
  (price-per-unit uint)
  (total-quantity uint)
  (harvest-block uint)
  (delivery-deadline uint))
  (let ((crop-id (var-get next-crop-id)))
    (asserts! (> price-per-unit u0) ERR_INVALID_PRICE)
    (asserts! (> total-quantity u0) ERR_INVALID_AMOUNT)
    (asserts! (> harvest-block stacks-block-height) ERR_NOT_HARVEST_TIME)
    (asserts! (> delivery-deadline harvest-block) ERR_NOT_HARVEST_TIME)
    
    (map-set crops crop-id {
      farmer: tx-sender,
      name: name,
      description: description,
      price-per-unit: price-per-unit,
      total-quantity: total-quantity,
      available-quantity: total-quantity,
      harvest-block: harvest-block,
      delivery-deadline: delivery-deadline,
      is-active: true
    })
    
    (map-set farmer-crops tx-sender 
      (unwrap! (as-max-len? 
        (append (default-to (list) (map-get? farmer-crops tx-sender)) crop-id) 
        u100) 
        ERR_INVALID_AMOUNT))
    
    (var-set next-crop-id (+ crop-id u1))
    (ok crop-id)))

(define-public (pre-purchase-crop (crop-id uint) (quantity uint))
  (let (
    (crop (unwrap! (map-get? crops crop-id) ERR_CROP_NOT_FOUND))
    (order-id (var-get next-order-id))
    (total-cost (* quantity (get price-per-unit crop))))
    
    (asserts! (get is-active crop) ERR_CROP_NOT_FOUND)
    (asserts! (> quantity u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get available-quantity crop) quantity) ERR_INSUFFICIENT_QUANTITY)
    (asserts! (< stacks-block-height (get harvest-block crop)) ERR_NOT_HARVEST_TIME)
    
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    (map-set crops crop-id (merge crop {
      available-quantity: (- (get available-quantity crop) quantity)
    }))
    
    (map-set orders order-id {
      buyer: tx-sender,
      crop-id: crop-id,
      quantity: quantity,
      total-paid: total-cost,
      is-delivered: false,
      is-refunded: false,
      order-block: stacks-block-height
    })
    
    (map-set buyer-orders tx-sender
      (unwrap! (as-max-len?
        (append (default-to (list) (map-get? buyer-orders tx-sender)) order-id)
        u100)
        ERR_INVALID_AMOUNT))
    
    (var-set next-order-id (+ order-id u1))
    (ok order-id)))

(define-public (deliver-order (order-id uint))
  (let ((order (unwrap! (map-get? orders order-id) ERR_CROP_NOT_FOUND)))
    (let ((crop (unwrap! (map-get? crops (get crop-id order)) ERR_CROP_NOT_FOUND)))
      (asserts! (is-eq tx-sender (get farmer crop)) ERR_NOT_AUTHORIZED)
      (asserts! (not (get is-delivered order)) ERR_ALREADY_DELIVERED)
      (asserts! (not (get is-refunded order)) ERR_ALREADY_REFUNDED)
      (asserts! (>= stacks-block-height (get harvest-block crop)) ERR_NOT_HARVEST_TIME)
      (asserts! (< stacks-block-height (get delivery-deadline crop)) ERR_NOT_HARVEST_TIME)
      
      (try! (as-contract (stx-transfer? (get total-paid order) tx-sender (get farmer crop))))
      
      (map-set orders order-id (merge order {
        is-delivered: true
      }))
      
      (ok true))))

(define-public (request-refund (order-id uint))
  (let ((order (unwrap! (map-get? orders order-id) ERR_CROP_NOT_FOUND)))
    (let ((crop (unwrap! (map-get? crops (get crop-id order)) ERR_CROP_NOT_FOUND)))
      (asserts! (is-eq tx-sender (get buyer order)) ERR_NOT_AUTHORIZED)
      (asserts! (not (get is-delivered order)) ERR_ALREADY_DELIVERED)
      (asserts! (not (get is-refunded order)) ERR_ALREADY_REFUNDED)
      (asserts! (>= stacks-block-height (get delivery-deadline crop)) ERR_CANNOT_REFUND)
      
      (try! (as-contract (stx-transfer? (get total-paid order) tx-sender (get buyer order))))
      
      (map-set orders order-id (merge order {
        is-refunded: true
      }))
      
      (map-set crops (get crop-id order) (merge crop {
        available-quantity: (+ (get available-quantity crop) (get quantity order))
      }))
      
      (ok true))))

(define-public (deactivate-crop (crop-id uint))
  (let ((crop (unwrap! (map-get? crops crop-id) ERR_CROP_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get farmer crop)) ERR_NOT_AUTHORIZED)
    
    (map-set crops crop-id (merge crop {
      is-active: false
    }))
    
    (ok true)))

(define-read-only (get-crop (crop-id uint))
  (map-get? crops crop-id))

(define-read-only (get-order (order-id uint))
  (map-get? orders order-id))

(define-read-only (get-farmer-crops (farmer principal))
  (default-to (list) (map-get? farmer-crops farmer)))

(define-read-only (get-buyer-orders (buyer principal))
  (default-to (list) (map-get? buyer-orders buyer)))

(define-read-only (get-crop-availability (crop-id uint))
  (match (map-get? crops crop-id)
    crop (ok {
      available: (get available-quantity crop),
      total: (get total-quantity crop),
      price: (get price-per-unit crop),
      is-active: (get is-active crop)
    })
    ERR_CROP_NOT_FOUND))

(define-read-only (calculate-purchase-cost (crop-id uint) (quantity uint))
  (match (map-get? crops crop-id)
    crop (ok (* quantity (get price-per-unit crop)))
    ERR_CROP_NOT_FOUND))

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender)))

(define-read-only (is-harvest-ready (crop-id uint))
  (match (map-get? crops crop-id)
    crop (ok (>= stacks-block-height (get harvest-block crop)))
    ERR_CROP_NOT_FOUND))

(define-read-only (is-delivery-expired (crop-id uint))
  (match (map-get? crops crop-id)
    crop (ok (>= stacks-block-height (get delivery-deadline crop)))
    ERR_CROP_NOT_FOUND))



(define-map reviews
  uint
  {
    buyer: principal,
    crop-id: uint,
    order-id: uint,
    rating: uint,
    comment: (string-ascii 200),
    review-block: uint
  }
)

(define-map crop-reviews
  uint
  (list 50 uint)
)

(define-map order-reviewed
  uint
  bool
)

(define-public (submit-review 
  (order-id uint)
  (rating uint)
  (comment (string-ascii 200)))
  (let (
    (order (unwrap! (map-get? orders order-id) ERR_CROP_NOT_FOUND))
    (review-id (var-get next-review-id)))
    
    (asserts! (is-eq tx-sender (get buyer order)) ERR_NOT_AUTHORIZED)
    (asserts! (get is-delivered order) ERR_NOT_DELIVERED)
    (asserts! (not (default-to false (map-get? order-reviewed order-id))) ERR_ALREADY_REVIEWED)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    
    (map-set reviews review-id {
      buyer: tx-sender,
      crop-id: (get crop-id order),
      order-id: order-id,
      rating: rating,
      comment: comment,
      review-block: stacks-block-height
    })
    
    (map-set crop-reviews (get crop-id order)
      (unwrap! (as-max-len?
        (append (default-to (list) (map-get? crop-reviews (get crop-id order))) review-id)
        u50)
        ERR_INVALID_AMOUNT))
    
    (map-set order-reviewed order-id true)
    (var-set next-review-id (+ review-id u1))
    (ok review-id)))

(define-read-only (get-review (review-id uint))
  (map-get? reviews review-id))

(define-read-only (get-crop-reviews (crop-id uint))
  (default-to (list) (map-get? crop-reviews crop-id)))

(define-read-only (calculate-crop-rating (crop-id uint))
  (let ((review-ids (get-crop-reviews crop-id)))
    (if (is-eq (len review-ids) u0)
      (ok u0)
      (let ((total-rating (fold + (map get-review-rating review-ids) u0)))
        (ok (/ total-rating (len review-ids)))))))

(define-read-only (get-review-rating (review-id uint))
  (match (map-get? reviews review-id)
    review (get rating review)
    u0))

(define-read-only (has-reviewed-order (order-id uint))
  (default-to false (map-get? order-reviewed order-id)))


(define-map crop-insurance
  uint
  {
    farmer: principal,
    insurance-amount: uint,
    coverage-percentage: uint,
    is-active: bool
  }
)

(define-map quality-claims
  uint
  {
    buyer: principal,
    crop-id: uint,
    order-id: uint,
    claim-amount: uint,
    reason: (string-ascii 200),
    claim-block: uint,
    is-resolved: bool,
    payout-amount: uint
  }
)

(define-map order-insurance-claims
  uint
  uint
)

(define-public (create-crop-insurance 
  (crop-id uint)
  (coverage-percentage uint))
  (let (
    (crop (unwrap! (map-get? crops crop-id) ERR_CROP_NOT_FOUND))
    (insurance-amount (/ (* (get total-quantity crop) (get price-per-unit crop) coverage-percentage) u100)))
    
    (asserts! (is-eq tx-sender (get farmer crop)) ERR_NOT_AUTHORIZED)
    (asserts! (and (>= coverage-percentage u10) (<= coverage-percentage u50)) ERR_INVALID_AMOUNT)
    (asserts! (is-none (map-get? crop-insurance crop-id)) ERR_INVALID_AMOUNT)
    
    (try! (stx-transfer? insurance-amount tx-sender (as-contract tx-sender)))
    
    (map-set crop-insurance crop-id {
      farmer: tx-sender,
      insurance-amount: insurance-amount,
      coverage-percentage: coverage-percentage,
      is-active: true
    })
    
    (ok true)))

(define-public (file-quality-claim
  (order-id uint)
  (reason (string-ascii 200)))
  (let (
    (order (unwrap! (map-get? orders order-id) ERR_CROP_NOT_FOUND))
    (insurance (unwrap! (map-get? crop-insurance (get crop-id order)) ERR_NO_INSURANCE))
    (claim-id (var-get next-claim-id))
    (claim-amount (/ (* (get total-paid order) (get coverage-percentage insurance)) u100)))
    
    (asserts! (is-eq tx-sender (get buyer order)) ERR_NOT_AUTHORIZED)
    (asserts! (get is-delivered order) ERR_NOT_DELIVERED)
    (asserts! (get is-active insurance) ERR_NO_INSURANCE)
    (asserts! (is-none (map-get? order-insurance-claims order-id)) ERR_CLAIM_EXISTS)
    (asserts! (< (- stacks-block-height (get order-block order)) u144) ERR_CLAIM_EXPIRED)
    
    (map-set quality-claims claim-id {
      buyer: tx-sender,
      crop-id: (get crop-id order),
      order-id: order-id,
      claim-amount: claim-amount,
      reason: reason,
      claim-block: stacks-block-height,
      is-resolved: false,
      payout-amount: u0
    })
    
    (map-set order-insurance-claims order-id claim-id)
    (var-set next-claim-id (+ claim-id u1))
    (ok claim-id)))

(define-public (resolve-quality-claim (claim-id uint) (approve bool))
  (let ((claim (unwrap! (map-get? quality-claims claim-id) ERR_CLAIM_NOT_FOUND)))
    (let ((insurance (unwrap! (map-get? crop-insurance (get crop-id claim)) ERR_NO_INSURANCE)))
      
      (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
      (asserts! (not (get is-resolved claim)) ERR_ALREADY_DELIVERED)
      (asserts! (> (- stacks-block-height (get claim-block claim)) u72) ERR_MEDIATION_ACTIVE)
      
      (if approve
        (begin
          (try! (as-contract (stx-transfer? (get claim-amount claim) tx-sender (get buyer claim))))
          (map-set quality-claims claim-id (merge claim {
            is-resolved: true,
            payout-amount: (get claim-amount claim)
          })))
        (map-set quality-claims claim-id (merge claim {
          is-resolved: true,
          payout-amount: u0
        })))
      
      (ok approve))))

(define-read-only (get-crop-insurance (crop-id uint))
  (map-get? crop-insurance crop-id))

(define-read-only (get-quality-claim (claim-id uint))
  (map-get? quality-claims claim-id))

(define-read-only (get-order-claim (order-id uint))
  (match (map-get? order-insurance-claims order-id)
    claim-id (map-get? quality-claims claim-id)
    none))


(define-data-var next-reputation-id uint u1)

(define-map farmer-reputation
  principal
  {
    total-orders: uint,
    delivered-orders: uint,
    total-reviews: uint,
    rating-sum: uint,
    quality-claims: uint,
    reputation-score: uint,
    last-updated: uint
  }
)

(define-public (update-farmer-reputation-on-delivery (order-id uint))
  (let ((order (unwrap! (map-get? orders order-id) ERR_CROP_NOT_FOUND)))
    (let ((crop (unwrap! (map-get? crops (get crop-id order)) ERR_CROP_NOT_FOUND)))
      (asserts! (get is-delivered order) ERR_NOT_DELIVERED)
      
      (let ((current-rep (default-to 
        { total-orders: u0, delivered-orders: u0, total-reviews: u0, 
          rating-sum: u0, quality-claims: u0, reputation-score: u50, last-updated: u0 }
        (map-get? farmer-reputation (get farmer crop)))))
        
        (map-set farmer-reputation (get farmer crop) (merge current-rep {
          total-orders: (+ (get total-orders current-rep) u1),
          delivered-orders: (+ (get delivered-orders current-rep) u1),
          reputation-score: (calculate-reputation-score 
            (+ (get delivered-orders current-rep) u1)
            (+ (get total-orders current-rep) u1)
            (get total-reviews current-rep)
            (get rating-sum current-rep)
            (get quality-claims current-rep)),
          last-updated: stacks-block-height
        }))
        (ok true)))))

(define-public (update-farmer-reputation-on-review (review-id uint))
  (let ((review (unwrap! (map-get? reviews review-id) ERR_CROP_NOT_FOUND)))
    (let ((crop (unwrap! (map-get? crops (get crop-id review)) ERR_CROP_NOT_FOUND)))
      
      (let ((current-rep (default-to 
        { total-orders: u0, delivered-orders: u0, total-reviews: u0, 
          rating-sum: u0, quality-claims: u0, reputation-score: u50, last-updated: u0 }
        (map-get? farmer-reputation (get farmer crop)))))
        
        (map-set farmer-reputation (get farmer crop) (merge current-rep {
          total-reviews: (+ (get total-reviews current-rep) u1),
          rating-sum: (+ (get rating-sum current-rep) (get rating review)),
          reputation-score: (calculate-reputation-score 
            (get delivered-orders current-rep)
            (get total-orders current-rep)
            (+ (get total-reviews current-rep) u1)
            (+ (get rating-sum current-rep) (get rating review))
            (get quality-claims current-rep)),
          last-updated: stacks-block-height
        }))
        (ok true)))))

(define-public (update-farmer-reputation-on-claim (claim-id uint))
  (let ((claim (unwrap! (map-get? quality-claims claim-id) ERR_CLAIM_NOT_FOUND)))
    (let ((crop (unwrap! (map-get? crops (get crop-id claim)) ERR_CROP_NOT_FOUND)))
      (asserts! (and (get is-resolved claim) (> (get payout-amount claim) u0)) ERR_NOT_DELIVERED)
      
      (let ((current-rep (default-to 
        { total-orders: u0, delivered-orders: u0, total-reviews: u0, 
          rating-sum: u0, quality-claims: u0, reputation-score: u50, last-updated: u0 }
        (map-get? farmer-reputation (get farmer crop)))))
        
        (map-set farmer-reputation (get farmer crop) (merge current-rep {
          quality-claims: (+ (get quality-claims current-rep) u1),
          reputation-score: (calculate-reputation-score 
            (get delivered-orders current-rep)
            (get total-orders current-rep)
            (get total-reviews current-rep)
            (get rating-sum current-rep)
            (+ (get quality-claims current-rep) u1)),
          last-updated: stacks-block-height
        }))
        (ok true)))))

(define-read-only (calculate-reputation-score 
  (delivered uint) (total uint) (review-count uint) (rating-sum uint) (claims uint))
  (let ((delivery-rate (if (is-eq total u0) u100 (/ (* delivered u100) total)))
        (avg-rating (if (is-eq review-count u0) u300 (/ (* rating-sum u100) review-count)))
        (claim-penalty (if (> (* claims u5) u25) u25 (* claims u5)))
        (base-score (+ (/ delivery-rate u2) (/ avg-rating u2)))
        (final-score (if (> base-score claim-penalty) (- base-score claim-penalty) u0)))
    (if (> final-score u1) final-score u1)))

(define-read-only (get-farmer-reputation (farmer principal))
  (default-to 
    { total-orders: u0, delivered-orders: u0, total-reviews: u0, 
      rating-sum: u0, quality-claims: u0, reputation-score: u50, last-updated: u0 }
    (map-get? farmer-reputation farmer)))

(define-read-only (get-farmer-delivery-rate (farmer principal))
  (let ((rep (get-farmer-reputation farmer)))
    (if (is-eq (get total-orders rep) u0)
      u0
      (/ (* (get delivered-orders rep) u100) (get total-orders rep)))))


(define-constant PRICE_ADJUSTMENT_FACTOR u10)

(define-map crop-base-price
  uint
  uint
)

(define-public (initialize-dynamic-pricing (crop-id uint))
  (let ((crop (unwrap! (map-get? crops crop-id) ERR_CROP_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get farmer crop)) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? crop-base-price crop-id)) ERR_INVALID_AMOUNT)
    
    (map-set crop-base-price crop-id (get price-per-unit crop))
    (ok true)))

(define-public (update-crop-price (crop-id uint))
  (let ((crop (unwrap! (map-get? crops crop-id) ERR_CROP_NOT_FOUND)))
    (let ((new-price (unwrap! (get-dynamic-price crop-id) ERR_CROP_NOT_FOUND)))
      
      (map-set crops crop-id (merge crop {
        price-per-unit: new-price
      }))
      
      (ok new-price))))

(define-read-only (get-dynamic-price (crop-id uint))
  (match (map-get? crops crop-id)
    crop
    (let (
      (base-price (default-to (get price-per-unit crop) (map-get? crop-base-price crop-id)))
      (total-qty (get total-quantity crop))
      (available-qty (get available-quantity crop))
      (harvest-block (get harvest-block crop))
      (blocks-remaining (if (> harvest-block stacks-block-height) 
                           (- harvest-block stacks-block-height) 
                           u1))
      (total-blocks (if (> harvest-block u0) harvest-block u1))
      (time-factor (/ (* u100 (- total-blocks blocks-remaining)) total-blocks))
      (scarcity-factor (if (> total-qty u0)
                          (/ (* u100 (- total-qty available-qty)) total-qty)
                          u0))
      (combined-factor (/ (+ time-factor scarcity-factor) u2))
      (price-increase (/ (* base-price combined-factor PRICE_ADJUSTMENT_FACTOR) u1000))
      (final-price (+ base-price price-increase)))
      (ok final-price))
    ERR_CROP_NOT_FOUND))

(define-read-only (get-price-breakdown (crop-id uint))
  (match (map-get? crops crop-id)
    crop
    (let (
      (base-price (default-to (get price-per-unit crop) (map-get? crop-base-price crop-id)))
      (total-qty (get total-quantity crop))
      (available-qty (get available-quantity crop))
      (harvest-block (get harvest-block crop))
      (blocks-remaining (if (> harvest-block stacks-block-height) 
                           (- harvest-block stacks-block-height) 
                           u1))
      (total-blocks (if (> harvest-block u0) harvest-block u1))
      (time-factor (/ (* u100 (- total-blocks blocks-remaining)) total-blocks))
      (scarcity-factor (if (> total-qty u0)
                          (/ (* u100 (- total-qty available-qty)) total-qty)
                          u0)))
      (ok {
        base-price: base-price,
        current-price: (unwrap-panic (get-dynamic-price crop-id)),
        time-factor: time-factor,
        scarcity-factor: scarcity-factor,
        blocks-to-harvest: blocks-remaining
      }))
    ERR_CROP_NOT_FOUND))

(define-map crop-bundles
  uint
  {
    farmer: principal,
    name: (string-ascii 50),
    crop-ids: (list 5 uint),
    quantities: (list 5 uint),
    discount-percentage: uint,
    bundle-price: uint,
    bundles-available: uint,
    is-active: bool,
    created-block: uint
  }
)

(define-map bundle-purchases
  uint
  {
    buyer: principal,
    bundle-id: uint,
    total-paid: uint,
    purchase-block: uint
  }
)

(define-map farmer-bundles
  principal
  (list 20 uint)
)

(define-public (create-crop-bundle
  (name (string-ascii 50))
  (crop-ids (list 5 uint))
  (quantities (list 5 uint))
  (discount-percentage uint)
  (bundles-available uint))
  (let ((bundle-id (var-get next-bundle-id)))
    (asserts! (is-eq (len crop-ids) (len quantities)) ERR_INVALID_AMOUNT)
    (asserts! (and (>= discount-percentage u1) (<= discount-percentage u30)) ERR_INVALID_DISCOUNT)
    (asserts! (> bundles-available u0) ERR_INVALID_AMOUNT)
    (asserts! (unwrap! (validate-bundle-crops crop-ids) ERR_CROP_NOT_FOUND) ERR_NOT_AUTHORIZED)
    
    (let ((total-price (calculate-bundle-total crop-ids quantities)))
      (let ((discounted-price (- total-price (/ (* total-price discount-percentage) u100))))
        
        (map-set crop-bundles bundle-id {
          farmer: tx-sender,
          name: name,
          crop-ids: crop-ids,
          quantities: quantities,
          discount-percentage: discount-percentage,
          bundle-price: discounted-price,
          bundles-available: bundles-available,
          is-active: true,
          created-block: stacks-block-height
        })
        
        (map-set farmer-bundles tx-sender
          (unwrap! (as-max-len?
            (append (default-to (list) (map-get? farmer-bundles tx-sender)) bundle-id)
            u20)
            ERR_BUNDLE_LIMIT))
        
        (var-set next-bundle-id (+ bundle-id u1))
        (ok bundle-id)))))

(define-public (purchase-bundle (bundle-id uint))
  (let ((bundle (unwrap! (map-get? crop-bundles bundle-id) ERR_BUNDLE_NOT_FOUND)))
    (asserts! (get is-active bundle) ERR_BUNDLE_INACTIVE)
    (asserts! (> (get bundles-available bundle) u0) ERR_INSUFFICIENT_QUANTITY)
    
    (try! (stx-transfer? (get bundle-price bundle) tx-sender (as-contract tx-sender)))
    
    (map-set crop-bundles bundle-id (merge bundle {
      bundles-available: (- (get bundles-available bundle) u1)
    }))
    
    (ok bundle-id)))

(define-read-only (get-bundle (bundle-id uint))
  (map-get? crop-bundles bundle-id))

(define-read-only (get-farmer-bundles (farmer principal))
  (default-to (list) (map-get? farmer-bundles farmer)))

(define-private (validate-bundle-crops (crop-ids (list 5 uint)))
  (ok (fold validate-single-crop crop-ids true)))

(define-private (validate-single-crop (crop-id uint) (valid bool))
  (and valid
    (match (map-get? crops crop-id)
      crop (and (is-eq (get farmer crop) tx-sender) (get is-active crop))
      false)))

(define-private (calculate-bundle-total (crop-ids (list 5 uint)) (quantities (list 5 uint)))
  (fold + (map calculate-crop-cost 
    (map make-crop-qty-tuple crop-ids quantities)) u0))

(define-private (make-crop-qty-tuple (crop-id uint) (quantity uint))
  {crop-id: crop-id, quantity: quantity})

(define-private (calculate-crop-cost (item {crop-id: uint, quantity: uint}))
  (match (map-get? crops (get crop-id item))
    crop (* (get price-per-unit crop) (get quantity item))
    u0))