# Changelog

All notable changes to `SciMLBenchmarkTools.jl` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-22

### Added

- Dependency-light generic benchmarking core: `WorkPrecision`, `WorkPrecisionSet`,
  `available_errors`, tag/filter helpers, `autoplot`, `AlgorithmSpec`,
  `AlgorithmCatalog`, `CandidateDisposition`, `default_catalog`, `catalog_specs`,
  `register_catalog_provider!`, `unregister_catalog_provider!`,
  `AbstractBenchmarkProfile`, `BenchmarkContext`, `benchmark_context`, `LaneSpec`,
  `PlotSpec`, `PlotPlan`, `BenchmarkPlan`, `benchmark_plan`, `BenchmarkFailure`,
  `BenchmarkReport`, `execute_plan`, `autobenchmark`, `plot_views`, `failure_table`,
  `exclusion_table`, `report_summary_markdown`, `save_report`, `load_report`,
  `report_table`, `pareto_frontier`, `pareto_summary`, `rank_methods`,
  `summarize_reports`, `ReportDiff`, and `diff_reports`.
- Linear solve profiles (`DenseLinearSolve`, `SparseLinearSolve`) with `LinearAlgSpec`
  discovery, exact working-precision `:relres`, and cached `:resolve` benchmarking.
- Optimization profiles (`LocalOptimization`, `GlobalOptimization`) with
  `OptimizationAlgSpec` discovery, objective-gap precision, and `:first_order` family
  aliasing to `:first_order_optimization`.
- Nonlinear profiles (`NonlinearRootfind`, `NonlinearLeastSquares`, `IntervalNonlinear`)
  with `NonlinearAlgSpec` discovery, multi-norm `WorkPrecision`/`WorkPrecisionSet`, shared
  reference normalization, failed-solve `NaN` handling, and `:bounded` family aliasing to
  `:bounded_nonlinear`.
- `DiffEqDevTools` interop hooks: `_execute_lane` dispatch hook in `execute_plan`,
  `SciMLBase.ODEAlgSpec` and `SciMLBase.SDEAlgSpec` catalog discovery, `_needs_dense`,
  Val-dispatched `_lane_label` / `_family_label`, and ODE/DDE/DAE/SDE tags and provider
  detectors (zero additional dependencies).
- Standard SciML CI workflows (`CI`, `Documentation`, `DocPreviewCleanup`, `Downgrade`,
  `FormatCheck`, `RunicSuggestions`, `SpellCheck`, `DependabotAutoMerge`, `TagBot`),
  Dependabot config, Documenter site, `README.md`, and `CHANGELOG.md`.
