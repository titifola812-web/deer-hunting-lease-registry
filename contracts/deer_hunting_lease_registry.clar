;; title: deer_hunting_lease_registry
;; version: 1.0.0
;; summary: Smart contract for Deer Hunting Lease Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-LEASE u400)
(define-constant ERR-EXPIRED u410)

(define-data-var lease-counter uint u0)

(define-map leases
  { lease-id: uint }
  {
    owner: principal,
    property-name: (string-ascii 100),
    acreage: uint,
    annual-fee: uint,
    start-block: uint,
    end-block: uint,
    active: bool
  }
)

(define-map lease-hunters
  { lease-id: uint, hunter: principal }
  {
    registered-at: uint,
    status: (string-ascii 20)
  }
)

(define-map property-owner
  { property-id: (string-ascii 50) }
  { owner: principal }
)

(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-hunter-status (lease-id uint) (hunter principal))
  (map-get? lease-hunters { lease-id: lease-id, hunter: hunter })
)

(define-read-only (get-lease-counter)
  (ok (var-get lease-counter))
)

(define-public (register-lease
  (property-name (string-ascii 100))
  (acreage uint)
  (annual-fee uint)
  (duration-blocks uint)
)
  (let
    (
      (lease-id (var-get lease-counter))
    )
    (if (is-some (map-get? leases { lease-id: lease-id }))
      (err ERR-ALREADY-EXISTS)
      (begin
        (map-set leases
          { lease-id: lease-id }
          {
            owner: tx-sender,
            property-name: property-name,
            acreage: acreage,
            annual-fee: annual-fee,
            start-block: burn-block-height,
            end-block: (+ burn-block-height duration-blocks),
            active: true
          }
        )
        (var-set lease-counter (+ lease-id u1))
        (ok lease-id)
      )
    )
  )
)

(define-public (register-hunter (lease-id uint))
  (let
    (
      (lease (map-get? leases { lease-id: lease-id }))
    )
    (match lease
      lease-data
      (if (and (get active lease-data) (< burn-block-height (get end-block lease-data)))
        (begin
          (map-set lease-hunters
            { lease-id: lease-id, hunter: tx-sender }
            {
              registered-at: burn-block-height,
              status: "active"
            }
          )
          (ok true)
        )
        (err ERR-EXPIRED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (deactivate-lease (lease-id uint))
  (let
    (
      (lease (map-get? leases { lease-id: lease-id }))
    )
    (match lease
      lease-data
      (if (is-eq (get owner lease-data) tx-sender)
        (begin
          (map-set leases
            { lease-id: lease-id }
            (merge lease-data { active: false })
          )
          (ok true)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (remove-hunter (lease-id uint) (hunter principal))
  (let
    (
      (lease (map-get? leases { lease-id: lease-id }))
    )
    (match lease
      lease-data
      (if (is-eq (get owner lease-data) tx-sender)
        (begin
          (map-set lease-hunters
            { lease-id: lease-id, hunter: hunter }
            {
              registered-at: burn-block-height,
              status: "removed"
            }
          )
          (ok true)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)
