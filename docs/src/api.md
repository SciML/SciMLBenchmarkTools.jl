# API Reference

## Work-Precision Diagrams

```@docs
SciMLBenchmarkTools.WorkPrecision
SciMLBenchmarkTools.WorkPrecisionSet
SciMLBenchmarkTools.available_errors
```

## Tags, Filtering & Selection

```@docs
SciMLBenchmarkTools.auto_tags
SciMLBenchmarkTools.preset_algorithm_tags
SciMLBenchmarkTools.tag_kind
SciMLBenchmarkTools.filter_by_tags
SciMLBenchmarkTools.exclude_by_tags
SciMLBenchmarkTools.get_tags
SciMLBenchmarkTools.unique_tags
SciMLBenchmarkTools.merge_wp_sets
SciMLBenchmarkTools.wp_area
SciMLBenchmarkTools.best_by_tag
SciMLBenchmarkTools.best_of_families
SciMLBenchmarkTools.with_autodiff_variants
SciMLBenchmarkTools.autoplot
```

## Solver Catalog

```@docs
SciMLBenchmarkTools.AlgorithmSpec
SciMLBenchmarkTools.AlgorithmCatalog
SciMLBenchmarkTools.CandidateDisposition
SciMLBenchmarkTools.default_catalog
SciMLBenchmarkTools.catalog_specs
SciMLBenchmarkTools.register_catalog_provider!
SciMLBenchmarkTools.unregister_catalog_provider!
```

## Profiles & Planning

```@docs
SciMLBenchmarkTools.AbstractBenchmarkProfile
SciMLBenchmarkTools.DenseLinearSolve
SciMLBenchmarkTools.SparseLinearSolve
SciMLBenchmarkTools.NonlinearRootfind
SciMLBenchmarkTools.NonlinearLeastSquares
SciMLBenchmarkTools.IntervalNonlinear
SciMLBenchmarkTools.LocalOptimization
SciMLBenchmarkTools.GlobalOptimization
SciMLBenchmarkTools.BenchmarkContext
SciMLBenchmarkTools.benchmark_context
SciMLBenchmarkTools.LaneSpec
SciMLBenchmarkTools.PlotSpec
SciMLBenchmarkTools.PlotPlan
SciMLBenchmarkTools.BenchmarkPlan
SciMLBenchmarkTools.benchmark_plan
```

## Execution & Reports

```@docs
SciMLBenchmarkTools.BenchmarkFailure
SciMLBenchmarkTools.BenchmarkReport
SciMLBenchmarkTools.execute_plan
SciMLBenchmarkTools.autobenchmark
SciMLBenchmarkTools.plot_views
SciMLBenchmarkTools.failure_table
SciMLBenchmarkTools.exclusion_table
SciMLBenchmarkTools.report_summary_markdown
```

## Persistence & Analysis

```@docs
SciMLBenchmarkTools.save_report
SciMLBenchmarkTools.load_report
SciMLBenchmarkTools.report_table
SciMLBenchmarkTools.pareto_frontier
SciMLBenchmarkTools.pareto_summary
SciMLBenchmarkTools.rank_methods
SciMLBenchmarkTools.summarize_reports
SciMLBenchmarkTools.ReportDiff
SciMLBenchmarkTools.diff_reports
```

## Extension Hooks

```@docs
SciMLBenchmarkTools._profile_domain
SciMLBenchmarkTools._execute_lane
SciMLBenchmarkTools._sanitize_profile
SciMLBenchmarkTools._collect_extra_metadata
```
