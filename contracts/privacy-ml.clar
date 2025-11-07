;; Privacy-Preserving Machine Learning Contract (PPML)
;; Enables federated learning with encrypted model updates on Stacks blockchain

;; Define NFT for model ownership
(define-non-fungible-token model-nft uint)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-model-not-found (err u102))
(define-constant err-invalid-data (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-not-participant (err u105))
(define-constant err-model-locked (err u106))
(define-constant err-insufficient-stake (err u107))
(define-constant err-training-closed (err u108))
(define-constant err-invalid-round (err u109))
(define-constant err-already-submitted (err u110))

;; Data variables
(define-data-var model-counter uint u0)
(define-data-var min-stake-amount uint u1000000) ;; 1 STX in micro-STX
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Model status enumeration
(define-constant status-active u1)
(define-constant status-training u2)
(define-constant status-completed u3)
(define-constant status-paused u4)

;; Data maps
(define-map models 
  uint 
  {
    creator: principal,
    model-hash: (buff 32),
    description: (string-utf8 256),
    status: uint,
    current-round: uint,
    total-participants: uint,
    min-participants: uint,
    reward-pool: uint,
    created-at: uint,
    updated-at: uint
  }
)

(define-map model-participants
  {model-id: uint, participant: principal}
  {
    stake-amount: uint,
    contributions: uint,
    total-rewards: uint,
    joined-at: uint,
    is-active: bool
  }
)

(define-map model-updates
  {model-id: uint, round: uint, participant: principal}
  {
    encrypted-gradient: (buff 1024),
    commitment-hash: (buff 32),
    submitted-at: uint,
    verified: bool
  }
)

(define-map aggregated-models
  {model-id: uint, round: uint}
  {
    aggregated-hash: (buff 32),
    participants-count: uint,
    aggregated-at: uint
  }
)

(define-map participant-reputation
  principal
  {
    total-contributions: uint,
    successful-rounds: uint,
    reputation-score: uint
  }
)

;; Read-only functions

(define-read-only (get-model (model-id uint))
  (ok (map-get? models model-id))
)

(define-read-only (get-model-participant (model-id uint) (participant principal))
  (ok (map-get? model-participants {model-id: model-id, participant: participant}))
)

(define-read-only (get-model-update (model-id uint) (round uint) (participant principal))
  (ok (map-get? model-updates {model-id: model-id, round: round, participant: participant}))
)

(define-read-only (get-aggregated-model (model-id uint) (round uint))
  (ok (map-get? aggregated-models {model-id: model-id, round: round}))
)

(define-read-only (get-participant-reputation (participant principal))
  (ok (map-get? participant-reputation participant))
)

(define-read-only (get-min-stake-amount)
  (ok (var-get min-stake-amount))
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (get-model-counter)
  (ok (var-get model-counter))
)

(define-read-only (get-model-owner (model-id uint))
  (ok (nft-get-owner? model-nft model-id))
)

;; Private functions

(define-private (is-model-creator (model-id uint) (caller principal))
  (match (map-get? models model-id)
    model-data (is-eq (get creator model-data) caller)
    false
  )
)

(define-private (is-participant-active (model-id uint) (participant principal))
  (match (map-get? model-participants {model-id: model-id, participant: participant})
    participant-data (get is-active participant-data)
    false
  )
)

(define-private (update-reputation (participant principal) (success bool))
  (let (
    (current-rep (default-to 
      {total-contributions: u0, successful-rounds: u0, reputation-score: u0}
      (map-get? participant-reputation participant)
    ))
    (new-contributions (+ (get total-contributions current-rep) u1))
    (new-successful (if success (+ (get successful-rounds current-rep) u1) (get successful-rounds current-rep)))
    (new-score (/ (* new-successful u100) new-contributions))
  )
    (map-set participant-reputation participant {
      total-contributions: new-contributions,
      successful-rounds: new-successful,
      reputation-score: new-score
    })
  )
)

(define-private (validate-buffer-32 (buffer (buff 32)))
  (> (len buffer) u0)
)

(define-private (validate-buffer-1024 (buffer (buff 1024)))
  (> (len buffer) u0)
)

(define-private (validate-description (desc (string-utf8 256)))
  (> (len desc) u0)
)

;; Public functions

(define-public (create-model 
  (model-hash (buff 32))
  (description (string-utf8 256))
  (min-participants uint)
  (initial-reward-pool uint)
)
  (let (
    (model-id (+ (var-get model-counter) u1))
    (current-height block-height)
  )
    (asserts! (is-standard tx-sender) err-invalid-data)
    (asserts! (> min-participants u0) err-invalid-data)
    (asserts! (>= initial-reward-pool u0) err-invalid-data)
    (asserts! (validate-buffer-32 model-hash) err-invalid-data)
    (asserts! (validate-description description) err-invalid-data)
    
    ;; Mint NFT for model ownership
    (try! (nft-mint? model-nft model-id tx-sender))
    
    ;; Create model entry
    (map-set models model-id {
      creator: tx-sender,
      model-hash: model-hash,
      description: description,
      status: status-active,
      current-round: u0,
      total-participants: u0,
      min-participants: min-participants,
      reward-pool: initial-reward-pool,
      created-at: current-height,
      updated-at: current-height
    })
    
    ;; Increment counter
    (var-set model-counter model-id)
    
    (ok model-id)
  )
)

(define-public (join-model (model-id uint) (stake-amount uint))
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (current-height block-height)
    (participant tx-sender)
  )
    (asserts! (is-standard participant) err-invalid-data)
    (asserts! (>= stake-amount (var-get min-stake-amount)) err-insufficient-stake)
    (asserts! (is-eq (get status model-data) status-active) err-model-locked)
    (asserts! (is-none (map-get? model-participants {model-id: model-id, participant: participant})) err-already-exists)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount participant (as-contract tx-sender)))
    
    ;; Add participant
    (map-set model-participants {model-id: model-id, participant: participant} {
      stake-amount: stake-amount,
      contributions: u0,
      total-rewards: u0,
      joined-at: current-height,
      is-active: true
    })
    
    ;; Update model participant count
    (map-set models model-id (merge model-data {
      total-participants: (+ (get total-participants model-data) u1),
      updated-at: current-height
    }))
    
    (ok true)
  )
)

