# Solver Catalog

`SciMLBenchmarkTools.jl` avoids hard solver dependencies by discovering available
algorithms dynamically from loaded packages.

## `SciMLBase.alg_spec` Discovery

Calling [`default_catalog`](@ref) inspects methods registered on `SciMLBase.alg_spec` in
currently loaded packages and converts supported domain specs (`LinearAlgSpec`,
`NonlinearAlgSpec`, `OptimizationAlgSpec`) into [`AlgorithmSpec`](@ref) entries inside an
[`AlgorithmCatalog`](@ref). Domain-specific capability flags are stored in
`AlgorithmSpec.extra`.

Use [`catalog_specs`](@ref) to filter by `domain`, `coverage`, and `external` policy.

## Registering Custom Providers

Packages or applications that want to expose additional benchmarkable configurations can
register a provider callback with [`register_catalog_provider!`](@ref) and remove it with
[`unregister_catalog_provider!`](@ref):

```julia
register_catalog_provider!(:my_solvers, env -> [
    AlgorithmSpec(;
        id = :my_method,
        name = "MyMethod",
        factory = (_ctx, _env) -> MyMethod(),
        families = (:newton,),
        provider = :my_solvers,
        domains = (:nonlinear,),
        coverage = :core,
    ),
])
```

## Candidate Dispositions

When [`benchmark_plan`](@ref) evaluates catalog entries against a
[`BenchmarkContext`](@ref), every candidate receives a [`CandidateDisposition`](@ref)
indicating whether it was included or skipped and the human-readable reason.
