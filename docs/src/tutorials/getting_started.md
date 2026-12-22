# [Getting Started](@id getting_started)

This tutorial walks through planning, running, visualizing, ranking, and persisting
benchmarks with `SciMLBenchmarkTools.jl`.

## Linear Systems

Inspect the plan before running any solves using [`benchmark_plan`](@ref):

```julia
using LinearAlgebra, LinearSolve, SciMLBenchmarkTools

n = 64
A = randn(n, n)
A = A' * A + 1.0I
b = randn(n)
prob = LinearProblem(A, b)

plan = benchmark_plan(prob, DenseLinearSolve(); numruns = 5)
println(plan)
```

Execute the plan with [`execute_plan`](@ref) (or use [`autobenchmark`](@ref) directly):

```julia
report = execute_plan(plan)
println(report_summary_markdown(report))
```

Inspect Pareto winners and flatten the report into a Tables.jl-compatible column table:

```julia
summary = pareto_summary(report)
tbl = report_table(report)
```

## Nonlinear Rootfinding and Least Squares

Load the nonlinear solver packages you want included in the catalog, then run
[`NonlinearRootfind`](@ref), [`NonlinearLeastSquares`](@ref), or
[`IntervalNonlinear`](@ref):

```julia
using NonlinearSolve, SciMLBenchmarkTools

f(u, p) = [u[1]^2 - 2.0, u[2]^2 - 3.0]
prob = NonlinearProblem(f, [1.0, 1.5])
report = autobenchmark(prob, NonlinearRootfind(); numruns = 5)
views = plot_views(report)
```

## Optimization

For optimization problems, pass [`LocalOptimization`](@ref) or
[`GlobalOptimization`](@ref). Pass `opt_value` when the known optimal objective value is
available to measure objective gaps:

```julia
using Optimization, OptimizationOptimJL, ForwardDiff, SciMLBenchmarkTools

rosenbrock(x, p) = (1.0 - x[1])^2 + 100.0 * (x[2] - x[1]^2)^2
optf = OptimizationFunction(rosenbrock, AutoForwardDiff())
prob = OptimizationProblem(optf, [-1.0, 1.0])

report = autobenchmark(
    prob,
    LocalOptimization(; opt_value = 0.0, numruns = 3),
)
println(report_summary_markdown(report))
```

## Saving, Loading, and Comparing Reports

Persist reports to disk and compare compatible runs with [`diff_reports`](@ref):

```julia
save_report("linear_report.jls", report)
loaded = load_report("linear_report.jls")

# Compare two runs produced from matching plans
diff = diff_reports(loaded, report)
```
