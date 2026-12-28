#lang racket/base
;; QARANTA engine in Racket (Racket CS 8). It draws nothing.
;; Port of examples/games/qaranta/qaranta.fs (Lugforth), same design as ../lua/qaranta.lua.
;; QARANTA, its rules and pieces: (c) 2026 Steve Gardner (explaya),
;; https://qarantagame.itch.io/qaranta. This port is under the same licence as
;; the rules, CC BY-NC 4.0: https://creativecommons.org/licenses/by-nc/4.0/
;;
;; Squares 0..63 (row*8+col, row 0 = rank 8, col 0 = file a). Pieces 0..7: 0-3
;; white, 4-7 black; Diamond, Triangle, Square, Circle. Inside, a 10x10 grid
;; (cells 1..100, a border around the 8x8 board); a move is
;; piece*16384 + from*128 + to (grid cells). The lists of moves and of scores
;; are 0-based, like the Forth.
(require racket/fixnum)
(provide side nmoves nodes level set-level! set-shuffle! set-state! seed!
         sq2g g2sq piece-kind piece-side piece-sq stamina-left piece-at void?
         clear-board! place! make-void! m-piece m-from m-to
         legal legal-move outcome make-move! unmake-move! new-game!
         sq2s move2s s2sq parse-move think)

(define stamina 7)
(define win-score 10000)
(define grid (make-fxvector 101 0))
(define pos (make-fxvector 8 0))
(define used (make-fxvector 8 0))
(define history (make-fxvector 66 0))
(define mlist (make-fxvector 2000 0))
(define scores (make-fxvector 2000 0))
(define cuts (make-fxvector 801 0))
(define seen (make-fxvector 101 0))
(define queue (make-fxvector 72 0))
(define mtop 0) (define ply 0) (define stampc 0)
(define num-legal 0) (define search-depth 2) (define noise 0)
(define rng (remainder 20261210 65536))
(define cur-side 0) (define cur-nmoves 0) (define cur-level 3) (define cur-nodes 0)
(define shuffle-on #t)

(define (side) cur-side)
(define (nmoves) cur-nmoves)
(define (nodes) cur-nodes)
(define (level) cur-level)
(define (set-level! n) (set! cur-level n))
(define (set-shuffle! b) (set! shuffle-on b))
(define (set-state! s n) (set! cur-side s) (set! cur-nmoves n))
(define (seed! s) (set! rng (remainder s 65536)))

;; depth, noise per level
(define strengths (vector #f '(1 . 40) '(1 . 0) '(2 . 0) '(3 . 0) '(4 . 0)))

(define pdirs
  (for/vector ([p (in-range 8)])
    (define k (remainder p 4))
    (cond [(= k 0) (fxvector -10 10 1 -1)]
          [(= k 1) (if (>= p 4) (fxvector 10 1 -1) (fxvector -10 1 -1))]
          [(= k 2) (fxvector -9 -11 9 11)]
          [else (fxvector -10 10 1 -1 -9 -11 9 11)])))

(define (sq2g sq) (fx+ (fx+ (fx* (fx+ (fxquotient sq 8) 1) 10) (fxremainder sq 8)) 2))
(define (g2sq g)
  (define g0 (fx- g 1))
  (fx+ (fx* (fx- (fxquotient g0 10) 1) 8) (fx- (fxremainder g0 10) 1)))

(define (piece-kind p) (fxremainder p 4))
(define (piece-side p) (fxquotient p 4))
(define (piece-sq p) (g2sq (fxvector-ref pos p)))
(define (stamina-left p) (fx- stamina (fxvector-ref used p)))
(define (piece-at sq) (let ([c (fxvector-ref grid (sq2g sq))]) (if (fx> c 0) (fx- c 1) -1)))
(define (void? sq) (fx= (fxvector-ref grid (sq2g sq)) -2))

(define (clear-board!)
  (for ([i (in-range 1 101)]) (fxvector-set! grid i -1))
  (for* ([r (in-range 8)] [c (in-range 8)]) (fxvector-set! grid (sq2g (+ (* r 8) c)) 0))
  (for ([i (in-range 8)]) (fxvector-set! used i stamina) (fxvector-set! pos i 0))) ; absent: tired
(define (place! p sq n)
  (define g (sq2g sq))
  (fxvector-set! pos p g) (fxvector-set! grid g (fx+ p 1)) (fxvector-set! used p n))
(define (make-void! sq) (fxvector-set! grid (sq2g sq) -2))

(define (m-piece m) (fxrshift m 14))
(define (m-from-g m) (fxand (fxrshift m 7) 127))
(define (m-to-g m) (fxand m 127))
(define (m-from m) (g2sq (m-from-g m)))
(define (m-to m) (g2sq (m-to-g m)))

(define (gen-piece p)
  (when (fx< (fxvector-ref used p) stamina)
    (define from (fxvector-ref pos p))
    (define base (fx+ (fx* p 16384) (fx* from 128)))
    (define dirs (vector-ref pdirs p))
    (for ([k (in-range (fxvector-length dirs))])
      (define d (fxvector-ref dirs k))
      (let loop ([g (fx+ from d)])
        (when (fx= (fxvector-ref grid g) 0)
          (fxvector-set! mlist mtop (fx+ base g))
          (set! mtop (fx+ mtop 1))
          (loop (fx+ g d)))))))
(define (gen)
  (define base mtop)
  (define b (fx* cur-side 4))
  (gen-piece b) (gen-piece (fx+ b 1)) (gen-piece (fx+ b 2)) (gen-piece (fx+ b 3))
  (fx- mtop base))
(define (legal) (set! mtop 0) (gen))
(define (legal-move i) (fxvector-ref mlist i))

(define (piece-moves? p)
  (and (fx< (fxvector-ref used p) stamina)
       (let ([from (fxvector-ref pos p)] [dirs (vector-ref pdirs p)])
         (for/or ([k (in-range (fxvector-length dirs))])
           (fx= (fxvector-ref grid (fx+ from (fxvector-ref dirs k))) 0)))))
(define (can-move? s)
  (define b (fx* s 4))
  (or (piece-moves? b) (piece-moves? (fx+ b 1)) (piece-moves? (fx+ b 2)) (piece-moves? (fx+ b 3))))
(define (outcome) (if (can-move? cur-side) 0 1))

(define (make-move! m)
  (define n (fx+ cur-nmoves 1))
  (set! cur-nmoves n) (fxvector-set! history n m)
  (define p (fxrshift m 14))
  (define to (fxand m 127))
  (fxvector-set! grid (m-from-g m) -2)
  (fxvector-set! grid to (fx+ p 1)) (fxvector-set! pos p to)
  (fxvector-set! used p (fx+ (fxvector-ref used p) 1))
  (set! cur-side (fx- 1 cur-side)))
(define (unmake-move!)
  (define n cur-nmoves)
  (unless (fx= n 0)
    (define m (fxvector-ref history n))
    (set! cur-nmoves (fx- n 1))
    (define p (fxrshift m 14))
    (define from (m-from-g m))
    (fxvector-set! grid (fxand m 127) 0) (fxvector-set! grid from (fx+ p 1))
    (fxvector-set! pos p from)
    (fxvector-set! used p (fx- (fxvector-ref used p) 1))
    (set! cur-side (fx- 1 cur-side))))

(define start '((0 7 0) (1 6 2) (2 5 4) (3 4 6) (4 0 7) (5 1 5) (6 2 3) (7 3 1)))
(define (new-game!)
  (clear-board!) (set! cur-side 0) (set! cur-nmoves 0) (set! mtop 0)
  (for ([s (in-list start)]) (place! (car s) (+ (* (cadr s) 8) (caddr s)) 0)))

;; writing and reading moves
(define (sq2s sq)
  (string-append (string (integer->char (+ 97 (remainder sq 8))))
                 (number->string (- 8 (quotient sq 8)))))
(define (move2s m) (string-append (sq2s (m-from m)) "-" (sq2s (m-to m))))
(define (s2sq s) ; "e3" -> square or -1
  (cond [(< (string-length s) 2) -1]
        [else
         (define col (- (char->integer (char-downcase (string-ref s 0))) 97))
         (define row (string->number (string (string-ref s 1))))
         (if (and row (exact-integer? row) (>= col 0) (<= col 7) (>= row 1) (<= row 8))
             (+ (* (- 8 row) 8) col)
             -1)]))
(define (parse-move s) ; "e3-g5": a legal move, or 0
  (cond [(< (string-length s) 5) 0]
        [else
         (define f (s2sq (substring s 0 2)))
         (define t (s2sq (substring s 3 5)))
         (if (or (< f 0) (< t 0))
             0
             (let ([n (legal)])
               (or (for/first ([i (in-range n)]
                               #:when (let ([m (fxvector-ref mlist i)])
                                        (and (= (m-from m) f) (= (m-to m) t))))
                     (fxvector-ref mlist i))
                   0)))]))

;; the search
(define (reach p limit) ; free squares p can reach, flood fill
  (set! stampc (fx+ stampc 1))
  (define start (fxvector-ref pos p))
  (fxvector-set! seen start stampc) (fxvector-set! queue 1 start)
  (define dirs (vector-ref pdirs p))
  (define nd (fxvector-length dirs))
  (let loop ([qhead 0] [qtail 1])
    (cond
      [(and (fx< qhead qtail) (fx< qtail (fx+ limit 1)))
       (define g (fxvector-ref queue (fx+ qhead 1)))
       (define qt
         (for/fold ([qt qtail]) ([k (in-range nd)])
           (define d (fxvector-ref dirs k))
           (let walk ([h (fx+ g d)] [qt qt])
             (cond
               [(fx= (fxvector-ref grid h) 0)
                (cond
                  [(not (fx= (fxvector-ref seen h) stampc))
                   (fxvector-set! seen h stampc)
                   (cond [(fx< qt 64) (fxvector-set! queue (fx+ qt 1) h) (walk (fx+ h d) (fx+ qt 1))]
                         [else (walk (fx+ h d) qt)])]
                  [else (walk (fx+ h d) qt)])]
               [else qt]))))
       (loop (fx+ qhead 1) qt)]
      [else (let ([n (fx- qtail 1)]) (if (fx< n limit) n limit))])))
(define (moves-left s)
  (define b (fx* s 4))
  (for/fold ([n 0]) ([p (in-range b (fx+ b 4))])
    (define k (fx- stamina (fxvector-ref used p)))
    (if (fx> k 0) (fx+ n (reach p k)) n)))
(define (mobility s)
  (define old cur-side) (define base mtop)
  (set! cur-side s)
  (define n (gen))
  (set! mtop base) (set! cur-side old)
  n)
(define (evaluate-side)
  (define s cur-side)
  (fx- (fx+ (fx* (fx- (moves-left s) (moves-left (fx- 1 s))) 16) (mobility s)) (mobility (fx- 1 s))))

(define (cut-cell m) (fx+ (fx* (fxrshift m 14) 100) (fxand m 127)))
(define (best-first k n) ; k..n-1 on mlist
  (define-values (b bv)
    (for/fold ([b k] [bv (fxvector-ref cuts (cut-cell (fxvector-ref mlist k)))])
              ([i (in-range (fx+ k 1) n)])
      (define v (fxvector-ref cuts (cut-cell (fxvector-ref mlist i))))
      (if (fx> v bv) (values i v) (values b bv))))
  (unless (fx= b k)
    (define t (fxvector-ref mlist b))
    (fxvector-set! mlist b (fxvector-ref mlist k))
    (fxvector-set! mlist k t)))

(define (alpha-beta alpha beta depth)
  (set! cur-nodes (fx+ cur-nodes 1))
  (cond
    [(fx= depth 0)
     (if (can-move? cur-side) (evaluate-side) (fx- ply win-score))]
    [else
     (define base mtop)
     (cond
       [(fx= (gen) 0) (set! mtop base) (fx- ply win-score)]
       [else
        (define top mtop)
        (define result
          (let loop ([i base] [alpha alpha])
            (cond
              [(fx>= i top) alpha]
              [else
               (when (fx> depth 1) (best-first i top))
               (define m (fxvector-ref mlist i))
               (make-move! m) (set! ply (fx+ ply 1))
               (define s
                 (if (fx= i base)
                     (fx- 0 (alpha-beta (fx- 0 beta) (fx- 0 alpha) (fx- depth 1)))
                     (let ([s (fx- 0 (alpha-beta (fx- (fx- 0 alpha) 1) (fx- 0 alpha) (fx- depth 1)))])
                       (if (and (fx> s alpha) (fx< s beta))
                           (fx- 0 (alpha-beta (fx- 0 beta) (fx- 1 s) (fx- depth 1)))
                           s))))
               (set! ply (fx- ply 1)) (unmake-move!)
               (define a (if (fx> s alpha) s alpha))
               (cond
                 [(fx>= a beta)
                  (define c (cut-cell m))
                  (fxvector-set! cuts c (fx+ (fxvector-ref cuts c) (fx* depth depth)))
                  a]
                 [else (loop (fx+ i 1) a)])])))
        (set! mtop base)
        result])]))

(define (random-n n)
  (cond [(< n 2) 0]
        [else (set! rng (remainder (+ (* rng 25173) 13849) 65536))
              (remainder (quotient rng 16) n)]))
(define (swap-both! i j)
  (define m (fxvector-ref mlist i)) (define s (fxvector-ref scores i))
  (fxvector-set! mlist i (fxvector-ref mlist j)) (fxvector-set! scores i (fxvector-ref scores j))
  (fxvector-set! mlist j m) (fxvector-set! scores j s))
(define (shuffle!)
  (for ([i (in-range (- num-legal 1))])
    (define j (random-n (+ i 2)))
    (define t (fxvector-ref mlist i))
    (fxvector-set! mlist i (fxvector-ref mlist j))
    (fxvector-set! mlist j t)))
(define (sort-root!)
  (for ([i (in-range 1 num-legal)])
    (let loop ([j i])
      (when (and (> j 0) (< (fxvector-ref scores (- j 1)) (fxvector-ref scores j)))
        (swap-both! (- j 1) j)
        (loop (- j 1))))))
(define (root depth full)
  (for/fold ([alpha (- (+ win-score 1))]) ([i (in-range num-legal)])
    (make-move! (fxvector-ref mlist i)) (set! ply 1)
    (define s
      (if (or (= i 0) full)
          (- (alpha-beta (- (+ win-score 1)) (if full (+ win-score 1) (- alpha)) (- depth 1)))
          (let ([s (- (alpha-beta (- (- alpha) 1) (- alpha) (- depth 1)))])
            (if (> s alpha)
                (- (alpha-beta (- (+ win-score 1)) (- 1 s) (- depth 1)))
                s))))
    (set! ply 0) (unmake-move!)
    (fxvector-set! scores i s)
    (if (> s alpha) s alpha)))
(define (choose-move)
  (define s0 (fxvector-ref scores 0))
  (cond
    [(or (= noise 0) (> (abs s0) (- win-score 100))) (fxvector-ref mlist 0)]
    [else
     (define-values (best-i best)
       (for/fold ([bi 0] [best (* -2 win-score)]) ([i (in-range num-legal)])
         (define v (+ (fxvector-ref scores i) (random-n noise)))
         (if (< best v) (values i v) (values bi best))))
     (fxvector-ref mlist best-i)]))
(define (think)
  (define lv (and (<= 1 cur-level 5) (vector-ref strengths cur-level)))
  (when lv (set! search-depth (car lv)) (set! noise (cdr lv)))
  (set! cur-nodes 0)
  (for ([i (in-range 1 801)]) (fxvector-set! cuts i 0))
  (set! num-legal (legal))
  (cond
    [(= num-legal 0) 0]
    [(= num-legal 1) (fxvector-ref mlist 0)]
    [else
     (when shuffle-on (shuffle!))
     (define dmax (if (> search-depth 1) search-depth 1))
     (let loop ([d 1])
       (when (<= d dmax)
         (root d (and (not (= noise 0)) (= d dmax)))
         (sort-root!)
         (unless (> (abs (fxvector-ref scores 0)) (- win-score 100))
           (loop (+ d 1)))))
     (choose-move)]))
