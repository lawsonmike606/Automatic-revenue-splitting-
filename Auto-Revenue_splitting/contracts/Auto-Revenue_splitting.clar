;; Revenue Splitting Smart Contract
;; Automatically splits incoming revenue among multiple beneficiaries

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-percentage (err u101))
(define-constant err-beneficiary-exists (err u102))
(define-constant err-beneficiary-not-found (err u103))
(define-constant err-no-balance (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-transfer-failed (err u106))
(define-constant err-total-percentage-invalid (err u107))

;; Data Variables
(define-data-var total-revenue-received uint u0)
(define-data-var total-revenue-distributed uint u0)

;; Data Maps
;; Store beneficiaries and their percentage share (in basis points: 10000 = 100%)
(define-map beneficiaries 
    principal 
    {
        percentage: uint,
        total-received: uint,
        active: bool
    }
)

;; Track all beneficiary addresses
(define-map beneficiary-index uint principal)
(define-data-var beneficiary-count uint u0)

;; Initialize contract with beneficiaries
;; Percentage in basis points (e.g., 2500 = 25%, 5000 = 50%)
(define-public (add-beneficiary (beneficiary principal) (percentage uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (and (> percentage u0) (<= percentage u10000)) err-invalid-percentage)
        (asserts! (is-none (map-get? beneficiaries beneficiary)) err-beneficiary-exists)
        
        (map-set beneficiaries beneficiary {
            percentage: percentage,
            total-received: u0,
            active: true
        })
        
        (map-set beneficiary-index (var-get beneficiary-count) beneficiary)
        (var-set beneficiary-count (+ (var-get beneficiary-count) u1))
        
        (ok true)
    )
)

;; Update beneficiary percentage
(define-public (update-beneficiary-percentage (beneficiary principal) (new-percentage uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (and (> new-percentage u0) (<= new-percentage u10000)) err-invalid-percentage)
        
        (match (map-get? beneficiaries beneficiary)
            beneficiary-data 
            (begin
                (map-set beneficiaries beneficiary 
                    (merge beneficiary-data { percentage: new-percentage })
                )
                (ok true)
            )
            err-beneficiary-not-found
        )
    )
)

;; Deactivate a beneficiary (stops future distributions but keeps history)
(define-public (deactivate-beneficiary (beneficiary principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (match (map-get? beneficiaries beneficiary)
            beneficiary-data 
            (begin
                (map-set beneficiaries beneficiary 
                    (merge beneficiary-data { active: false })
                )
                (ok true)
            )
            err-beneficiary-not-found
        )
    )
)

;; Reactivate a beneficiary
(define-public (reactivate-beneficiary (beneficiary principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (match (map-get? beneficiaries beneficiary)
            beneficiary-data 
            (begin
                (map-set beneficiaries beneficiary 
                    (merge beneficiary-data { active: true })
                )
                (ok true)
            )
            err-beneficiary-not-found
        )
    )
)

;; Receive revenue (anyone can send STX to this contract)
(define-public (receive-revenue (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        
        ;; Transfer STX from sender to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update total revenue received
        (var-set total-revenue-received (+ (var-get total-revenue-received) amount))
        
        (ok amount)
    )
)

;; Helper function to process single beneficiary distribution
(define-private (process-beneficiary-distribution (beneficiary-address principal) (total-amount uint))
    (match (map-get? beneficiaries beneficiary-address)
        beneficiary-data
        (if (get active beneficiary-data)
            (let
                (
                    (share (/ (* total-amount (get percentage beneficiary-data)) u10000))
                )
                (if (> share u0)
                    (begin
                        ;; Transfer share to beneficiary
                        (unwrap! (as-contract (stx-transfer? share tx-sender beneficiary-address)) err-transfer-failed)
                        
                        ;; Update beneficiary total received
                        (map-set beneficiaries beneficiary-address 
                            (merge beneficiary-data { 
                                total-received: (+ (get total-received beneficiary-data) share) 
                            })
                        )
                        
                        ;; Update total distributed
                        (var-set total-revenue-distributed 
                            (+ (var-get total-revenue-distributed) share)
                        )
                        
                        (ok share)
                    )
                    (ok u0)
                )
            )
            (ok u0)
        )
        (ok u0)
    )
)

;; Distribute to a single beneficiary by index
(define-public (distribute-to-beneficiary (index uint))
    (let
        (
            (balance (stx-get-balance (as-contract tx-sender)))
        )
        (asserts! (> balance u0) err-no-balance)
        (asserts! (< index (var-get beneficiary-count)) err-beneficiary-not-found)
        
        (match (map-get? beneficiary-index index)
            beneficiary-address
            (process-beneficiary-distribution beneficiary-address balance)
            err-beneficiary-not-found
        )
    )
)

;; Distribute to beneficiary 0
(define-public (distribute-to-beneficiary-0)
    (distribute-to-beneficiary u0)
)

;; Distribute to beneficiary 1
(define-public (distribute-to-beneficiary-1)
    (distribute-to-beneficiary u1)
)

;; Distribute to beneficiary 2
(define-public (distribute-to-beneficiary-2)
    (distribute-to-beneficiary u2)
)

;; Distribute to beneficiary 3
(define-public (distribute-to-beneficiary-3)
    (distribute-to-beneficiary u3)
)

;; Distribute to beneficiary 4
(define-public (distribute-to-beneficiary-4)
    (distribute-to-beneficiary u4)
)

;; Batch distribution for up to 5 beneficiaries
(define-public (distribute-all-5)
    (let
        (
            (balance (stx-get-balance (as-contract tx-sender)))
            (count (var-get beneficiary-count))
        )
        (asserts! (> balance u0) err-no-balance)
        
        ;; Distribute to each beneficiary if they exist
        (and
            (if (>= count u1) (is-ok (distribute-to-beneficiary u0)) true)
            (if (>= count u2) (is-ok (distribute-to-beneficiary u1)) true)
            (if (>= count u3) (is-ok (distribute-to-beneficiary u2)) true)
            (if (>= count u4) (is-ok (distribute-to-beneficiary u3)) true)
            (if (>= count u5) (is-ok (distribute-to-beneficiary u4)) true)
        )
        
        (ok true)
    )
)

;; Batch distribution for up to 10 beneficiaries
(define-public (distribute-all-10)
    (let
        (
            (balance (stx-get-balance (as-contract tx-sender)))
            (count (var-get beneficiary-count))
        )
        (asserts! (> balance u0) err-no-balance)
        
        ;; Distribute to all beneficiaries
        (and
            ;; First 5
            (if (>= count u1) (is-ok (distribute-to-beneficiary u0)) true)
            (if (>= count u2) (is-ok (distribute-to-beneficiary u1)) true)
            (if (>= count u3) (is-ok (distribute-to-beneficiary u2)) true)
            (if (>= count u4) (is-ok (distribute-to-beneficiary u3)) true)
            (if (>= count u5) (is-ok (distribute-to-beneficiary u4)) true)
            
            ;; Next 5
            (if (>= count u6) (is-ok (distribute-to-beneficiary u5)) true)
            (if (>= count u7) (is-ok (distribute-to-beneficiary u6)) true)
            (if (>= count u8) (is-ok (distribute-to-beneficiary u7)) true)
            (if (>= count u9) (is-ok (distribute-to-beneficiary u8)) true)
            (if (>= count u10) (is-ok (distribute-to-beneficiary u9)) true)
        )
        
        (ok true)
    )
)

;; Read-only functions

;; Get beneficiary info
(define-read-only (get-beneficiary-info (beneficiary principal))
    (map-get? beneficiaries beneficiary)
)

;; Get contract balance
(define-read-only (get-contract-balance)
    (ok (stx-get-balance (as-contract tx-sender)))
)

;; Get total revenue received
(define-read-only (get-total-revenue-received)
    (ok (var-get total-revenue-received))
)

;; Get total revenue distributed
(define-read-only (get-total-revenue-distributed)
    (ok (var-get total-revenue-distributed))
)

;; Get total number of beneficiaries
(define-read-only (get-beneficiary-count)
    (ok (var-get beneficiary-count))
)

;; Get beneficiary at index
(define-read-only (get-beneficiary-at-index (index uint))
    (map-get? beneficiary-index index)
)