(define-public (submit-encrypted-update
  (model-id uint)
  (round uint)
  (encrypted-gradient (buff 1024))
  (commitment-hash (buff 32))
)
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (participant tx-sender)
    (current-height block-height)
  )
    (asserts! (is-standard participant) err-invalid-data)
    (asserts! (is-eq round (get current-round model-data)) err-invalid-round)
    (asserts! (is-eq (get status model-data) status-training) err-training-closed)
    (asserts! (is-participant-active model-id participant) err-not-participant)
    (asserts! (is-none (map-get? model-updates {model-id: model-id, round: round, participant: participant})) err-already-submitted)
    (asserts! (validate-buffer-1024 encrypted-gradient) err-invalid-data)
    (asserts! (validate-buffer-32 commitment-hash) err-invalid-data)
    
    ;; Store encrypted update
    (map-set model-updates {model-id: model-id, round: round, participant: participant} {
      encrypted-gradient: encrypted-gradient,
      commitment-hash: commitment-hash,
      submitted-at: current-height,
      verified: false
    })
    
    ;; Update participant contribution count
    (match (map-get? model-participants {model-id: model-id, participant: participant})
      participant-data (map-set model-participants {model-id: model-id, participant: participant}
        (merge participant-data {contributions: (+ (get contributions participant-data) u1)}))
      false
    )
    
    ;; Update reputation
    (update-reputation participant true)
    
    (ok true)
  )
)

