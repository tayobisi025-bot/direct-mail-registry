;; title: direct_mail_registry
;; version: 1.0.0
;; summary: Smart contract for Direct Mail Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-ADDRESS u400)

(define-data-var registry-owner principal tx-sender)
(define-data-var total-registrations uint u0)

(define-map mailbox-registrations
  { address: principal }
  {
    owner: principal,
    registered-at: uint,
    opt-out: bool,
    mail-count: uint,
    last-delivery: uint
  }
)

(define-map delivery-records
  { delivery-id: uint }
  {
    recipient: principal,
    sender: (string-ascii 100),
    delivered-at: uint,
    confirmed: bool
  }
)

(define-map mailbox-preferences
  { address: principal }
  {
    max-mail-per-month: uint,
    preferred-categories: (string-ascii 256),
    do-not-disturb: bool
  }
)

(define-public (register-mailbox)
  (let (
    (caller tx-sender)
    (existing (map-get? mailbox-registrations { address: caller }))
  )
    (match existing
      registration (err ERR-ALREADY-EXISTS)
      (begin
        (map-set mailbox-registrations
          { address: caller }
          {
            owner: caller,
            registered-at: burn-block-height,
            opt-out: false,
            mail-count: u0,
            last-delivery: u0
          }
        )
        (var-set total-registrations (+ (var-get total-registrations) u1))
        (ok true)
      )
    )
  )
)

(define-public (set-preferences (max-mail uint) (categories (string-ascii 256)) (dnd bool))
  (let (
    (caller tx-sender)
    (registration (map-get? mailbox-registrations { address: caller }))
  )
    (match registration
      reg (begin
        (map-set mailbox-preferences
          { address: caller }
          {
            max-mail-per-month: max-mail,
            preferred-categories: categories,
            do-not-disturb: dnd
          }
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (opt-out-mail)
  (let (
    (caller tx-sender)
    (registration (map-get? mailbox-registrations { address: caller }))
  )
    (match registration
      reg (begin
        (map-set mailbox-registrations
          { address: caller }
          {
            owner: (get owner reg),
            registered-at: (get registered-at reg),
            opt-out: true,
            mail-count: (get mail-count reg),
            last-delivery: (get last-delivery reg)
          }
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (record-delivery (recipient principal) (sender (string-ascii 100)))
  (let (
    (caller tx-sender)
    (registration (map-get? mailbox-registrations { address: recipient }))
    (delivery-id (var-get total-registrations))
  )
    (match registration
      reg (if (get opt-out reg)
        (err ERR-UNAUTHORIZED)
        (begin
          (map-set delivery-records
            { delivery-id: delivery-id }
            {
              recipient: recipient,
              sender: sender,
              delivered-at: burn-block-height,
              confirmed: false
            }
          )
          (map-set mailbox-registrations
            { address: recipient }
            {
              owner: (get owner reg),
              registered-at: (get registered-at reg),
              opt-out: (get opt-out reg),
              mail-count: (+ (get mail-count reg) u1),
              last-delivery: burn-block-height
            }
          )
          (ok delivery-id)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (confirm-delivery (delivery-id uint))
  (let (
    (record (map-get? delivery-records { delivery-id: delivery-id }))
  )
    (match record
      delivery (begin
        (map-set delivery-records
          { delivery-id: delivery-id }
          {
            recipient: (get recipient delivery),
            sender: (get sender delivery),
            delivered-at: (get delivered-at delivery),
            confirmed: true
          }
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-registration (address principal))
  (map-get? mailbox-registrations { address: address })
)

(define-read-only (get-preferences (address principal))
  (map-get? mailbox-preferences { address: address })
)

(define-read-only (get-delivery-record (delivery-id uint))
  (map-get? delivery-records { delivery-id: delivery-id })
)
