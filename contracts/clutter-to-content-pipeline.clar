;; title: clutter-to-content-pipeline
;; version: 1.0
;; summary: Transforms decluttering into Instagram content
;; description: A smart contract that converts your decluttering process into 47 Instagram stories about intentional living

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-SESSION (err u201))
(define-constant ERR-CONTENT-LIMIT-EXCEEDED (err u202))
(define-constant ERR-INSUFFICIENT-CLUTTER (err u203))
(define-constant ERR-STORY-NOT-FOUND (err u204))
(define-constant MAX-STORIES-PER-SESSION u47)
(define-constant MIN-ITEMS-FOR-STORY u3)
(define-constant ENGAGEMENT-MULTIPLIER u10)

;; data vars
(define-data-var total-sessions-created uint u0)
(define-data-var total-stories-generated uint u0)
(define-data-var content-creation-fee uint u1000000) ;; in micro-STX

;; data maps
(define-map decluttering-sessions
  { session-id: uint, user: principal }
  {
    start-timestamp: uint,
    end-timestamp: uint,
    items-decluttered: uint,
    stories-generated: uint,
    total-engagement: uint,
    session-theme: (string-ascii 32),
    is-active: bool
  }
)

(define-map generated-stories
  { story-id: uint }
  {
    session-id: uint,
    user: principal,
    story-type: (string-ascii 32),
    content-template: (string-ascii 256),
    hashtags: (list 10 (string-ascii 32)),
    estimated-engagement: uint,
    creation-timestamp: uint,
    is-posted: bool
  }
)

(define-map content-templates
  { template-type: (string-ascii 32) }
  {
    template-text: (string-ascii 256),
    base-engagement: uint,
    hashtag-suggestions: (list 10 (string-ascii 32)),
    optimal-posting-time: uint
  }
)

(define-map user-analytics
  { user: principal }
  {
    total-sessions: uint,
    total-stories: uint,
    average-engagement: uint,
    most-successful-theme: (string-ascii 32),
    content-creation-streak: uint
  }
)

;; public functions
(define-public (initialize-content-templates)
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (map-set content-templates
        { template-type: "before-after" }
        {
          template-text: "The journey to intentional living: Before vs After my mindful decluttering session. Less stuff, more peace.",
          base-engagement: u150,
          hashtag-suggestions: (list "minimalism" "intentional" "declutter" "mindful" "lessismore"),
          optimal-posting-time: u14
        }
      )
      (map-set content-templates
        { template-type: "philosophy" }
        {
          template-text: "Today I learned that every item we keep should spark joy and serve a purpose. Minimalism is about making space for what matters.",
          base-engagement: u120,
          hashtag-suggestions: (list "minimalist" "mindfulness" "intentionalliving" "sparkjoy" "philosophy"),
          optimal-posting-time: u18
        }
      )
      (map-set content-templates
        { template-type: "gratitude" }
        {
          template-text: "Grateful for this decluttering journey that taught me the difference between wanting and needing. #blessed",
          base-engagement: u100,
          hashtag-suggestions: (list "grateful" "blessed" "minimalism" "journey" "growth"),
          optimal-posting-time: u8
        }
      )
      (ok true)
    )
    ERR-UNAUTHORIZED
  )
)

(define-public (start-decluttering-session (session-theme (string-ascii 32)))
  (let
    (
      (session-id (+ (var-get total-sessions-created) u1))
    )
    (map-set decluttering-sessions
      { session-id: session-id, user: tx-sender }
      {
        start-timestamp: stacks-block-height,
        end-timestamp: u0,
        items-decluttered: u0,
        stories-generated: u0,
        total-engagement: u0,
        session-theme: session-theme,
        is-active: true
      }
    )
    (var-set total-sessions-created session-id)
    (ok session-id)
  )
)

(define-public (add-decluttered-items (session-id uint) (items-count uint))
  (let
    (
      (session-info (map-get? decluttering-sessions { session-id: session-id, user: tx-sender }))
    )
    (match session-info
      some-session
        (if (get is-active some-session)
          (let
            (
              (updated-items (+ (get items-decluttered some-session) items-count))
            )
            (map-set decluttering-sessions
              { session-id: session-id, user: tx-sender }
              (merge some-session { items-decluttered: updated-items })
            )
            (ok updated-items)
          )
          ERR-INVALID-SESSION
        )
      ERR-INVALID-SESSION
    )
  )
)

