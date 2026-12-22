# Benchmark Profiles & Plans

A benchmark profile subtypes [`AbstractBenchmarkProfile`](@ref) and declaratively describes
solver selection, coverage, lanes, error metrics, and plotting views for a problem class.

## Built-in Profiles

- **Linear solves**: [`DenseLinearSolve`](@ref), [`SparseLinearSolve`](@ref)
- **Nonlinear solves**: [`NonlinearRootfind`](@ref), [`NonlinearLeastSquares`](@ref),
  [`IntervalNonlinear`](@ref)
- **Optimization**: [`LocalOptimization`](@ref), [`GlobalOptimization`](@ref)

## Inspecting Problems and Building Plans

Use [`benchmark_context`](@ref) to inspect a problem and loaded environment into a
[`BenchmarkContext`](@ref), and [`benchmark_plan`](@ref) to assemble a complete
[`BenchmarkPlan`](@ref) without executing any solver calls:

```julia
ctx = benchmark_context(prob, profile)
plan = benchmark_plan(prob, profile)
```

Each [`BenchmarkPlan`](@ref) contains:

- `lanes::Vector{LaneSpec}`: ordered [`LaneSpec`](@ref) entries describing the solver
  setups, tolerances, error metrics, and references for each sweep.
- `dispositions` and `skipped`: [`CandidateDisposition`](@ref) records explaining why
  each catalog candidate was included or excluded.
- `plot_plan::PlotPlan`: [`PlotSpec`](@ref) definitions describing which views
  [`plot_views`](@ref) and [`autoplot`](@ref) render.
- `fingerprint::String`: SHA-256 hash summarizing the problem, profile, lanes, and
  error-source configuration for safe comparison via [`diff_reports`](@ref).

## Common Profile Controls

- `coverage`: `:core`, `:recommended`, or `:comprehensive`.
- `external`: `:available`, `:only`, or `:none`.
- `exclude`: algorithm IDs to skip explicitly.
- `reference_ids`: IDs highlighted as reference baselines in generated plots.
- `extra_setups`: custom setup dictionaries appended to eligible lanes.
- `timeout`, `maxiters`, `numruns`, `abstols`, `reltols`: execution budgets.
