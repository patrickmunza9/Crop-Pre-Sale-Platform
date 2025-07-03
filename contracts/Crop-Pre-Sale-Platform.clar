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