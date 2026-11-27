(module
  (memory (export "mem") 1024)
  (func (export "diff") (param $a i32) (param $n i32) (param $b i32) (param $m i32) (param $vbase i32) (param $out i32) (result i32)
    (local $x i32) (local $y i32) (local $d i32) (local $maxEdit i32)
    (local $base i32) (local $prev i32) (local $pd i32)
    (local $vm1 i32) (local $vp1 i32) (local $k i32) (local $tmp i32)
    (local $canR i32) (local $canA i32) (local $vm1_val i32) (local $vp1_val i32)
    (local $xx i32) (local $yy i32) (local $D i32) (local $Kend i32)
    (local $prevKIndex i32) (local $nextKIndex i32)
    (local $rc i32) (local $isDel i32) (local $x0 i32) (local $s i32)
    (local $i i32) (local $j i32) (local $k1 i32) (local $c1 i32) (local $k2 i32) (local $c2 i32)
    (local $writeIdx i32) (local $currKind i32) (local $prevKind i32) (local $currCount i32) (local $prevCount i32)
    (local $need i32) (local $curPages i32) (local $pagesNeeded i32)

    ;; d=0 snake
    (local.set $x (i32.const 0))
    (local.set $y (i32.const 0))
    (block $d0_break
      (loop $d0_loop
        (br_if $d0_break (i32.ge_s (local.get $x) (local.get $n)))
        (br_if $d0_break (i32.ge_s (local.get $y) (local.get $m)))
        (br_if $d0_break 
          (i32.ne 
            (i32.load (i32.add (local.get $a) (i32.shl (local.get $x) (i32.const 2))))
            (i32.load (i32.add (local.get $b) (i32.shl (local.get $y) (i32.const 2))))
          )
        )
        (local.set $x (i32.add (local.get $x) (i32.const 1)))
        (local.set $y (i32.add (local.get $y) (i32.const 1)))
        (br $d0_loop)
      )
    )

    ;; V[0][0] = x
    (i32.store (local.get $vbase) (local.get $x))

    (if (i32.and (i32.ge_s (local.get $x) (local.get $n)) (i32.ge_s (local.get $y) (local.get $m)))
      (then
        (if (i32.gt_s (local.get $x) (i32.const 0))
          (then
            (i32.store (local.get $out) (i32.const 0))
            (i32.store (i32.add (local.get $out) (i32.const 4)) (local.get $x))
            (return (i32.const 1))
          )
          (else
            (return (i32.const 0))
          )
        )
      )
    )

    (local.set $D (i32.const -1))
    (local.set $maxEdit (i32.add (local.get $n) (local.get $m)))
    (local.set $d (i32.const 1))

    (block $forward_break
      (loop $forward_loop
        (br_if $forward_break (i32.gt_s (local.get $d) (local.get $maxEdit)))

        ;; Grow check: need = vbase + (d+1)*(d+1)*4 (using i64 to prevent overflow)
        (local.set $need 
          (i32.wrap_i64
            (i64.add 
              (i64.extend_i32_u (local.get $vbase))
              (i64.shl 
                (i64.mul 
                  (i64.extend_i32_u (i32.add (local.get $d) (i32.const 1)))
                  (i64.extend_i32_u (i32.add (local.get $d) (i32.const 1)))
                )
                (i64.const 2)
              )
            )
          )
        )
        (local.set $curPages (memory.size))
        (if (i32.gt_u (local.get $need) (i32.shl (local.get $curPages) (i32.const 16)))
          (then
            (local.set $pagesNeeded
              (i32.div_u
                (i32.add
                  (i32.sub 
                    (local.get $need) 
                    (i32.shl (local.get $curPages) (i32.const 16))
                  )
                  (i32.const 65535)
                )
                (i32.const 65536)
              )
            )
            (drop (memory.grow (local.get $pagesNeeded)))
          )
        )

        ;; base = vbase + d*d*4 (using i64)
        (local.set $base 
          (i32.wrap_i64
            (i64.add 
              (i64.extend_i32_u (local.get $vbase))
              (i64.shl 
                (i64.mul 
                  (i64.extend_i32_u (local.get $d))
                  (i64.extend_i32_u (local.get $d))
                )
                (i64.const 2)
              )
            )
          )
        )
        (local.set $pd (i32.sub (local.get $d) (i32.const 1)))
        ;; prev = vbase + pd*pd*4 (using i64)
        (local.set $prev
          (i32.wrap_i64
            (i64.add 
              (i64.extend_i32_u (local.get $vbase))
              (i64.shl 
                (i64.mul 
                  (i64.extend_i32_u (local.get $pd))
                  (i64.extend_i32_u (local.get $pd))
                )
                (i64.const 2)
              )
            )
          )
        )

        (local.set $vm1 (i32.const -1))
        (local.set $vp1 (i32.load (local.get $prev)))
        (local.set $k (i32.sub (i32.const 0) (local.get $d)))

        (block $k_break
          (loop $k_loop
            (br_if $k_break (i32.gt_s (local.get $k) (local.get $d)))

            (local.set $prevKIndex (i32.sub (local.get $k) (i32.const 1)))
            (local.set $nextKIndex (i32.add (local.get $k) (i32.const 1)))

            (local.set $canR (i32.const 0))
            (local.set $canA (i32.const 0))

            ;; check canRemove
            (if (i32.and 
                  (i32.ge_s (local.get $prevKIndex) (i32.sub (i32.const 0) (local.get $pd)))
                  (i32.le_s (local.get $prevKIndex) (local.get $pd))
                )
              (then
                (local.set $vm1_val 
                  (i32.load 
                    (i32.add 
                      (local.get $prev) 
                      (i32.shl (i32.add (local.get $prevKIndex) (local.get $pd)) (i32.const 2))
                    )
                  )
                )
                (if (i32.and (i32.ge_s (local.get $vm1_val) (i32.const 0)) (i32.lt_s (local.get $vm1_val) (local.get $n)))
                  (then (local.set $canR (i32.const 1)))
                )
              )
            )

            ;; check canAdd
            (if (i32.and 
                  (i32.ge_s (local.get $nextKIndex) (i32.sub (i32.const 0) (local.get $pd)))
                  (i32.le_s (local.get $nextKIndex) (local.get $pd))
                )
              (then
                (local.set $vp1_val 
                  (i32.load 
                    (i32.add 
                      (local.get $prev) 
                      (i32.shl (i32.add (local.get $nextKIndex) (local.get $pd)) (i32.const 2))
                    )
                  )
                )
                (if (i32.and 
                      (i32.ge_s (local.get $vp1_val) (i32.const 0)) 
                      (i32.lt_s 
                        (i32.sub 
                          (i32.sub (local.get $vp1_val) (i32.const 1)) 
                          (local.get $k)
                        ) 
                        (local.get $m)
                      )
                    )
                  (then (local.set $canA (i32.const 1)))
                )
              )
            )

            (if (i32.and (i32.eqz (local.get $canR)) (i32.eqz (local.get $canA)))
              (then
                (i32.store 
                  (i32.add (local.get $base) (i32.shl (i32.add (local.get $k) (local.get $d)) (i32.const 2)))
                  (i32.const -1)
                )
              )
              (else
                (if (i32.eqz (local.get $canR))
                  (then (local.set $xx (local.get $vp1_val)))
                  (else
                    (if (i32.eqz (local.get $canA))
                      (then (local.set $xx (i32.add (local.get $vm1_val) (i32.const 1))))
                      (else
                        (if (i32.ge_s (i32.add (local.get $vm1_val) (i32.const 1)) (local.get $vp1_val))
                          (then (local.set $xx (i32.add (local.get $vm1_val) (i32.const 1))))
                          (else (local.set $xx (local.get $vp1_val)))
                        )
                      )
                    )
                  )
                )
                (local.set $yy (i32.sub (local.get $xx) (local.get $k)))

                ;; snake
                (block $snake_break
                  (loop $snake_loop
                    (br_if $snake_break (i32.ge_s (local.get $xx) (local.get $n)))
                    (br_if $snake_break (i32.ge_s (local.get $yy) (local.get $m)))
                    (br_if $snake_break
                      (i32.ne
                        (i32.load (i32.add (local.get $a) (i32.shl (local.get $xx) (i32.const 2))))
                        (i32.load (i32.add (local.get $b) (i32.shl (local.get $yy) (i32.const 2))))
                      )
                    )
                    (local.set $xx (i32.add (local.get $xx) (i32.const 1)))
                    (local.set $yy (i32.add (local.get $yy) (i32.const 1)))
                    (br $snake_loop)
                  )
                )

                (i32.store 
                  (i32.add (local.get $base) (i32.shl (i32.add (local.get $k) (local.get $d)) (i32.const 2)))
                  (local.get $xx)
                )

                (if (i32.and (i32.ge_s (local.get $xx) (local.get $n)) (i32.ge_s (local.get $yy) (local.get $m)))
                  (then
                    (local.set $D (local.get $d))
                    (local.set $Kend (local.get $k))
                    (br $forward_break)
                  )
                )
              )
            )

            (local.set $vm1 (local.get $vp1_val))
            (local.set $tmp (i32.add (local.get $k) (i32.const 3)))
            (if (i32.le_s (local.get $tmp) (local.get $pd))
              (then
                (local.set $vp1_val
                  (i32.load
                    (i32.add
                      (local.get $prev)
                      (i32.shl (i32.add (local.get $tmp) (local.get $pd)) (i32.const 2))
                    )
                  )
                )
              )
              (else
                (local.set $vp1_val (i32.const -1))
              )
            )
            (local.set $k (i32.add (local.get $k) (i32.const 2)))
            (br $k_loop)
          )
        )

        (local.set $d (i32.add (local.get $d) (i32.const 1)))
        (br $forward_loop)
      )
    )

    (if (i32.lt_s (local.get $D) (i32.const 0))
      (then (return (i32.const -1)))
    )

    ;; Backtrack
    (local.set $rc (i32.const 0))
    (local.set $k (local.get $Kend))
    (local.set $xx (local.get $n))
    (local.set $d (local.get $D))

    (block $back_break
      (loop $back_loop
        (br_if $back_break (i32.le_s (local.get $d) (i32.const 0)))

        (local.set $pd (i32.sub (local.get $d) (i32.const 1)))
        (local.set $base
          (i32.wrap_i64
            (i64.add 
              (i64.extend_i32_u (local.get $vbase))
              (i64.shl 
                (i64.mul 
                  (i64.extend_i32_u (local.get $pd))
                  (i64.extend_i32_u (local.get $pd))
                )
                (i64.const 2)
              )
            )
          )
        )

        (if (i32.ge_s (i32.sub (local.get $k) (i32.const 1)) (i32.sub (i32.const 0) (local.get $pd)))
          (then
            (local.set $vm1
              (i32.load
                (i32.add
                  (local.get $base)
                  (i32.shl (i32.add (i32.sub (local.get $k) (i32.const 1)) (local.get $pd)) (i32.const 2))
                )
              )
            )
          )
          (else (local.set $vm1 (i32.const -1)))
        )

        (if (i32.le_s (i32.add (local.get $k) (i32.const 1)) (local.get $pd))
          (then
            (local.set $vp1
              (i32.load
                (i32.add
                  (local.get $base)
                  (i32.shl (i32.add (i32.add (local.get $k) (i32.const 1)) (local.get $pd)) (i32.const 2))
                )
              )
            )
          )
          (else (local.set $vp1 (i32.const -1)))
        )

        (local.set $canR (i32.and (i32.ge_s (local.get $vm1) (i32.const 0)) (i32.lt_s (local.get $vm1) (local.get $n))))
        (local.set $canA 
          (i32.and 
            (i32.ge_s (local.get $vp1) (i32.const 0)) 
            (i32.lt_s 
              (i32.sub (i32.sub (local.get $vp1) (i32.const 1)) (local.get $k)) 
              (local.get $m)
            )
          )
        )

        (if (i32.eqz (local.get $canR))
          (then (local.set $isDel (i32.const 0)))
          (else
            (if (i32.eqz (local.get $canA))
              (then (local.set $isDel (i32.const 1)))
              (else
                (if (i32.ge_s (i32.add (local.get $vm1) (i32.const 1)) (local.get $vp1))
                  (then (local.set $isDel (i32.const 1)))
                  (else (local.set $isDel (i32.const 0)))
                )
              )
            )
          )
        )

        (if (local.get $isDel)
          (then (local.set $x0 (i32.add (local.get $vm1) (i32.const 1))))
          (else (local.set $x0 (local.get $vp1)))
        )

        (local.set $s (i32.sub (local.get $xx) (local.get $x0)))

        (if (i32.gt_s (local.get $s) (i32.const 0))
          (then
            (i32.store 
              (i32.add (local.get $out) (i32.shl (local.get $rc) (i32.const 3))) 
              (i32.const 0)
            )
            (i32.store 
              (i32.add (i32.add (local.get $out) (i32.shl (local.get $rc) (i32.const 3))) (i32.const 4)) 
              (local.get $s)
            )
            (local.set $rc (i32.add (local.get $rc) (i32.const 1)))
          )
        )

        (i32.store 
          (i32.add (local.get $out) (i32.shl (local.get $rc) (i32.const 3))) 
          (if (result i32) (local.get $isDel) (then (i32.const 1)) (else (i32.const 2)))
        )
        (i32.store 
          (i32.add (i32.add (local.get $out) (i32.shl (local.get $rc) (i32.const 3))) (i32.const 4)) 
          (i32.const 1)
        )
        (local.set $rc (i32.add (local.get $rc) (i32.const 1)))

        (if (local.get $isDel)
          (then (local.set $xx (local.get $vm1)))
          (else (local.set $xx (local.get $vp1)))
        )

        (if (local.get $isDel)
          (then (local.set $k (i32.sub (local.get $k) (i32.const 1))))
          (else (local.set $k (i32.add (local.get $k) (i32.const 1))))
        )

        (local.set $d (i32.sub (local.get $d) (i32.const 1)))
        (br $back_loop)
      )
    )

    (if (i32.gt_s (local.get $xx) (i32.const 0))
      (then
        (i32.store 
          (i32.add (local.get $out) (i32.shl (local.get $rc) (i32.const 3))) 
          (i32.const 0)
        )
        (i32.store 
          (i32.add (i32.add (local.get $out) (i32.shl (local.get $rc) (i32.const 3))) (i32.const 4)) 
          (local.get $xx)
        )
        (local.set $rc (i32.add (local.get $rc) (i32.const 1)))
      )
    )

    ;; Reverse rc pairs in place
    (local.set $i (i32.const 0))
    (local.set $j (i32.sub (local.get $rc) (i32.const 1)))
    (block $rev_break
      (loop $rev_loop
        (br_if $rev_break (i32.ge_s (local.get $i) (local.get $j)))

        (local.set $k1 (i32.load (i32.add (local.get $out) (i32.shl (local.get $i) (i32.const 3)))))
        (local.set $c1 (i32.load (i32.add (i32.add (local.get $out) (i32.shl (local.get $i) (i32.const 3))) (i32.const 4))))

        (local.set $k2 (i32.load (i32.add (local.get $out) (i32.shl (local.get $j) (i32.const 3)))))
        (local.set $c2 (i32.load (i32.add (i32.add (local.get $out) (i32.shl (local.get $j) (i32.const 3))) (i32.const 4))))

        (i32.store (i32.add (local.get $out) (i32.shl (local.get $i) (i32.const 3))) (local.get $k2))
        (i32.store (i32.add (i32.add (local.get $out) (i32.shl (local.get $i) (i32.const 3))) (i32.const 4)) (local.get $c2))

        (i32.store (i32.add (local.get $out) (i32.shl (local.get $j) (i32.const 3))) (local.get $k1))
        (i32.store (i32.add (i32.add (local.get $out) (i32.shl (local.get $j) (i32.const 3))) (i32.const 4)) (local.get $c1))

        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (local.set $j (i32.sub (local.get $j) (i32.const 1)))
        (br $rev_loop)
      )
    )

    (if (i32.eqz (local.get $rc))
      (then (return (i32.const 0)))
    )

    (local.set $writeIdx (i32.const 0))
    (local.set $prevKind (i32.load (local.get $out)))
    (local.set $prevCount (i32.load (i32.add (local.get $out) (i32.const 4))))
    (local.set $i (i32.const 1))

    (block $merge_break
      (loop $merge_loop
        (br_if $merge_break (i32.ge_s (local.get $i) (local.get $rc)))

        (local.set $currKind (i32.load (i32.add (local.get $out) (i32.shl (local.get $i) (i32.const 3)))))
        (local.set $currCount (i32.load (i32.add (i32.add (local.get $out) (i32.shl (local.get $i) (i32.const 3))) (i32.const 4))))

        (if (i32.eq (local.get $currKind) (local.get $prevKind))
          (then
            (local.set $prevCount (i32.add (local.get $prevCount) (local.get $currCount)))
          )
          (else
            (i32.store (i32.add (local.get $out) (i32.shl (local.get $writeIdx) (i32.const 3))) (local.get $prevKind))
            (i32.store (i32.add (i32.add (local.get $out) (i32.shl (local.get $writeIdx) (i32.const 3))) (i32.const 4)) (local.get $prevCount))
            (local.set $writeIdx (i32.add (local.get $writeIdx) (i32.const 1)))
            (local.set $prevKind (local.get $currKind))
            (local.set $prevCount (local.get $currCount))
          )
        )

        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $merge_loop)
      )
    )

    (i32.store (i32.add (local.get $out) (i32.shl (local.get $writeIdx) (i32.const 3))) (local.get $prevKind))
    (i32.store (i32.add (i32.add (local.get $out) (i32.shl (local.get $writeIdx) (i32.const 3))) (i32.const 4)) (local.get $prevCount))
    (local.set $writeIdx (i32.add (local.get $writeIdx) (i32.const 1)))

    (return (local.get $writeIdx))
  )
)
