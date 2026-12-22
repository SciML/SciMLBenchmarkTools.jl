# Work-Precision Diagrams & Tags

[`WorkPrecision`](@ref) records measured runtime, errors, tolerances, step sizes, and
solver statistics for a single solver configuration across tolerances or budgets.
[`WorkPrecisionSet`](@ref) groups multiple [`WorkPrecision`](@ref) curves together for
comparison and plotting.

## Error Metrics

Inspect the active error metrics computed for a set with [`available_errors`](@ref):

- Linear solves default to `:relres` (exact working-precision relative residual) and also
  support cached re-solve lanes (`:resolve`).
- Nonlinear solves default to `:l2` and support `:l2`, `:l∞`, and `:linf`.
- Optimization benchmarks record objective values and (when `opt_value` is known)
  objective gaps.

## Tags and Filtering

Algorithms receive automatic metadata tags from [`auto_tags`](@ref) and optional package
specializations of [`preset_algorithm_tags`](@ref). Classify tags with [`tag_kind`](@ref)
into `:family`, `:trait`, `:role`, `:provider`, `:variant`, `:domain`, or `:unknown`.

Useful selection utilities:

- [`get_tags`](@ref), [`unique_tags`](@ref)
- [`filter_by_tags`](@ref), [`exclude_by_tags`](@ref)
- [`merge_wp_sets`](@ref)
- [`with_autodiff_variants`](@ref)

## Ranking and Plotting

- [`wp_area`](@ref): area metric summarizing a work-precision curve.
- [`best_by_tag`](@ref), [`best_of_families`](@ref): select top performers per tag or
  algorithm family.
- [`autoplot`](@ref): generate grouped family, best-of-families, and overview plots using
  `RecipesBase` / `Plots`.
