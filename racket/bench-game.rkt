#lang racket/base
;; Game benchmark: the engine plays itself, level 4, 10 half moves, no shuffle.
;; usage: racket bench-game.rkt
(require "qaranta.rkt" racket/string)
(set-shuffle! #f)
(define plies 10) (define lv 4)
(new-game!) (set-level! lv)
(define t0 (current-inexact-milliseconds))
(define-values (moves total)
  (for/fold ([moves '()] [total 0]) ([i (in-range plies)])
    (define m (think))
    (define s (move2s m))
    (define n (nodes))
    (make-move! m)
    (values (cons s moves) (+ total n))))
(define t (/ (- (current-inexact-milliseconds) t0) 1000.0))
(printf "Racket ~a\n" (version))
(printf "game level ~a, ~a plies: ~a s  ~a nodes  ~a\n" lv plies (real->decimal-string t 3) total
        (string-join (reverse moves) " "))
