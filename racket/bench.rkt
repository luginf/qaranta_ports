#lang racket/base
;; Benchmark: think time from the starting position, levels 2..5, no shuffle
;; (same nodes as every port). Best of 3 runs, level 5 once.  usage: racket bench.rkt
(require "qaranta.rkt")
(set-shuffle! #f)
(printf "Racket ~a\n" (version))
(for ([lv (in-range 2 6)])
  (define-values (best mv)
    (for/fold ([best 1e9] [mv 0]) ([r (in-range (if (= lv 5) 1 3))])
      (new-game!) (set-level! lv)
      (define t0 (current-inexact-milliseconds))
      (define m (think))
      (define t (/ (- (current-inexact-milliseconds) t0) 1000.0))
      (values (min best t) m)))
  (printf "level ~a: ~a s  ~a nodes  move ~a\n" lv (real->decimal-string best 3) (nodes) (move2s mv)))