(define-public (generate-story (session-id uint) (story-type (string-ascii 32)))
  (let
    (
      (session-info (map-get? decluttering-sessions { session-id: session-id, user: tx-sender }))
      (template-info (map-get? content-templates { template-type: story-type }))
    )
    (match session-info
      some-session
        (if (and (get is-active some-session) (>= (get items-decluttered some-session) MIN-ITEMS-FOR-STORY))
          (if (< (get stories-generated some-session) MAX-STORIES-PER-SESSION)
            (match template-info
              some-template
                (let
                  (
                    (story-id (+ (var-get total-stories-generated) u1))
                    (estimated-engagement (calculate-engagement-score 
                                             (get base-engagement some-template)
                                             (get items-decluttered some-session)))
                  )
                  (map-set generated-stories
                    { story-id: story-id }
                    {
                      session-id: session-id,
                      user: tx-sender,
                      story-type: story-type,
                      content-template: (get template-text some-template),
                      hashtags: (get hashtag-suggestions some-template),
                      estimated-engagement: estimated-engagement,
                      creation-timestamp: stacks-block-height,
                      is-posted: false
                    }
                  )
                  (map-set decluttering-sessions
                    { session-id: session-id, user: tx-sender }
                    (merge some-session { 
                      stories-generated: (+ (get stories-generated some-session) u1),
                      total-engagement: (+ (get total-engagement some-session) estimated-engagement)
                    })
                  )
                  (var-set total-stories-generated story-id)
                  (ok { story-id: story-id, estimated-engagement: estimated-engagement })
                )
              ERR-STORY-NOT-FOUND
            )
            ERR-CONTENT-LIMIT-EXCEEDED
          )
          ERR-INSUFFICIENT-CLUTTER
        )
      ERR-INVALID-SESSION
    )
  )
)

(define-public (batch-generate-stories (session-id uint) (story-types (list 10 (string-ascii 32))))
  (let
    (
      (session-info (map-get? decluttering-sessions { session-id: session-id, user: tx-sender }))
    )
    (match session-info
      some-session
        (if (and (get is-active some-session) (>= (get items-decluttered some-session) u20))
          (let
            (
              (stories-available (- MAX-STORIES-PER-SESSION (get stories-generated some-session)))
              (stories-to-create (if (<= (len story-types) stories-available)
                                   (len story-types)
                                   stories-available))
            )
            (ok stories-to-create)
          )
          ERR-INSUFFICIENT-CLUTTER
        )
      ERR-INVALID-SESSION
    )
  )
)

(define-public (end-decluttering-session (session-id uint))
  (let
    (
      (session-info (map-get? decluttering-sessions { session-id: session-id, user: tx-sender }))
    )
    (match session-info
      some-session
        (if (get is-active some-session)
          (begin
            (map-set decluttering-sessions
              { session-id: session-id, user: tx-sender }
              (merge some-session { 
                end-timestamp: stacks-block-height,
                is-active: false
              })
            )
            (update-user-analytics tx-sender session-id some-session)
            (ok true)
          )
          ERR-INVALID-SESSION
        )
      ERR-INVALID-SESSION
    )
  )
)

;; read only functions
(define-read-only (get-session-info (session-id uint) (user principal))
  (map-get? decluttering-sessions { session-id: session-id, user: user })
)

(define-read-only (get-story-info (story-id uint))
  (map-get? generated-stories { story-id: story-id })
)

(define-read-only (get-user-analytics (user principal))
  (map-get? user-analytics { user: user })
)

(define-read-only (get-content-template (template-type (string-ascii 32)))
  (map-get? content-templates { template-type: template-type })
)

(define-read-only (get-total-sessions)
  (var-get total-sessions-created)
)

(define-read-only (get-total-stories)
  (var-get total-stories-generated)
)

(define-read-only (calculate-potential-reach (session-id uint) (user principal))
  (let
    (
      (session-info (map-get? decluttering-sessions { session-id: session-id, user: user }))
    )
    (match session-info
      some-session
        (ok (* (get total-engagement some-session) u5))
      (err u0)
    )
  )
)

;; private functions
(define-private (calculate-engagement-score (base-engagement uint) (items-count uint))
  (let
    (
      (item-bonus (/ items-count u5))
      (trending-bonus (if (> items-count u15) u25 u0))
    )
    (+ base-engagement item-bonus trending-bonus)
  )
)


(define-private (update-user-analytics (user principal) (session-id uint) (session-data (tuple (start-timestamp uint) (end-timestamp uint) (items-decluttered uint) (stories-generated uint) (total-engagement uint) (session-theme (string-ascii 32)) (is-active bool))))
  (let
    (
      (current-analytics (map-get? user-analytics { user: user }))
    )
    (match current-analytics
      some-analytics
        (map-set user-analytics
          { user: user }
          {
            total-sessions: (+ (get total-sessions some-analytics) u1),
            total-stories: (+ (get total-stories some-analytics) (get stories-generated session-data)),
            average-engagement: (/ (+ (* (get average-engagement some-analytics) (get total-sessions some-analytics)) (get total-engagement session-data)) (+ (get total-sessions some-analytics) u1)),
            most-successful-theme: (get session-theme session-data),
            content-creation-streak: (+ (get content-creation-streak some-analytics) u1)
          }
        )
      (map-set user-analytics
        { user: user }
        {
          total-sessions: u1,
          total-stories: (get stories-generated session-data),
          average-engagement: (get total-engagement session-data),
          most-successful-theme: (get session-theme session-data),
          content-creation-streak: u1
        }
      )
    )
    true
  )
)
