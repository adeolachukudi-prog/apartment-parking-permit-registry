;; title: apartment_parking_permit_registry
;; version: 1.0.0
;; summary: Smart contract for Apartment Parking Permit Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ERR-PERMIT-EXPIRED u410)

(define-constant CONTRACT-OWNER tx-sender)

(define-map permits
  { permit-id: uint }
  {
    owner: principal,
    apartment-unit: (string-ascii 20),
    vehicle-plate: (string-ascii 10),
    created-at: uint,
    expires-at: uint,
    status: (string-ascii 10)
  }
)

(define-map apartment-residents
  { apartment-unit: (string-ascii 20) }
  {
    resident: principal,
    registered-at: uint
  }
)

(define-data-var permit-counter uint u0)
(define-data-var permit-duration uint u31536000)

(define-public (register-resident (apartment-unit (string-ascii 20)))
  (begin
    (map-set apartment-residents
      { apartment-unit: apartment-unit }
      { resident: tx-sender, registered-at: burn-block-height }
    )
    (ok true)
  )
)

(define-public (issue-permit (apartment-unit (string-ascii 20)) (vehicle-plate (string-ascii 10)))
  (let
    (
      (resident (map-get? apartment-residents { apartment-unit: apartment-unit }))
      (new-permit-id (+ (var-get permit-counter) u1))
      (expiry (+ burn-block-height (var-get permit-duration)))
    )
    (if (is-none resident)
      (err ERR-NOT-FOUND)
      (begin
        (map-set permits
          { permit-id: new-permit-id }
          {
            owner: tx-sender,
            apartment-unit: apartment-unit,
            vehicle-plate: vehicle-plate,
            created-at: burn-block-height,
            expires-at: expiry,
            status: "active"
          }
        )
        (var-set permit-counter new-permit-id)
        (ok new-permit-id)
      )
    )
  )
)

(define-public (renew-permit (permit-id uint))
  (let
    (
      (permit (map-get? permits { permit-id: permit-id }))
      (new-expiry (+ burn-block-height (var-get permit-duration)))
    )
    (match permit
      p
      (if (not (is-eq (get owner p) tx-sender))
        (err ERR-UNAUTHORIZED)
        (begin
          (map-set permits
            { permit-id: permit-id }
            (merge p { expires-at: new-expiry, status: "active" })
          )
          (ok true)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (revoke-permit (permit-id uint))
  (let ((permit (map-get? permits { permit-id: permit-id })))
    (match permit
      p
      (if (not (is-eq (get owner p) tx-sender))
        (err ERR-UNAUTHORIZED)
        (begin
          (map-set permits
            { permit-id: permit-id }
            (merge p { status: "revoked" })
          )
          (ok true)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-permit (permit-id uint))
  (map-get? permits { permit-id: permit-id })
)

(define-read-only (get-resident (apartment-unit (string-ascii 20)))
  (map-get? apartment-residents { apartment-unit: apartment-unit })
)

(define-read-only (is-permit-valid (permit-id uint))
  (let ((permit (map-get? permits { permit-id: permit-id })))
    (if (is-none permit)
      (ok false)
      (let ((p (unwrap-panic permit)))
        (ok (and
          (is-eq (get status p) "active")
          (> (get expires-at p) burn-block-height)
        ))
      )
    )
  )
)

(define-public (update-permit-duration (new-duration uint))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (var-set permit-duration new-duration)
      (ok true)
    )
    (err ERR-UNAUTHORIZED)
  )
)
