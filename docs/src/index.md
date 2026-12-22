# SciMLBenchmarkTools.jl

Declarative cross-domain benchmarking profiles, solver catalogs, work-precision diagrams,
and reproducible benchmark reports for the SciML ecosystem.

`SciMLBenchmarkTools.jl` stays dependency-light and solver-agnostic: it discovers loaded
algorithms via `SciMLBase.alg_spec` (and optional registered catalog providers), builds
explicit inspectable benchmark plans without executing solves, runs work-precision sweeps
across tolerances or budgets, and produces Pareto rankings, plots, tables, and serialized
reports.

## Installation

Install from the Julia Pkg REPL:

```julia
using Pkg
Pkg.add("SciMLBenchmarkTools")
```

Load whichever SciML solver packages you want to benchmark alongside `SciMLBenchmarkTools`:

```julia
using SciMLBenchmarkTools, LinearSolve
```

## Quick Start

```julia
using LinearAlgebra, LinearSolve, SciMLBenchmarkTools

n = 64
A = randn(n, n)
A = A' * A + 1.0I
b = randn(n)
prob = LinearProblem(A, b)

report = autobenchmark(prob, DenseLinearSolve(); numruns = 5)
println(report_summary_markdown(report))
```

See [Getting Started](@ref getting_started) for walkthroughs across linear, nonlinear,
and optimization benchmarks.

This package is part of the [SciML documentation](https://docs.sciml.ai/Overview/stable/),
with released package docs published at
[docs.sciml.ai/SciMLBenchmarkTools/stable/](https://docs.sciml.ai/SciMLBenchmarkTools/stable/).

## Architecture

1. **Catalog ([`AlgorithmSpec`](@ref), [`AlgorithmCatalog`](@ref))**: discovers loaded
   `SciMLBase.alg_spec` definitions and registered providers without adding hard solver
   dependencies.
2. **Profiles & Plans ([`AbstractBenchmarkProfile`](@ref), [`benchmark_plan`](@ref))**:
   inspects a problem via [`benchmark_context`](@ref) and emits an inspectable
   [`BenchmarkPlan`](@ref) recording included and skipped candidates, lanes, budgets, and
   plot views.
3. **Execution & Reports ([`execute_plan`](@ref), [`autobenchmark`](@ref),
   [`BenchmarkReport`](@ref))**: runs the planned [`WorkPrecisionSet`](@ref) sweeps,
   records failures and timeouts as `NaN` entries, and summarizes results with Pareto
   frontiers, rankings, tables, and plots.
4. **Persistence & Comparison ([`save_report`](@ref), [`load_report`](@ref),
   [`diff_reports`](@ref))**: stores reports safely on disk and compares compatible runs
   using plan fingerprints.

## Supported Domains

| Domain | Profiles |
| --- | --- |
| Linear Solves | [`DenseLinearSolve`](@ref), [`SparseLinearSolve`](@ref) |
| Nonlinear Solves | [`NonlinearRootfind`](@ref), [`NonlinearLeastSquares`](@ref), [`IntervalNonlinear`](@ref) |
| Optimization | [`LocalOptimization`](@ref), [`GlobalOptimization`](@ref) |
