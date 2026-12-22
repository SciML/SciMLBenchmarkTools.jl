# SciMLBenchmarkTools.jl

[![Join the chat at https://julialang.zulipchat.com #sciml-bridged](https://img.shields.io/static/v1?label=Zulip&message=chat&color=9558b2&labelColor=389826)](https://julialang.zulipchat.com/#narrow/stream/279055-sciml-bridged)
[![Global Docs](https://img.shields.io/badge/docs-SciML-blue.svg)](https://docs.sciml.ai/SciMLBenchmarkTools/stable/)
[![Build Status](https://github.com/SciML/SciMLBenchmarkTools.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/SciML/SciMLBenchmarkTools.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![ColPrac: Contributor's Guide on Collaborative Practices for Community Packages](https://img.shields.io/badge/ColPrac-Contributor%27s%20Guide-blueviolet)](https://github.com/SciML/ColPrac)
[![SciML Code Style](https://img.shields.io/static/v1?label=code%20style&message=SciML&color=9558b2&labelColor=389826)](https://github.com/SciML/SciMLStyle)

Declarative cross-domain solver benchmarking profiles, catalogs, work-precision diagrams,
and reproducible benchmark reports for the SciML ecosystem.

`SciMLBenchmarkTools.jl` depends only on lightweight core packages (`SciMLBase`,
`CommonSolve`, `RecipesBase`, `StructArrays`, and Julia stdlibs). It discovers loaded
solvers dynamically via `SciMLBase.alg_spec` and registered catalog providers.

## Installation

```julia
using Pkg
Pkg.add("SciMLBenchmarkTools")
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

Built-in profiles cover:

- **Linear solves**: `DenseLinearSolve`, `SparseLinearSolve`
- **Nonlinear solves**: `NonlinearRootfind`, `NonlinearLeastSquares`, `IntervalNonlinear`
- **Optimization**: `LocalOptimization`, `GlobalOptimization`

See the [SciML documentation](https://docs.sciml.ai/SciMLBenchmarkTools/stable/) for
tutorials, manual pages, and full API reference.

## License

`SciMLBenchmarkTools.jl` is licensed under the MIT License. See [`LICENSE.md`](LICENSE.md).
