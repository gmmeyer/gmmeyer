import Mathlib

/-!
# Finding a contour and its poles to get a generating function, in Lean 4

Let `φ(z) = az² + bz + c` and `Pₙ(x) = (1/n!) dⁿ/dxⁿ φ(x)ⁿ`. The textbook argument, fully checked:

1. `Pₙ(x) = (1/2πi) ∮ φ(z)ⁿ / (z - x)ⁿ⁺¹ dz`
2. sum over `n`: `∑ Pₙ(x) tⁿ = (1/2πi) ∮ dz / (z - x - t φ(z))`
3. exactly one pole is inside the contour, so take its residue
4. prove that such a contour exists

The result is `1 / √((1 - bt)² - 4at(x + ct))`, for any `a b c x : ℂ` and small `t`.
Compiled with Lean and Mathlib v4.37.1. Paste into https://live.lean-lang.org to check it.
-/

open Complex Metric Filter Topology
open scoped Real Nat

/-- **Step 1.** Each coefficient is a contour integral (Cauchy's formula for derivatives). -/
lemma coeff_eq_contour (a b c x : ℂ) {R : ℝ} (hR : 0 < R) (n : ℕ) :
    iteratedDeriv n (fun z : ℂ => (a * z ^ 2 + b * z + c) ^ n) x / n ! =
      (2 * π * I)⁻¹ * ∮ z in C(x, R), (a * z ^ 2 + b * z + c) ^ n / (z - x) ^ (n + 1) := by
  have hd : Differentiable ℂ (fun z : ℂ => (a * z ^ 2 + b * z + c) ^ n) := by fun_prop
  have h := hd.diffContOnCl.circleIntegral_one_div_sub_center_pow_smul (c := x) hR n
  simp only [smul_eq_mul, one_div_mul_eq_div] at h
  rw [h]
  have := two_pi_I_ne_zero
  have : (n ! : ℂ) ≠ 0 := by exact_mod_cast n.factorial_ne_zero
  field_simp

/-- **Step 2.** Sum the geometric series *under* the integral sign (dominated convergence).
This is where the poles appear: the zeros of `z - x - t φ(z)`. -/
lemma sum_under_contour (a b c x t : ℂ) {R : ℝ} (hR : 0 < R)
    (hsmall : ∀ z ∈ sphere x R, ‖t * (a * z ^ 2 + b * z + c)‖ < R) :
    HasSum (fun n : ℕ => t ^ n * ∮ z in C(x, R), (a * z ^ 2 + b * z + c) ^ n / (z - x) ^ (n + 1))
      (∮ z in C(x, R), (z - x - t * (a * z ^ 2 + b * z + c))⁻¹) := by
  obtain ⟨z₀, hz₀, hmax⟩ := (isCompact_sphere x R).exists_isMaxOn
    (NormedSpace.sphere_nonempty.2 hR.le)
    (f := fun z => ‖t * (a * z ^ 2 + b * z + c)‖) (by fun_prop)
  set M := ‖t * (a * z₀ ^ 2 + b * z₀ + c)‖ with hM
  have hq : M / R < 1 := (div_lt_one hR).2 (hsmall z₀ hz₀)
  have hq0 : 0 ≤ M / R := by positivity
  have hgeo := summable_geometric_of_lt_one hq0 hq
  have hne : ∀ θ, circleMap x R θ - x ≠ 0 := fun θ =>
    sub_ne_zero.2 (circleMap_ne_center hR.ne')
  have hnorm : ∀ θ, ‖circleMap x R θ - x‖ = R := fun θ => by simp [abs_of_pos hR]
  have key := intervalIntegral.hasSum_integral_of_dominated_convergence
    (μ := MeasureTheory.volume) (a := 0) (b := 2 * π)
    (F := fun (n : ℕ) θ => deriv (circleMap x R) θ • (t ^ n *
      ((a * circleMap x R θ ^ 2 + b * circleMap x R θ + c) ^ n / (circleMap x R θ - x) ^ (n + 1))))
    (f := fun θ => deriv (circleMap x R) θ •
      (circleMap x R θ - x - t * (a * circleMap x R θ ^ 2 + b * circleMap x R θ + c))⁻¹)
    (fun n _ => (M / R) ^ n) ?_ ?_ ?_ ?_ ?_
  · simp only [← circleIntegral.integral_const_mul]
    exact key
  · intro n
    refine Continuous.aestronglyMeasurable ?_
    simp only [deriv_circleMap]
    have := continuous_circleMap x R
    have := continuous_circleMap 0 R
    have h1 : Continuous fun θ => (a * circleMap x R θ ^ 2 + b * circleMap x R θ + c) ^ n := by
      fun_prop
    have h2 : Continuous fun θ => (circleMap x R θ - x) ^ (n + 1) := by fun_prop
    have h3 : Continuous fun θ => circleMap 0 R θ * I := by fun_prop
    exact h3.smul (continuous_const.mul (h1.div h2 fun θ => pow_ne_zero _ (hne θ)))
  · refine fun n => .of_forall fun θ _ => ?_
    have h1 : ‖t * (a * circleMap x R θ ^ 2 + b * circleMap x R θ + c)‖ ≤ M :=
      hmax (circleMap_mem_sphere x hR.le θ)
    have h2 : ‖deriv (circleMap x R) θ‖ = R := by simp [abs_of_pos hR]
    rw [norm_smul, h2, ← mul_div_assoc, ← mul_pow, norm_div, norm_pow, norm_pow, hnorm, pow_succ,
      div_pow]
    have : ‖t * (a * circleMap x R θ ^ 2 + b * circleMap x R θ + c)‖ ^ n ≤ M ^ n := by gcongr
    calc _ = ‖t * (a * circleMap x R θ ^ 2 + b * circleMap x R θ + c)‖ ^ n / R ^ n := by
          field_simp; ring
      _ ≤ _ := by gcongr
  · exact .of_forall fun _ _ => hgeo
  · exact intervalIntegrable_const
  · refine .of_forall fun θ _ => ?_
    have h1 := hsmall _ (circleMap_mem_sphere x hR.le θ)
    refine HasSum.const_smul _ ?_
    have h3 : ‖t * (a * circleMap x R θ ^ 2 + b * circleMap x R θ + c) / (circleMap x R θ - x)‖ < 1 := by
      rw [norm_div, hnorm]; exact (div_lt_one hR).2 h1
    convert! (hasSum_geometric_of_norm_lt_one h3).mul_left (circleMap x R θ - x)⁻¹ using 1
    · ext n; rw [div_pow, mul_pow, pow_succ (circleMap x R θ - x) n, ← mul_div_assoc, inv_mul_eq_div, div_div]
    · rw [← mul_inv, mul_sub, mul_div_cancel₀ _ (hne θ), mul_one]

/-- **Step 3.** The pole `w` is inside the contour and the other one is outside, so the integral is
`2πi` times the residue at `w`. -/
lemma residue (a b c x t w : ℂ) {R : ℝ}
    (hw : w ∈ ball x R) (hroot : w - x - t * (a * w ^ 2 + b * w + c) = 0)
    (hout : ∀ z ∈ closedBall x R, 1 - t * b - t * a * (z + w) ≠ 0) :
    ∮ z in C(x, R), (z - x - t * (a * z ^ 2 + b * z + c))⁻¹ =
      2 * π * I * (1 - t * b - t * a * (w + w))⁻¹ := by
  have hd : DifferentiableOn ℂ (fun z => (1 - t * b - t * a * (z + w))⁻¹) (closedBall x R) :=
    DifferentiableOn.inv (by fun_prop) hout
  rw [← smul_eq_mul (2 * π * I), ← hd.circleIntegral_sub_inv_smul hw]
  congr 1; ext z
  rw [smul_eq_mul, ← mul_inv]
  congr 1
  linear_combination hroot

/-- Quadratic-formula algebra for the pole. -/
lemma pole_alg {a b c x t s w : ℂ} (h1 : 1 - b * t + s ≠ 0)
    (hsq : s ^ 2 = (1 - b * t) ^ 2 - 4 * a * t * (x + c * t))
    (hw : w * (1 - b * t + s) = 2 * (x + c * t)) :
    w - x - t * (a * w ^ 2 + b * w + c) = 0 ∧ 1 - t * b - t * a * (w + w) = s := by
  constructor
  · apply mul_right_cancel₀ (pow_ne_zero 2 h1)
    linear_combination ((1 - b * t) * (1 - b * t + s)
      - t * a * (w * (1 - b * t + s) + 2 * (x + c * t))) * hw - (x + c * t) * hsq
  · apply mul_right_cancel₀ h1
    linear_combination (-2 * a * t) * hw - hsq

/-- **Step 4: finding the contour and the poles.** For all small `t`, the circle `|z - x| = R` works:
there is a pole `w` inside it, any other pole is outside, the geometric series converges on it,
and the residue is `1 / √((1 - bt)² - 4at(x + ct))`. -/
theorem contour_exists (a b c x : ℂ) {R : ℝ} (hR : 0 < R) :
    ∀ᶠ t in 𝓝 (0 : ℂ), ∃ w ∈ ball x R,
      w - x - t * (a * w ^ 2 + b * w + c) = 0 ∧
      (∀ z ∈ closedBall x R, 1 - t * b - t * a * (z + w) ≠ 0) ∧
      (∀ z ∈ sphere x R, ‖t * (a * z ^ 2 + b * z + c)‖ < R) ∧
      1 - t * b - t * a * (w + w) = ((1 - b * t) ^ 2 - 4 * a * t * (x + c * t)) ^ (1 / 2 : ℂ) := by
  obtain ⟨s, hs⟩ : ∃ s : ℂ → ℂ, s = fun t =>
      ((1 - b * t) ^ 2 - 4 * a * t * (x + c * t)) ^ (1 / 2 : ℂ) := ⟨_, rfl⟩
  have hs0 : s 0 = 1 := by simp [hs]
  have hsc : ContinuousAt s 0 := by
    rw [hs]
    have h : ContinuousAt (fun t : ℂ => (1 - b * t) ^ 2 - 4 * a * t * (x + c * t)) 0 := by fun_prop
    exact h.cpow continuousAt_const (by simp)
  have hsq : ∀ t, s t ^ 2 = (1 - b * t) ^ 2 - 4 * a * t * (x + c * t) := fun t => by
    rw [hs, ← cpow_nat_mul]; norm_num
  obtain ⟨w, hw⟩ : ∃ w : ℂ → ℂ, w = fun t => 2 * (x + c * t) / (1 - b * t + s t) := ⟨_, rfl⟩
  have hden0 : (fun t => 1 - b * t + s t) 0 ≠ 0 := by simp only [hs0]; norm_num
  have hdc : ContinuousAt (fun t => 1 - b * t + s t) 0 := by fun_prop
  have hwc : ContinuousAt w 0 := by
    rw [hw]
    have hn : ContinuousAt (fun t : ℂ => 2 * (x + c * t)) 0 := by fun_prop
    exact hn.div₀ hdc hden0
  have hw0 : w 0 = x := by simp only [hw, hs0]; norm_num
  have hwD : ∀ t, 1 - b * t + s t ≠ 0 → w t * (1 - b * t + s t) = 2 * (x + c * t) :=
    fun t h => by rw [hw]; exact div_mul_cancel₀ _ h
  -- a uniform bound for `φ` and `z` on the closed disc
  obtain ⟨M, hM⟩ := (isCompact_closedBall x R).exists_bound_of_continuousOn
    (f := fun z : ℂ => a * z ^ 2 + b * z + c) (Continuous.continuousOn (by fun_prop))
  obtain ⟨N, hN⟩ := (isCompact_closedBall x R).exists_bound_of_continuousOn
    (f := fun z : ℂ => z) continuousOn_id
  have e1 : ∀ᶠ t in 𝓝 (0 : ℂ), 1 - b * t + s t ≠ 0 := hdc.eventually_ne hden0
  have e2 : ∀ᶠ t in 𝓝 (0 : ℂ), w t ∈ ball x R :=
    hwc.eventually_mem (hw0.symm ▸ ball_mem_nhds x hR)
  have e3 : ∀ᶠ t in 𝓝 (0 : ℂ), ‖t‖ * M < R := by
    have : ContinuousAt (fun t : ℂ => ‖t‖ * M) 0 := by fun_prop
    exact this.eventually_lt continuousAt_const (by simpa)
  have e4 : ∀ᶠ t in 𝓝 (0 : ℂ), ‖t‖ * (‖b‖ + ‖a‖ * (N + N)) < 1 := by
    have : ContinuousAt (fun t : ℂ => ‖t‖ * (‖b‖ + ‖a‖ * (N + N))) 0 := by fun_prop
    exact this.eventually_lt continuousAt_const (by simp)
  filter_upwards [e1, e2, e3, e4] with t h1 h2 h3 h4
  have hwt := hwD t h1
  obtain ⟨hroot, hlin⟩ := pole_alg h1 (hsq t) hwt
  refine ⟨w t, h2, hroot, ?_, ?_, hlin.trans (congrFun hs t)⟩
  · intro z hz h0
    have : ‖t * b + t * a * (z + w t)‖ < 1 := by
      calc _ ≤ ‖t‖ * ‖b‖ + ‖t‖ * ‖a‖ * (‖z‖ + ‖w t‖) := by
            refine (norm_add_le _ _).trans ?_
            rw [norm_mul, norm_mul, norm_mul]
            gcongr
            exact norm_add_le _ _
        _ ≤ ‖t‖ * ‖b‖ + ‖t‖ * ‖a‖ * (N + N) := by
            gcongr
            · exact hN z hz
            · exact hN _ (ball_subset_closedBall h2)
        _ < 1 := by linarith
    have h5 : t * b + t * a * (z + w t) = 1 := by linear_combination -h0
    simp [h5] at this
  · intro z hz
    rw [norm_mul]
    exact (mul_le_mul_of_nonneg_left (hM z (sphere_subset_closedBall hz)) (norm_nonneg _)).trans_lt h3

/-- For `φ(z) = (z² - 1)/2` the coefficients are `₂F₁(-n, n+1; 1; (1-x)/2)`, the Legendre
polynomials. `₂F₁` is Mathlib's own Gauss hypergeometric function. -/
theorem legendre_eq_hypergeometric (n : ℕ) (x : ℂ) :
    iteratedDeriv n (fun z : ℂ => (1 / 2 * z ^ 2 + 0 * z + -1 / 2) ^ n) x / n ! =
      ₂F₁ (-n : ℂ) (n + 1 : ℂ) (1 : ℂ) ((1 - x) / 2) := by
  -- the ₂F₁ series terminates
  have hF : ₂F₁ (-n : ℂ) (n + 1 : ℂ) (1 : ℂ) ((1 - x) / 2) =
      ∑ k ∈ Finset.range (n + 1), (n.choose k * (n + k).choose k : ℂ) * ((x - 1) / 2) ^ k := by
    rw [ordinaryHypergeometric_eq_tsum]
    simp only
    rw [tsum_eq_sum (s := Finset.range (n + 1))]
    · refine Finset.sum_congr rfl fun k _ => ?_
      have h1 : (ascPochhammer ℂ k).eval (n + 1 : ℂ) = k ! * (n + k).choose k := by
        have := ascPochhammer_nat_eq_natCast_ascFactorial ℂ (n + 1) k
        rw [Nat.ascFactorial_eq_factorial_mul_choose] at this
        exact_mod_cast this
      have h2 : (ascPochhammer ℂ k).eval (1 : ℂ) = k ! := by
        have := ascPochhammer_nat_eq_natCast_ascFactorial ℂ 1 k
        rw [Nat.one_ascFactorial] at this
        exact_mod_cast this
      have h3 : (ascPochhammer ℂ k).eval (-n : ℂ) = (-1) ^ k * (k ! * n.choose k) := by
        rw [ascPochhammer_eval_neg_eq_descPochhammer, descPochhammer_eval_eq_descFactorial,
          Nat.descFactorial_eq_factorial_mul_choose]
        push_cast; ring
      have h4 : (k ! : ℂ) ≠ 0 := by exact_mod_cast k.factorial_ne_zero
      rw [h1, h2, h3, smul_eq_mul, show (1 - x) / 2 = -1 * ((x - 1) / 2) by ring, mul_pow]
      generalize ((x - 1) / 2) ^ k = y
      have h5 : ((-1 : ℂ) ^ k) * (-1) ^ k = 1 := by rw [← mul_pow]; simp
      field_simp
      linear_combination (n.choose k * (n + k).choose k * y : ℂ) * h5
    · intro k hk
      have : (ascPochhammer ℂ k).eval (-n : ℂ) = 0 :=
        ascPochhammer_eval_neg_natCast_of_lt (by simpa using hk)
      simp [this]
  -- expand Rodrigues' formula around z = 1
  have hφ : (fun z : ℂ => (1 / 2 * z ^ 2 + 0 * z + -1 / 2) ^ n) = fun z =>
      ∑ k ∈ Finset.range (n + 1), (n.choose k * (1 / 2) ^ k : ℂ) * (z - 1) ^ (n + k) := by
    ext z
    rw [show (1 / 2 * z ^ 2 + 0 * z + -1 / 2 : ℂ) = (z - 1) * ((z - 1) / 2 + 1) by ring, mul_pow,
      add_pow, Finset.mul_sum]
    refine Finset.sum_congr rfl fun k _ => ?_
    rw [one_pow, div_pow, pow_add, one_div, inv_pow]; ring
  rw [hF, hφ, iteratedDeriv_fun_sum (fun k _ => by fun_prop), Finset.sum_div]
  refine Finset.sum_congr rfl fun k _ => ?_
  rw [iteratedDeriv_const_mul_field, iteratedDeriv_comp_sub_const n (fun z : ℂ => z ^ (n + k)) 1]
  simp only [iteratedDeriv_pow, Nat.add_sub_cancel_left]
  have h1 : (n + k).descFactorial n = n ! * (n + k).choose k := by
    rw [Nat.descFactorial_eq_factorial_mul_choose, Nat.choose_symm_add]
  have h4 : (n ! : ℂ) ≠ 0 := by exact_mod_cast n.factorial_ne_zero
  rw [h1, div_pow, div_pow, one_pow]
  push_cast
  field_simp

/-- **Main theorem.** For *every* quadratic `φ(z) = az² + bz + c` and every `x`, for all small `t`,
`∑ₙ (1/n!) (dⁿ/dxⁿ φ(x)ⁿ) tⁿ = 1 / √((1 - bt)² - 4at(x + ct))`. -/
theorem generating_function (a b c x : ℂ) :
    ∀ᶠ t in 𝓝 (0 : ℂ),
      HasSum (fun n : ℕ => iteratedDeriv n (fun z : ℂ => (a * z ^ 2 + b * z + c) ^ n) x / n ! * t ^ n)
        (((1 - b * t) ^ 2 - 4 * a * t * (x + c * t)) ^ (-1 / 2 : ℂ)) := by
  filter_upwards [contour_exists a b c x one_pos] with t ⟨w, hw, hroot, hout, hsmall, hs⟩
  have h := (sum_under_contour a b c x t one_pos hsmall).mul_left (2 * π * I)⁻¹
  rw [residue a b c x t w hw hroot hout, inv_mul_cancel_left₀ two_pi_I_ne_zero, hs, ← cpow_neg,
    ← neg_div] at h
  refine h.congr_fun fun n => ?_
  rw [coeff_eq_contour a b c x one_pos]
  ring

/-- **Hypergeometric generating function**:
`∑ₙ ₂F₁(-n, n+1; 1; (1-x)/2) tⁿ = 1 / √(1 - 2xt + t²)`. -/
theorem legendre_generating_function (x : ℂ) :
    ∀ᶠ t in 𝓝 (0 : ℂ),
      HasSum (fun n : ℕ => ₂F₁ (-n : ℂ) (n + 1 : ℂ) (1 : ℂ) ((1 - x) / 2) * t ^ n)
        ((1 - 2 * x * t + t ^ 2) ^ (-1 / 2 : ℂ)) := by
  filter_upwards [generating_function (1 / 2) 0 (-1 / 2) x] with t h
  simp only [legendre_eq_hypergeometric] at h
  convert! h using 2
  ring

/-- Arbitrary numbers work too: `φ(z) = 7z² - 3z + 11` at `x = 5`. Swap in your own. -/
theorem pick_your_own :
    ∀ᶠ t in 𝓝 (0 : ℂ),
      HasSum (fun n : ℕ => iteratedDeriv n (fun z : ℂ => ((7 * z ^ 2 + -3 * z + 11) ^ n : ℂ)) 5 / n ! * t ^ n)
        ((1 - 134 * t - 299 * t ^ 2) ^ (-1 / 2 : ℂ)) := by
  filter_upwards [generating_function 7 (-3) 11 5] with t h
  convert! h using 2
  ring

-- No `sorry`: these should list only Lean's three standard axioms.
#print axioms generating_function
#print axioms legendre_generating_function
#print axioms pick_your_own
