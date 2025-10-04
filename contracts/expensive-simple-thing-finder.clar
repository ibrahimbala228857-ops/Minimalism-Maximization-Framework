;; title: expensive-simple-thing-finder
;; version: 1.0
;; summary: Locates and validates expensive minimalist items
;; description: A smart contract that finds $300 white t-shirts and $80 notebooks that embody minimalist values

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-PRICE (err u101))
(define-constant ERR-ITEM-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-AESTHETIC-SCORE (err u103))
(define-constant ERR-BRAND-NOT-AUTHENTIC (err u104))
(define-constant MIN-MINIMALIST-PRICE u100)
(define-constant MAX-AESTHETIC-SCORE u100)

;; data vars
(define-data-var total-items-verified uint u0)
(define-data-var contract-version uint u1)

;; data maps
(define-map verified-items
  { item-name: (string-ascii 64) }
  {
    price: uint,
    aesthetic-score: uint,
    brand: (string-ascii 32),
    is-authentic: bool,
    verification-timestamp: uint,
    verifier: principal
  }
)

(define-map user-preferences
  { user: principal }
  {
    max-budget: uint,
    preferred-aesthetic-score: uint,
    preferred-brands: (list 10 (string-ascii 32)),
    minimalist-level: uint
  }
)

(define-map brand-authenticity
  { brand: (string-ascii 32) }
  {
    is-verified: bool,
    verification-date: uint,
    premium-multiplier: uint
  }
)

;; public functions
(define-public (register-brand (brand (string-ascii 32)) (premium-multiplier uint))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (ok (map-set brand-authenticity
      { brand: brand }
      {
        is-verified: true,
        verification-date: stacks-block-height,
        premium-multiplier: premium-multiplier
      }
    ))
    ERR-UNAUTHORIZED
  )
)

(define-public (find-item (item-name (string-ascii 64)) (target-price uint))
  (let
    (
      (existing-item (map-get? verified-items { item-name: item-name }))
    )
    (match existing-item
      some-item
        (if (and
              (>= (get price some-item) (- target-price u50))
              (<= (get price some-item) (+ target-price u50))
              (get is-authentic some-item))
          (ok some-item)
          ERR-ITEM-NOT-FOUND)
      ERR-ITEM-NOT-FOUND
    )
  )
)

(define-public (verify-item (item-name (string-ascii 64)) (price uint) (brand (string-ascii 32)))
  (let
    (
      (aesthetic-score (calculate-aesthetic-score item-name price brand))
      (brand-info (map-get? brand-authenticity { brand: brand }))
      (is-brand-authentic (match brand-info some-info (get is-verified some-info) false))
    )
    (if (validate-minimalist-price price)
      (if (>= aesthetic-score u60)
        (begin
          (map-set verified-items
            { item-name: item-name }
            {
              price: price,
              aesthetic-score: aesthetic-score,
              brand: brand,
              is-authentic: is-brand-authentic,
              verification-timestamp: stacks-block-height,
              verifier: tx-sender
            }
          )
          (var-set total-items-verified (+ (var-get total-items-verified) u1))
          (ok { item-name: item-name, aesthetic-score: aesthetic-score, is-authentic: is-brand-authentic })
        )
        ERR-INSUFFICIENT-AESTHETIC-SCORE
      )
      ERR-INVALID-PRICE
    )
  )
)

(define-public (set-user-preferences (max-budget uint) (preferred-aesthetic-score uint) (preferred-brands (list 10 (string-ascii 32))) (minimalist-level uint))
  (ok (map-set user-preferences
    { user: tx-sender }
    {
      max-budget: max-budget,
      preferred-aesthetic-score: preferred-aesthetic-score,
      preferred-brands: preferred-brands,
      minimalist-level: minimalist-level
    }
  ))
)

(define-public (get-personalized-recommendations (user principal))
  (let
    (
      (user-prefs (map-get? user-preferences { user: user }))
    )
    (match user-prefs
      some-prefs
        (ok {
          max-budget: (get max-budget some-prefs),
          preferred-aesthetic-score: (get preferred-aesthetic-score some-prefs),
          recommended-items: (list "white t-shirt" "organic notebook" "minimalist wallet")
        })
      (err u105)
    )
  )
)

(define-public (calculate-minimalist-score (item-name (string-ascii 64)))
  (let
    (
      (item-info (map-get? verified-items { item-name: item-name }))
    )
    (match item-info
      some-item
        (let
          (
            (price (get price some-item))
            (aesthetic-score (get aesthetic-score some-item))
            (value-per-point (calculate-value-per-aesthetic-point price aesthetic-score))
            (premium-bonus (if (is-premium-item price aesthetic-score) u10 u0))
          )
          (ok {
            item-name: item-name,
            aesthetic-score: aesthetic-score,
            value-per-point: value-per-point,
            premium-bonus: premium-bonus,
            total-minimalist-score: (+ aesthetic-score premium-bonus)
          })
        )
      ERR-ITEM-NOT-FOUND
    )
  )
)

;; read only functions
(define-read-only (get-item-info (item-name (string-ascii 64)))
  (map-get? verified-items { item-name: item-name })
)

(define-read-only (get-user-preferences (user principal))
  (map-get? user-preferences { user: user })
)

(define-read-only (get-brand-info (brand (string-ascii 32)))
  (map-get? brand-authenticity { brand: brand })
)

(define-read-only (get-total-verified-items)
  (var-get total-items-verified)
)

(define-read-only (get-contract-version)
  (var-get contract-version)
)

(define-read-only (is-expensive-enough (price uint))
  (>= price u200)
)

;; private functions
(define-private (calculate-aesthetic-score (item-name (string-ascii 64)) (price uint) (brand (string-ascii 32)))
  (let
    (
      (base-score (if (>= price u200) u80 u50))
      (price-bonus (/ price u10))
      (brand-bonus (match (map-get? brand-authenticity { brand: brand })
        some-brand-info (get premium-multiplier some-brand-info)
        u1))
      (name-score (if (is-eq item-name "white t-shirt") u20 u10))
    )
    (if (<= (+ base-score price-bonus brand-bonus name-score) MAX-AESTHETIC-SCORE)
      (+ base-score price-bonus brand-bonus name-score)
      MAX-AESTHETIC-SCORE)
  )
)

(define-private (validate-minimalist-price (price uint))
  (and (>= price MIN-MINIMALIST-PRICE) (<= price u1000))
)

(define-private (is-premium-item (price uint) (aesthetic-score uint))
  (and (>= price u250) (>= aesthetic-score u70))
)

(define-private (calculate-value-per-aesthetic-point (price uint) (aesthetic-score uint))
  (if (> aesthetic-score u0)
    (/ price aesthetic-score)
    u0)
)