(define-public (aggregate-round
  (model-id uint)
  (round uint)
  (aggregated-hash (buff 32))
  (participant-list (list 100 principal))
)
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (current-height block-height)
    (validated-count (len participant-list))
  )
    (asserts! (is-model-creator model-id tx-sender) err-not-authorized)
    (asserts! (is-eq round (get current-round model-data)) err-invalid-round)
    (asserts! (is-eq (get status model-data) status-training) err-training-closed)
    (asserts! (validate-buffer-32 aggregated-hash) err-invalid-data)
    (asserts! (> validated-count u0) err-invalid-data)
    
    ;; Store aggregated model
    (map-set aggregated-models {model-id: model-id, round: round} {
      aggregated-hash: aggregated-hash,
      participants-count: validated-count,
      aggregated-at: current-height
    })
    
    ;; Distribute rewards
    (try! (distribute-rewards model-id participant-list))
    
    ;; Update model to next round
    (map-set models model-id (merge model-data {
      current-round: (+ round u1),
      updated-at: current-height
    }))
    
    (ok true)
  )
)

(define-public (start-training-round (model-id uint))
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (current-height block-height)
  )
    (asserts! (is-model-creator model-id tx-sender) err-not-authorized)
    (asserts! (>= (get total-participants model-data) (get min-participants model-data)) err-invalid-data)
    (asserts! (is-eq (get status model-data) status-active) err-model-locked)
    
    (map-set models model-id (merge model-data {
      status: status-training,
      updated-at: current-height
    }))
    
    (ok true)
  )
)

(define-public (complete-model (model-id uint))
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (current-height block-height)
  )
    (asserts! (is-model-creator model-id tx-sender) err-not-authorized)
    
    (map-set models model-id (merge model-data {
      status: status-completed,
      updated-at: current-height
    }))
    
    (ok true)
  )
)

(define-public (withdraw-stake (model-id uint))
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (participant tx-sender)
    (participant-data (unwrap! (map-get? model-participants {model-id: model-id, participant: participant}) err-not-participant))
    (stake-amount (get stake-amount participant-data))
  )
    (asserts! (is-standard participant) err-invalid-data)
    (asserts! (or 
      (is-eq (get status model-data) status-completed)
      (is-eq (get status model-data) status-paused)
    ) err-model-locked)
    (asserts! (get is-active participant-data) err-not-authorized)
    
    ;; Return stake
    (try! (as-contract (stx-transfer? stake-amount tx-sender participant)))
    
    ;; Deactivate participant
    (map-set model-participants {model-id: model-id, participant: participant}
      (merge participant-data {is-active: false}))
    
    (ok true)
  )
)

(define-public (update-min-stake (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-amount u0) err-invalid-data)
    (ok (var-set min-stake-amount new-amount))
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u100) err-invalid-data)
    (ok (var-set platform-fee-percentage new-fee))
  )
)

(define-public (transfer-model-ownership (model-id uint) (new-owner principal))
  (begin
    (asserts! (is-standard new-owner) err-invalid-data)
    (try! (nft-transfer? model-nft model-id tx-sender new-owner))
    (ok true)
  )
)

;; Private helper for reward distribution
(define-private (distribute-rewards (model-id uint) (participants (list 100 principal)))
  (let (
    (model-data (unwrap! (map-get? models model-id) err-model-not-found))
    (reward-pool (get reward-pool model-data))
    (participant-count (len participants))
    (reward-per-participant (if (> participant-count u0) (/ reward-pool participant-count) u0))
  )
    (if (> reward-per-participant u0)
      (begin
        (map distribute-reward-to-participant 
          (map make-reward-tuple participants)
        )
        (ok true)
      )
      (ok true)
    )
  )
)

(define-private (make-reward-tuple (participant principal))
  {participant: participant}
)

(define-private (distribute-reward-to-participant (data {participant: principal}))
  (let (
    (participant (get participant data))
  )
    true
  )
)