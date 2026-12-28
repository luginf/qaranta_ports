#lang racket/gui
;; QARANTA with racket/gui:  racket gui.rkt   (resizable window)
;; Mouse: click a piece, then a green dot. Keys: n new, u undo, f change sides,
;; t two players / against the computer, 1-5 level. Buttons on the top bar too.
;; QARANTA: (c) 2026 Steve Gardner (explaya), CC BY-NC 4.0.
(require "qaranta.rkt")

(define computer 1) (define flipped #f) (define selected -1) (define last-move 0)
(define lv 3) (define bar 36) (define cell 60) (define ox 0) (define oy 36)
(define thinking #f)

(define (computer-turn?) (and (= (side) computer) (= (outcome) 0)))
(define (legal-list) (for/list ([i (in-range (legal))]) (legal-move i)))
(define (targets)
  (if (< selected 0) '()
      (for/list ([m (in-list (legal-list))] #:when (= (m-piece m) selected)) (m-to m))))
(define (movable? sq)
  (define p (piece-at sq))
  (and (>= p 0) (= (piece-side p) (side))
       (for/or ([m (in-list (legal-list))]) (= (m-piece m) p))))
(define (play! m) (set! last-move m) (make-move! m) (set! selected -1))
(define (restart!) (new-game!) (set! selected -1) (set! last-move 0))
(define (take-back!)
  (when (> (nmoves) 0)
    (unmake-move!)
    (when (and (>= computer 0) (= (side) computer) (> (nmoves) 0)) (unmake-move!))
    (set! last-move 0) (set! selected -1)))
(define (play-as! s) (set! flipped (= s 1)) (set! computer (- 1 s)) (set! selected -1))
(define (change-sides!) (play-as! (if (< computer 0) (side) computer)))
(define (two-players!) (set! computer (if (< computer 0) (- 1 (side)) -1)))
(define (vs-computer!) (when (< computer 0) (set! computer (- 1 (side)))))
(define (players-2!) (set! computer -1))
(define (click! sq)
  (unless (or (not (= (outcome) 0)) (computer-turn?) (< sq 0))
    (cond
      [(movable? sq) (define p (piece-at sq)) (set! selected (if (= p selected) -1 p))]
      [(>= selected 0)
       (define from (piece-sq selected))
       (define m (for/first ([m (in-list (legal-list))] #:when (and (= (m-from m) from) (= (m-to m) sq))) m))
       (if m (play! m) (set! selected -1))])))

(define (sq-xy sq)
  (define-values (row col) (values (quotient sq 8) (remainder sq 8)))
  (if flipped (values (+ ox (* (- 7 col) cell)) (+ oy (* (- 7 row) cell)))
      (values (+ ox (* col cell)) (+ oy (* row cell)))))
(define (xy-sq x y)
  (define col (floor (/ (- x ox) cell))) (define row (floor (/ (- y oy) cell)))
  (cond [(or (< col 0) (> col 7) (< row 0) (> row 7)) -1]
        [flipped (+ (* (- 7 row) 8) (- 7 col))]
        [else (+ (* row 8) col)]))

(define (rgb r g b) (make-color (inexact->exact (round (* 255 r))) (inexact->exact (round (* 255 g))) (inexact->exact (round (* 255 b)))))
(define buttons (list (list "New" restart!) (list "Undo" take-back!) (list "Sides" change-sides!) (list "vs AI" vs-computer! (lambda () (>= computer 0))) (list "2 players" players-2! (lambda () (< computer 0)))))
(define button-rects '())
(define level-x 0)

(define (draw-piece dc p x y)
  (define white (< p 4))
  (define cx (+ x (/ cell 2))) (define cy (- (+ y (/ cell 2)) (* cell 0.04))) (define r (* cell 0.33))
  (define k (remainder p 4))
  (send dc set-brush (new brush% [color (if white (rgb 0.96 0.94 0.90) (rgb 0.17 0.17 0.2))]))
  (send dc set-pen (new pen% [color (if white (rgb 0.23 0.23 0.23) (rgb 0.85 0.85 0.85))] [width (max 2 (/ cell 24))]))
  (case k
    [(0) (send dc draw-polygon (list (cons cx (- cy (* r 1.15))) (cons (+ cx (* r 1.15)) cy)
                                     (cons cx (+ cy (* r 1.15))) (cons (- cx (* r 1.15)) cy)))]
    [(1) (send dc draw-polygon
               (if white
                   (list (cons cx (- cy r)) (cons (+ cx r) (+ cy (* r 0.8))) (cons (- cx r) (+ cy (* r 0.8))))
                   (list (cons cx (+ cy r)) (cons (+ cx r) (- cy (* r 0.8))) (cons (- cx r) (- cy (* r 0.8))))))]
    [(2) (send dc draw-rectangle (- cx (* r 0.85)) (- cy (* r 0.85)) (* r 1.7) (* r 1.7))]
    [else (send dc draw-ellipse (- cx r) (- cy r) (* 2 r) (* 2 r))])
  (send dc set-pen "black" 1 'transparent)
  (send dc set-brush (new brush% [color (if white (rgb 0.54 0.43 0.17) (rgb 0.85 0.71 0.35))]))
  (define dr (max 1.5 (/ cell 36)))
  (for ([k2 (in-range (stamina-left p))])
    (send dc draw-ellipse (- (+ x (* cell (+ 0.2 (* 0.6 (/ k2 6.0))))) dr) (- (+ y (* cell 0.9)) dr) (* 2 dr) (* 2 dr))))

(define (status-text)
  (define names '#("White" "Black"))
  (cond [(not (= (outcome) 0))
         (format "~a wins (no move left for ~a)" (vector-ref names (- 1 (side))) (string-downcase (vector-ref names (side))))]
        [(computer-turn?) (format "~a (computer) is thinking..." (vector-ref names (side)))]
        [else (format "~a to move" (vector-ref names (side)))]))

(define (paint dc w h)
  (send dc set-smoothing 'smoothed)
  (define avail (- h (* bar 2)))
  (set! cell (floor (/ (min w avail) 8)))
  (set! ox (floor (/ (- w (* cell 8)) 2))) (set! oy bar)
  (send dc set-background (rgb 0.13 0.13 0.13)) (send dc clear)
  (send dc set-font (make-font #:size 11))
  ;; top bar
  (set! button-rects '())
  (define bar-end
    (for/fold ([bx 4]) ([b (in-list buttons)])
      (define-values (tw th d a) (send dc get-text-extent (car b)))
      (define bw (+ tw 16))
      (send dc set-pen "black" 1 'transparent)
      (send dc set-brush (if (and (pair? (cddr b)) ((caddr b))) (rgb 0.88 0.75 0.12) (rgb 0.8 0.8 0.8)) 'solid)
      (send dc draw-rounded-rectangle bx 4 bw (- bar 8) 4)
      (send dc set-text-foreground "black")
      (send dc draw-text (car b) (+ bx 8) (+ 4 (/ (- (- bar 8) th) 2)))
      (set! button-rects (cons (list bx 4 bw (- bar 8) (cadr b)) button-rects))
      (+ bx bw 4)))
  ;; the level: five buttons 1-5 (or the keys 1-5)
  (set! level-x (+ bar-end 4))
  (send dc set-text-foreground "white")
  (send dc draw-text "Level" level-x 10)
  (for ([n (in-range 1 6)])
    (define x (+ level-x 46 (* (- n 1) 28)))
    (send dc set-pen "black" 1 'transparent)
    (send dc set-brush (if (= n lv) (rgb 0.88 0.75 0.12) (rgb 0.8 0.8 0.8)) 'solid)
    (send dc draw-rounded-rectangle x 4 24 (- bar 8) 4)
    (send dc set-text-foreground "black")
    (send dc draw-text (number->string n) (+ x 8) 10)
    (set! button-rects (cons (list x 4 24 (- bar 8) (lambda () (set! lv n))) button-rects)))
  ;; board
  (define tg (targets))
  (for ([sq (in-range 64)])
    (define-values (x y) (sq-xy sq))
    (define light (even? (+ (quotient sq 8) (remainder sq 8))))
    (define v (void? sq))
    (define lm (and (not (= last-move 0)) (or (= sq (m-from last-move)) (= sq (m-to last-move)))))
    (define c (cond [lm (if v (rgb 0.29 0.25 0.19) (rgb 0.78 0.75 0.44))]
                    [v (rgb 0.16 0.14 0.13)]
                    [light (rgb 0.85 0.78 0.63)]
                    [else (rgb 0.63 0.47 0.31)]))
    (send dc set-pen "black" 1 'transparent) (send dc set-brush c 'solid)
    (send dc draw-rectangle x y cell cell)
    (define p (piece-at sq))
    (when (>= p 0) (draw-piece dc p x y))
    (when (memv sq tg)
      (send dc set-pen "black" 1 'transparent) (send dc set-brush (rgb 0.23 0.6 0.29) 'solid)
      (send dc draw-ellipse (- (+ x (/ cell 2)) (/ cell 8)) (- (+ y (/ cell 2)) (/ cell 8)) (/ cell 4) (/ cell 4))))
  (when (>= selected 0)
    (define-values (x y) (sq-xy (piece-sq selected)))
    (send dc set-pen (rgb 0.88 0.75 0.12) 3 'solid) (send dc set-brush "black" 'transparent)
    (send dc draw-rectangle (+ x 2) (+ y 2) (- cell 4) (- cell 4)))
  (send dc set-text-foreground "white")
  (send dc draw-text (status-text) 8 (+ (- h bar) 10)))

(define frame (new frame% [label "QARANTA (Racket)"] [width 520] [height 600]))
(define canvas
  (new (class canvas%
         (define/override (on-paint) (paint (send this get-dc) (send this get-width) (send this get-height)))
         (define/override (on-event e)
           (when (send e button-down? 'left)
             (define x (send e get-x)) (define y (send e get-y))
             (define b (for/first ([r (in-list button-rects)]
                                   #:when (and (>= x (car r)) (< x (+ (car r) (caddr r))) (>= y (cadr r)) (< y (+ (cadr r) (cadddr r))))) r))
             (if b ((list-ref b 4)) (click! (xy-sq x y)))
             (refresh!)))
         (define/override (on-char e)
           (define k (send e get-key-code))
           (case k
             [(#\n) (restart!)] [(#\u) (take-back!)] [(#\f) (change-sides!)] [(#\t) (two-players!)]
             [(#\1 #\2 #\3 #\4 #\5) (set! lv (- (char->integer k) 48))])
           (refresh!))
         (super-new))
       [parent frame] [style '(no-autoclear)]))
(define (refresh!)
  (send canvas refresh)
  (when (and (computer-turn?) (not thinking))
    (set! thinking #t)   ; one frame is drawn first: "thinking"
    (new timer% [interval 40] [just-once? #t]
         [notify-callback (lambda ()
                            (set-level! lv)
                            (let ([m (think)]) (when (not (= m 0)) (play! m)))
                            (set! thinking #f)
                            (refresh!))])))
(module+ main
  (seed! (current-seconds))
  (new-game!)
  (send frame show #t)
  (send canvas focus)
  (refresh!))
