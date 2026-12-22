# Reports, Persistence & Analysis

## Running Plans

[`execute_plan`](@ref) runs every [`LaneSpec`](@ref) in a [`BenchmarkPlan`](@ref) and
returns a [`BenchmarkReport`](@ref). [`autobenchmark`](@ref) combines
[`benchmark_plan`](@ref) and [`execute_plan`](@ref) in one call.

Failed or timed-out runs are captured as [`BenchmarkFailure`](@ref) entries with `NaN`
times and errors rather than aborting the sweep.

## Inspecting Reports

- [`plot_views`](@ref): materialize the report's planned plot dictionary.
- [`failure_table`](@ref): tabular summary of failed or timed-out tolerance points.
- [`exclusion_table`](@ref): tabular summary of skipped catalog candidates and reasons.
- [`report_table`](@ref): Tables.jl-compatible column `NamedTuple` across one or more
  reports.
- [`report_summary_markdown`](@ref): concise Markdown report summary.

## Pareto Analysis & Rankings

- [`pareto_frontier`](@ref): non-dominated error/time points for a lane or set.
- [`pareto_summary`](@ref): per-method Pareto frontier participation summary.
- [`rank_methods`](@ref): aggregate ranking across a [`WorkPrecisionSet`](@ref) or
  [`BenchmarkReport`](@ref).
- [`summarize_reports`](@ref): multi-report summary across a benchmark suite.

## Persistence & Regression Diffing

Save and reload reports with [`save_report`](@ref) and [`load_report`](@ref). Compare two
reports using [`diff_reports`](@ref), which returns a [`ReportDiff`](@ref) and checks
plan compatibility via fingerprints so incompatible error sources or configurations are
never silently mixed.
