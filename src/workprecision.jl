# Errors recorded for a tolerance whose solve failed or was cut off by `timeout`.
_nan_errors() = Dict{Symbol, Float64}(:l∞ => NaN, :L2 => NaN, :final => NaN, :l2 => NaN, :L∞ => NaN)

_setup_tags(setup) = Vector{Symbol}(get(setup, :tags, Symbol[]))
_setup_name(setup) = get(setup, :name, _default_name(setup[:alg]))

"""
    preset_algorithm_tags(alg) -> Vector{Symbol}

Return package-provided metadata tags for `alg` (such as provider, family, and structural
trait tags). Solver packages may specialize `SciMLBenchmarkTools.preset_algorithm_tags(alg::MyAlg)`
so [`auto_tags`](@ref) and [`WorkPrecisionSet`](@ref) pick up their metadata automatically.
"""
preset_algorithm_tags(alg) = _preset_algorithm_tags(alg)
_preset_algorithm_tags(alg) = Symbol[]

const _FAMILY_TAGS = Set(
    [
        :adams, :amf, :augmented_lagrangian, :bdf, :bounded_nonlinear, :bracketing,
        :cholesky, :conjugate_gradient, :direct_search, :distributed, :esdirk,
        :euler_maruyama, :evolutionary, :exponential, :explicit_rk, :extrapolation,
        :firk, :first_order_optimization, :fixed_point, :global_search, :gpu_offload,
        :higher_order, :imex, :implicit_rk, :implicit_sde, :interior_point, :krylov,
        :least_norm, :least_squares, :linear, :low_storage_rk, :lu, :metaheuristic,
        :milstein, :multirate, :multistep, :newton, :partitioned, :polyalgorithm,
        :pseudo_transient, :qr, :quasi_newton, :random_search, :rk, :rkn, :rosenbrock,
        :sdc, :sdirk, :secant, :simplex, :sparse_cholesky, :sparse_lu, :sparse_qr,
        :spectral, :sqp, :sra, :sri, :srock, :ssprk, :stabilized, :stabilized_rk,
        :stochastic_approximation, :svd, :swarm, :symmetric, :symplectic, :taylor,
        :trust_region, :weak_srk,
    ]
)
const _TRAIT_TAGS = Set(
    [
        :adaptive, :composite, :derivative_free, :diagonal_only, :explicit,
        :fixed_budget, :fixed_step, :global_opt, :implicit, :split, :stochastic,
        :variable_order,
    ]
)
const _ROLE_TAGS = Set([:recommended, :reference])
const _PROVIDER_TAGS = Set(
    [
        :blackboxoptim, :bracketingnonlinearsolve, :cmaes, :cuda, :daskr, :dassl,
        :delaydiffeq, :external, :fastlevenbergmarquardt, :fixedpoint_acceleration,
        :gcmaes, :hypre, :ipopt, :irkgl, :lbfgsb, :leastsquaresoptim, :linearsolve,
        :lsoda, :madnlp, :manopt, :metaheuristics, :metal, :minpack,
        :multistartoptimization, :mumps, :nlopt, :nlsolve, :nomad, :nonlinearsolve,
        :odeinterface, :optim, :optimisers, :ordinarydiffeq, :pardiso, :paru, :petsc,
        :prima, :quaddirect, :scipy, :siamfanlequations, :simplenonlinearsolve,
        :sparspak, :speedmapping, :stochasticdiffeq, :sundials, :superlu_dist,
    ]
)
const _VARIANT_TAGS = Set(
    [
        :apple_accelerate, :blis, :bounded, :bounds, :cache_reuse, :constrained,
        :dae_residual, :dense, :dense_output, :direct, :dynamic, :endpoint,
        :extrapolation_tuning, :factorize, :gpu, :iterative, :linsolve_variant,
        :mass_matrix, :matrix_free, :mixed_precision, :mkl, :mpi, :objective,
        :objective_gap, :offload, :preconditioned, :pure_julia, :rectangular,
        :recursive_factorization, :resolve, :simd,
        :sparse, :sparse_jac, :spd, :static, :stratonovich, :threaded, :timeseries,
        :tuning, :unconstrained, :weak,
    ]
)
const _DOMAIN_TAGS = Set(
    [
        :bv, :dae, :dde, :global_optimization, :interval_nonlinear, :linear,
        :linear_solver, :local_optimization, :nlls, :nonstiff, :nonlinear, :ode,
        :optimization, :pde, :rode, :sde, :stiff,
    ]
)

"""
    tag_kind(tag::Symbol) -> Symbol

Return the semantic kind of a benchmark tag: `:family`, `:trait`, `:role`, `:provider`,
`:variant`, `:domain`, or `:unknown`. Order tags such as `:order_5` are traits, and
automatic-differentiation tags such as `:autodiff_forwarddiff` are variants.

[`autoplot`](@ref) uses only `:family` tags for automatic family discovery. Pass its
`families` keyword for one-off custom families. Packages defining a stable family tag
can make it discoverable with a specialization such as
`SciMLBenchmarkTools.tag_kind(::Val{:my_family}) = :family`.
"""
tag_kind(tag::Symbol) = tag_kind(Val(tag))
function tag_kind(::Val{tag}) where {tag}
    tag in _FAMILY_TAGS && return :family
    (tag in _TRAIT_TAGS || startswith(string(tag), "order_")) && return :trait
    tag in _ROLE_TAGS && return :role
    tag in _PROVIDER_TAGS && return :provider
    (tag in _VARIANT_TAGS || startswith(string(tag), "autodiff_")) && return :variant
    tag in _DOMAIN_TAGS && return :domain
    return :unknown
end

function _known_alg_order(alg)
    if nameof(typeof(alg)) === :ARKODE && hasfield(typeof(alg), :order)
        has_etable = hasfield(typeof(alg), :etable) && getfield(alg, :etable) !== nothing
        has_itable = hasfield(typeof(alg), :itable) && getfield(alg, :itable) !== nothing
        if !has_etable && !has_itable
            ord = getfield(alg, :order)
            ord isa Integer && ord > 0 && return ord
        end
    end
    applicable(SciMLBase.alg_order, alg) || return nothing
    try
        return SciMLBase.alg_order(alg)
    catch err
        if err isa ErrorException && err.msg == "Order is not defined for this algorithm"
            return nothing
        end
        rethrow()
    end
end

_order_tag(order) = Symbol("order_", replace(string(order), "//" => "_", "." => "_"))

"""
    auto_tags(alg) -> Vector{Symbol}

Return preset metadata tags derived from the public traits and type hierarchy of `alg`.
Differential-equation algorithms receive an order tag such as `:order_5` (or
`:order_3_2` for order `3 // 2`) when their order is defined, plus `:adaptive` or
`:fixed_step`. Solver packages may add implicitness, family, and structural traits via [`preset_algorithm_tags`](@ref).

Algorithms without applicable traits return an empty vector. [`WorkPrecision`](@ref)
and [`WorkPrecisionSet`](@ref) merge these presets with explicit tags by default.
"""
auto_tags(alg) = Symbol[]
function auto_tags(alg::SciMLBase.AbstractSciMLAlgorithm)
    presets = preset_algorithm_tags(alg)
    tags = Symbol[]
    order = :variable_order in presets ? nothing : _known_alg_order(alg)
    order === nothing || push!(tags, _order_tag(order))
    if applicable(SciMLBase.isadaptive, alg)
        push!(tags, SciMLBase.isadaptive(alg) ? :adaptive : :fixed_step)
    end
    append!(tags, presets)
    return unique!(tags)
end

function _combined_tags(alg, tags, include_auto_tags)
    combined = include_auto_tags ? auto_tags(alg) : Symbol[]
    if include_auto_tags && !isempty(tags)
        if :explicit in tags
            filter!(t -> t !== :implicit, combined)
        elseif :implicit in tags
            filter!(t -> t !== :explicit, combined)
        end
        if any(t -> startswith(string(t), "order_"), tags)
            filter!(t -> !startswith(string(t), "order_"), combined)
        end
    end
    append!(combined, tags)
    return unique!(combined)
end

function _timed_out(timeout, solve_time, name, abstol)
    (timeout === nothing || solve_time <= timeout) && return false
    @warn "$name exceeded the $(timeout)s timeout at abstol=$abstol " *
        "($(round(solve_time, sigdigits = 3))s); recording this point as NaN."
    return true
end

# Build the `errors` StructArray from the per-tolerance error `Dict`s.
# A failed tolerance records a different key set than a successful one and `Dict`
# iteration order is unspecified, so `NamedTuple.(dicts)` can yield differently-typed
# NamedTuples whose element type widens to bare `NamedTuple` — which StructArrays 0.7
# rejects. Use the union of keys in a fixed order and fill the gaps with NaN.
# When all dicts are empty (or `dicts` itself is empty), fall back to `default_keys`
# (or `_nan_errors()` keys) because StructArrays 0.7 rejects `NamedTuple{(), Tuple{}}`.
function _dicts_to_structarray(dicts, default_keys = keys(_nan_errors()))
    raw_ks = isempty(dicts) ? Symbol[] : mapreduce(d -> collect(keys(d)), vcat, dicts)
    if isempty(raw_ks)
        ks = Tuple(sort!(unique!(Symbol[k for k in default_keys])))
        isempty(ks) && (ks = Tuple(sort!(collect(keys(_nan_errors())))))
        n = length(dicts)
        return StructArray(NamedTuple{ks}(ntuple(_ -> fill(NaN, n), length(ks))))
    end
    ks = Tuple(sort!(unique!(raw_ks)))
    V = mapreduce(valtype, promote_type, dicts)
    T = all(d -> length(d) == length(ks), dicts) ? V : promote_type(V, Float64)
    NT = NamedTuple{ks, NTuple{length(ks), T}}
    return StructArray([NT(Tuple(get(d, k, NaN) for k in ks)) for d in dicts])
end

# Default names of algorithms:
# Workaround for `MethodOfSteps` algorithms, otherwise they are all called "MethodOfSteps"
# Ideally this would be a trait (in SciMLBase?), so packages could implement it
function _default_name(alg)
    return __default_name(alg)
end
__default_name(alg) = string(nameof(typeof(alg)))
if isdefined(SciMLBase, :AbstractDDEAlgorithm)
    function _default_name(alg::SciMLBase.AbstractDDEAlgorithm)
        return isdefined(alg, :alg) ? _default_name(alg.alg) : __default_name(alg)
    end
end


## WorkPrecisions

"""
    WorkPrecision(
        prob, alg, abstols, reltols, dts = nothing;
        name = nothing, appxsol = nothing, error_estimate = :final,
        error_estimates = nothing,
        numruns = 20, seconds = 2, tags = Symbol[], auto_tags = true,
        timeout = nothing, kwargs...
    )

Measure error and execution time for `alg` at corresponding absolute and relative
tolerances. When `dts` is provided, its entries select a fixed time step for each
tolerance pair. The result stores the measured errors, timings, solver statistics, and
inputs for plotting a work-precision diagram.

Use `appxsol` as a numerical reference when the problem has no analytic solution.
`tags` attaches metadata symbols used by [`filter_by_tags`](@ref) and the plot recipe.
They are merged with [`auto_tags(alg)`](@ref) unless `auto_tags = false`.
`error_estimates` requests multiple error metrics from one solve (for example
`[:final, :l2, :L2]` for differential equations, or `[:l2, :l∞]` for nonlinear problems),
deriving default `timeseries_errors` and `dense_errors` flags when not explicitly provided.
For nonlinear problems (`NonlinearProblem`, `NonlinearLeastSquaresProblem`,
`IntervalNonlinearProblem`), supported norms are `:l2`, `:l∞`, and `:linf` (default `:l2`).
`timeout` gives a per-tolerance wall-clock budget in seconds; see [`WorkPrecisionSet`](@ref).
Additional keyword arguments are forwarded to `solve`.
"""
mutable struct WorkPrecision
    prob::Any
    abstols::Any
    reltols::Any
    errors::Any
    times::Any
    dts::Any
    stats::Any
    name::Any
    error_estimate::Any
    N::Int
    tags::Vector{Symbol}
end

function WorkPrecision(
        prob, abstols, reltols, errors, times, dts, stats, name, error_estimate, N
    )
    return WorkPrecision(
        prob, abstols, reltols, errors, times, dts, stats, name, error_estimate, N,
        Symbol[]
    )
end

"""
    WorkPrecisionSet(
        prob, abstols, reltols, setups; error_estimates = nothing,
        timeout = nothing, kwargs...
    )

Build one [`WorkPrecision`](@ref) result for each solver configuration in `setups` so
their work-precision curves can be compared. Each setup is a dictionary containing an
`:alg` and may override the shared tolerances or fixed step sizes with `:abstols`,
`:reltols`, or `:dts`, or its legend entry with `:name`. Preset tags from
[`auto_tags`](@ref) are attached by default and merged with any `:tags` entry. Set
`:auto_tags => false` in a setup to use only its explicit tags. The resulting metadata
is used by [`filter_by_tags`](@ref), [`best_of_families`](@ref), [`autoplot`](@ref),
and the plot recipe to build family and cross-family comparisons.

`error_estimates` requests several error metrics from a single run (for example
`[:final, :l2, :L2]` for differential equations, or `[:l2, :l∞]` for nonlinear problems),
so plots for each metric can be drawn without re-solving; the computed metrics are reported
by [`available_errors`](@ref). For nonlinear problems, `error_estimate` defaults to `:l2`
and supported norms are `:l2`, `:l∞`, and `:linf`. `error_estimate` remains the metric the
plot recipe defaults to.

`timeout` is a per-tolerance wall-clock budget in seconds. A solve is never
interrupted, but once one exceeds the budget its repeated timing runs are skipped and
its error and time are recorded as `NaN`, which the plot recipe drops.
"""
mutable struct WorkPrecisionSet
    wps::Vector{WorkPrecision}
    N::Int
    abstols::Any
    reltols::Any
    prob::Any
    setups::Any
    names::Any
    error_estimate::Any
    numruns::Any
    active_error_estimates::Vector{Symbol}
end

function WorkPrecisionSet(
        wps, N, abstols, reltols, prob, setups, names, error_estimate, numruns
    )
    return WorkPrecisionSet(
        wps, N, abstols, reltols, prob, setups, names, error_estimate, numruns,
        Symbol[error_estimate]
    )
end

"""
    available_errors(wp_set::WorkPrecisionSet) -> Vector{Symbol}

Return the error estimates computed for `wp_set`, i.e. the `error_estimates` requested
from [`WorkPrecisionSet`](@ref) or, when none were, the single `error_estimate`. For
nonlinear problems, supported norms are `:l2`, `:l∞`, and `:linf`. Each one is a valid
`x` for the plot recipe.
"""
available_errors(wp_set::WorkPrecisionSet) = wp_set.active_error_estimates

# DiffEqDevTools imports both predicates to select the solution data it must save.
_needs_timeseries(error_estimates) = any(e -> e ∈ TIMESERIES_ERRORS, error_estimates)
_needs_dense(error_estimates) = any(e -> e ∈ DENSE_ERRORS, error_estimates)


const _NonlinearWPProb = Union{
    SciMLBase.AbstractNonlinearProblem,
    AbstractVector{<:SciMLBase.AbstractNonlinearProblem},
}

_is_valid_nonlinear_norm(e::Symbol) = e === :l2 || e === :l∞ || e === :linf

function _is_single_nonlinear_ref(prob, ref)
    ref === nothing && return true
    (ref isa SciMLBase.AbstractNonlinearSolution || ref isa SciMLBase.AbstractTimeseriesSolution) && return true
    ref isa Number && return true
    if ref isa AbstractArray && eltype(ref) <: Number
        if prob isa AbstractArray && !isempty(prob) &&
                all(p -> p isa SciMLBase.AbstractIntervalNonlinearProblem, prob)
            return false
        end
        return true
    end
    return false
end

function _normalize_nonlinear_appxsol(prob, ref)
    if prob isa AbstractArray
        if _is_single_nonlinear_ref(prob, ref)
            return [ref for _ in eachindex(prob)]
        end
        ref isa AbstractArray || throw(
            ArgumentError(
                lazy"Expected `reference` to be a single solution/state or an array matching problem vector length ($(length(prob)))."
            )
        )
        length(ref) == length(prob) || throw(
            ArgumentError(
                lazy"Expected `reference` vector length ($(length(ref))) to match problem vector length ($(length(prob)))."
            )
        )
        return ref
    end
    _is_single_nonlinear_ref(prob, ref) || throw(
        ArgumentError(
            lazy"Expected a single nonlinear reference solution or numeric state for a single problem, got $(typeof(ref))."
        )
    )
    return ref
end

function _default_wp_error_estimate(prob)
    if isdefined(SciMLBase, :LinearProblem) && prob isa SciMLBase.LinearProblem
        return :relres
    elseif prob isa _NonlinearWPProb
        return :l2
    else
        return :final
    end
end

function _check_nonlinear_ref_shape(sol_u, ref)
    ref === nothing && return nothing
    ref_u = ref isa SciMLBase.AbstractNonlinearSolution ? ref.u : ref
    if (sol_u isa AbstractArray) != (ref_u isa AbstractArray) ||
            (sol_u isa AbstractArray && size(sol_u) != size(ref_u))
        throw(
            ArgumentError(
                lazy"Nonlinear reference shape ($(size(ref_u))) does not match solution shape ($(size(sol_u)))."
            )
        )
    end
    return nothing
end

function _nonlinear_requested_errors(error_estimate::Symbol, error_estimates)
    requested = Symbol[]
    if error_estimates !== nothing
        for e in error_estimates
            es = Symbol(e)
            es in requested || push!(requested, es)
        end
    end
    error_estimate in requested || push!(requested, error_estimate)
    for e in requested
        _is_valid_nonlinear_norm(e) || error(lazy"Unsupported norm used: $(e).")
    end
    return requested
end

function _compute_nonlinear_errors(err, requested_errors::Vector{Symbol})
    d = Dict{Symbol, Float64}()
    for e in requested_errors
        if e === :l2
            d[e] = Float64(norm(err, 2))
        elseif e === :l∞ || e === :linf
            d[e] = Float64(norm(err, Inf))
        else
            error(lazy"Unsupported norm used: $(e).")
        end
    end
    return d
end

# Work precision information for nonlinear problems (including NLLS and interval rootfinding).
function WorkPrecision(
        prob::_NonlinearWPProb, alg, abstols, reltols, dts = nothing; name = nothing,
        appxsol = nothing, error_estimate = :l2, error_estimates = nothing, numruns = 20,
        seconds = 2, timeout = nothing, timeseries_errors = nothing, dense_errors = nothing,
        tags::Vector{Symbol} = Symbol[], auto_tags::Bool = true, kwargs...
    )
    requested_errors = _nonlinear_requested_errors(error_estimate, error_estimates)
    norm_appxsol = _normalize_nonlinear_appxsol(prob, appxsol)
    N = length(abstols)
    errors = Vector{Dict{Symbol, Float64}}(undef, N)
    times = Vector{Float64}(undef, N)
    stats = Vector{Any}(undef, N)
    if name === nothing
        name = "WP-Alg"
    end

    if haskey(kwargs, :prob_choice)
        pc = kwargs[:prob_choice]
        _prob = prob[pc]
        cur_appxsol = norm_appxsol[pc]
    elseif prob isa AbstractArray
        _prob = prob[1]
        cur_appxsol = norm_appxsol[1]
    else
        _prob = prob
        cur_appxsol = norm_appxsol
    end

    let _prob = _prob, cur_appxsol = cur_appxsol
        for i in 1:N
            t_start = time()
            sol = solve(_prob, alg; kwargs..., abstol = abstols[i], reltol = reltols[i])

            stats[i] = sol.stats

            if _timed_out(timeout, time() - t_start, name, abstols[i]) ||
                    !SciMLBase.successful_retcode(sol)
                errors[i] = Dict{Symbol, Float64}(e => NaN for e in requested_errors)
                times[i] = NaN
                continue
            end

            _check_nonlinear_ref_shape(sol.u, cur_appxsol)
            err = cur_appxsol === nothing ? sol.resid : (sol .- cur_appxsol)
            errors[i] = _compute_nonlinear_errors(err, requested_errors)

            benchmark_f = let _prob = _prob, alg = alg, abstols = abstols,
                    reltols = reltols, kwargs = kwargs
                () -> @elapsed solve(
                    _prob, alg;
                    abstol = abstols[i],
                    reltol = reltols[i],
                    kwargs...
                )
            end
            benchmark_f() # pre-compile

            b_t = benchmark_f()
            if b_t > seconds
                times[i] = b_t
            else
                times[i] = mapreduce(_ -> benchmark_f(), min, 2:numruns; init = b_t)
            end
        end
    end

    return WorkPrecision(
        prob, abstols, reltols, _dicts_to_structarray(errors, requested_errors),
        times, dts, stats, name, error_estimate, N,
        _combined_tags(alg, tags, auto_tags)
    )
end

function WorkPrecisionSet(
        prob,
        abstols, reltols, setups;
        print_names = false, names = nothing, appxsol = nothing,
        error_estimate = _default_wp_error_estimate(prob),
        error_estimates = nothing,
        test_dt = nothing, timeout = nothing, kwargs...
    )
    N = length(setups)
    @assert names === nothing || length(setups) == length(names)
    wps = Vector{WorkPrecision}(undef, N)
    if names === nothing
        names = [_setup_name(setup) for setup in setups]
    end
    active = if prob isa _NonlinearWPProb
        _nonlinear_requested_errors(error_estimate, error_estimates)
    else
        error_estimates === nothing ? Symbol[error_estimate] : collect(error_estimates)
    end
    for i in 1:N
        print_names && println(names[i])
        _abstols = get(setups[i], :abstols, abstols)
        _reltols = get(setups[i], :reltols, reltols)
        _dts = get(setups[i], :dts, nothing)
        filtered_setup = filter(p -> p.first in SciMLBase.allowedkeywords, setups[i])
        wps[i] = WorkPrecision(
            prob, setups[i][:alg], _abstols, _reltols, _dts;
            appxsol,
            error_estimate,
            error_estimates = active,
            timeout,
            tags = _setup_tags(setups[i]),
            auto_tags = get(setups[i], :auto_tags, true),
            name = names[i], kwargs..., filtered_setup...
        )
    end
    return WorkPrecisionSet(
        wps, N, abstols, reltols, prob, setups, names, error_estimate,
        nothing, active
    )
end

## Tagging and filtering

_as_tags(tags) = tags isa Symbol ? (tags,) : Tuple(tags)

"""
    get_tags(wp_set::WorkPrecisionSet) -> Vector{Vector{Symbol}}

Return the tags of each entry of `wp_set`, in order. Tags come from the `:tags` entry
of the corresponding setup dictionary.
"""
get_tags(wp_set::WorkPrecisionSet) = [wp.tags for wp in wp_set.wps]

"""
    unique_tags(wp_set::WorkPrecisionSet) -> Vector{Symbol}

Return every tag used by any entry of `wp_set`, sorted and deduplicated.
"""
function unique_tags(wp_set::WorkPrecisionSet)
    alltags = Symbol[]
    for wp in wp_set.wps
        append!(alltags, wp.tags)
    end
    return unique!(sort!(alltags))
end

_has_all_tags(wp, tags) = all(t -> t in wp.tags, tags)
_has_any_tag(wp, tags) = any(t -> t in wp.tags, tags)

"""
    filter_by_tags(wp_set::WorkPrecisionSet, tags::Symbol...) -> WorkPrecisionSet

Return the entries of `wp_set` tagged with every one of `tags` (AND logic), as a new
`WorkPrecisionSet`. Passing no tags returns `wp_set` unchanged.
"""
function filter_by_tags(wp_set::WorkPrecisionSet, tags::Symbol...)
    isempty(tags) && return wp_set
    return _subset_wps(wp_set, findall(wp -> _has_all_tags(wp, tags), wp_set.wps))
end

"""
    exclude_by_tags(wp_set::WorkPrecisionSet, tags::Symbol...) -> WorkPrecisionSet

Return the entries of `wp_set` carrying none of `tags` (OR logic on the exclusion), as
a new `WorkPrecisionSet`. Passing no tags returns `wp_set` unchanged.
"""
function exclude_by_tags(wp_set::WorkPrecisionSet, tags::Symbol...)
    isempty(tags) && return wp_set
    return _subset_wps(wp_set, findall(wp -> !_has_any_tag(wp, tags), wp_set.wps))
end

"""
    merge_wp_sets(sets::WorkPrecisionSet...) -> WorkPrecisionSet

Concatenate the entries of several `WorkPrecisionSet`s into one. The tolerances,
problem and error estimates are taken from the first set, so merging results computed
on different problems or tolerance grids gives a set whose metadata describes only the
first of them.
"""
function merge_wp_sets(sets::WorkPrecisionSet...)
    isempty(sets) && throw(ArgumentError("At least one WorkPrecisionSet is required"))
    wps = reduce(vcat, [s.wps for s in sets])
    setups = reduce(vcat, [s.setups for s in sets])
    names = reduce(vcat, [s.names for s in sets])
    first_set = first(sets)
    return WorkPrecisionSet(
        wps, length(wps), first_set.abstols, first_set.reltols, first_set.prob,
        setups, names, first_set.error_estimate, first_set.numruns,
        first_set.active_error_estimates
    )
end

function _subset_wps(
        wp_set::WorkPrecisionSet, indices;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    isempty(indices) &&
        @warn "No entries match the requested tags. Returning an empty WorkPrecisionSet."
    setups = wp_set.setups isa AbstractVector ? wp_set.setups[indices] : wp_set.setups
    names = wp_set.names isa AbstractVector ? wp_set.names[indices] : wp_set.names
    est = something(error_estimate, wp_set.error_estimate)
    return WorkPrecisionSet(
        wp_set.wps[indices], length(indices), wp_set.abstols, wp_set.reltols,
        wp_set.prob, setups, names, est, wp_set.numruns,
        wp_set.active_error_estimates
    )
end

# Indices selected by the plot recipe's tag keywords: `tags` narrows (AND), then
# `include_tags` adds back entries matching all of those tags, then `exclude_tags`
# drops any entry carrying one of them.
function _selected_indices(
        wp_set::WorkPrecisionSet; tags = nothing, include_tags = nothing,
        exclude_tags = nothing
    )
    indices = collect(eachindex(wp_set.wps))
    if tags !== nothing
        ts = _as_tags(tags)
        indices = filter(i -> _has_all_tags(wp_set.wps[i], ts), indices)
    end
    if include_tags !== nothing
        ts = _as_tags(include_tags)
        extra = findall(wp -> _has_all_tags(wp, ts), wp_set.wps)
        indices = sort!(union(indices, extra))
    end
    if exclude_tags !== nothing
        ts = _as_tags(exclude_tags)
        indices = filter(i -> !_has_any_tag(wp_set.wps[i], ts), indices)
    end
    return indices
end

## Best-of-family selection

# (log10(error), log10(time)) for the tolerances that produced a usable measurement,
# sorted by increasing error.
function _wp_points(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    metric = something(error_estimate, wp.error_estimate)
    metric in propertynames(wp.errors) || throw(
        ArgumentError(
            "Error estimate :$metric is not available in WorkPrecision $(wp.name); " *
                "available estimates: $(propertynames(wp.errors))"
        )
    )
    errs = getproperty(wp.errors, metric)
    pts = [
        (log10(e), log10(t)) for (e, t) in zip(errs, wp.times)
            if isfinite(e) && isfinite(t) && e > 0 && t > 0
    ]
    return sort!(pts; by = first)
end

function _trapezoid(pts)
    return sum(
        0.5 * (pts[i][2] + pts[i - 1][2]) * (pts[i][1] - pts[i - 1][1])
            for i in 2:length(pts)
    )
end

"""
    wp_area(wp::WorkPrecision) -> Float64

Trapezoidal area under the log₁₀(time)-vs-log₁₀(error) curve of `wp`, using the
tolerances that produced a usable (positive, finite) error and time. Lower is
better. Returns `Inf` when fewer than two such points exist.

The area grows with the width of the error range covered, so it only compares methods
that span a similar range; [`best_by_tag`](@ref) normalizes by that width instead.
"""
function wp_area(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    pts = _wp_points(wp; error_estimate)
    length(pts) < 2 && return Inf
    return _trapezoid(pts)
end

# Public `:area` rank key: most usable tolerance points first, then lowest mean log10 time
# across the error range covered. Ranking on the mean rather than the raw area keeps methods
# that reach a wider range of accuracies from being penalized for it.
function _wp_rank(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    pts = _wp_points(wp; error_estimate)
    length(pts) < 2 && return (-length(pts), Inf)
    span = pts[end][1] - pts[1][1]
    span == 0 && return (-length(pts), mean(p[2] for p in pts))
    return (-length(pts), _trapezoid(pts) / span)
end

# Report comparison rank key: separates degenerate (0 valid points), single-point (1 valid
# point), and multi-point curves. Among multi-point curves, penalizes missing tolerances
# smoothly using `length(wp.times)` (not `wp.N`, which counts setups for stochastic/ensemble
# benchmarks) so one failed loose tolerance does not let a much slower solver win.
function _wp_report_rank(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    pts = _wp_points(wp; error_estimate)
    npts = length(pts)
    npts == 0 && return (2, Inf)
    npts == 1 && return (1, pts[1][2])
    span = pts[end][1] - pts[1][1]
    mean_log_time = span == 0 ? mean(p[2] for p in pts) : _trapezoid(pts) / span
    attempted = max(length(wp.times), npts, 1)
    missing_frac = (attempted - npts) / attempted
    return (0, mean_log_time + 0.5 * missing_frac)
end

function _has_usable_point(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    metric = something(error_estimate, Symbol(wp.error_estimate))
    metric in propertynames(wp.errors) || throw(
        ArgumentError(
            "Error estimate :$metric is not available in WorkPrecision $(wp.name); " *
                "available estimates: $(propertynames(wp.errors))"
        )
    )
    errs = getproperty(wp.errors, metric)
    n = min(length(errs), length(wp.times))
    return any(i -> isfinite(errs[i]) && isfinite(wp.times[i]) && wp.times[i] > 0, 1:n)
end

function _best_indices(
        wp_set::WorkPrecisionSet, tag::Symbol, n::Int, metric::Symbol;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    metric === :area ||
        throw(ArgumentError("Unknown metric: $metric. Supported metrics: :area"))
    candidates = findall(wp -> tag in wp.tags && _has_usable_point(wp; error_estimate), wp_set.wps)
    isempty(candidates) && return candidates
    perm = sortperm([_wp_rank(wp_set.wps[i]; error_estimate) for i in candidates])
    return candidates[perm[1:min(n, length(perm))]]
end

"""
    best_by_tag(wp_set::WorkPrecisionSet, tag::Symbol; n = 1, metric = :area,
        error_estimate = nothing) -> WorkPrecisionSet

Return the `n` best-performing entries of `wp_set` tagged `tag`. With `metric = :area`
(the only metric currently supported) entries are ranked first by how many tolerances
produced a usable measurement — so a method that fails at tight tolerances does not win
on the few points it survived — and then by their mean log₁₀ solve time over the
log₁₀ error range they cover, i.e. [`wp_area`](@ref) normalized by that range. Pass
`error_estimate` (for example `:L2` on a multi-error set) to rank and plot against that
metric instead of the set default.
"""
function best_by_tag(
        wp_set::WorkPrecisionSet, tag::Symbol; n::Int = 1, metric::Symbol = :area,
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    return _subset_wps(
        wp_set, _best_indices(wp_set, tag, n, metric; error_estimate); error_estimate
    )
end

"""
    best_of_families(wp_set::WorkPrecisionSet, family_tags; n = 1, metric = :area,
        error_estimate = nothing) -> WorkPrecisionSet

Combine the `n` best entries of each family in `family_tags` (see
[`best_by_tag`](@ref)) into one `WorkPrecisionSet` for a cross-family comparison. An
entry belonging to several families is included once. Throws an `ArgumentError` when no
entry carries any of `family_tags`. Pass `error_estimate` to rank and plot against a
specific metric in [`available_errors`](@ref).
"""
function best_of_families(
        wp_set::WorkPrecisionSet, family_tags; n::Int = 1, metric::Symbol = :area,
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    indices = _best_family_indices(wp_set, family_tags, n, metric; error_estimate)
    isempty(indices) &&
        throw(ArgumentError("No entries found for any of the family tags $family_tags"))
    return _subset_wps(wp_set, indices; error_estimate)
end

function _best_family_indices(
        wp_set::WorkPrecisionSet, family_tags, n, metric;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    indices = Int[]
    for tag in family_tags
        append!(indices, _best_indices(wp_set, tag, n, metric; error_estimate))
    end
    return sort!(unique!(indices))
end

function _valid_nonnegative_count(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    metric = something(error_estimate, Symbol(wp.error_estimate))
    metric in propertynames(wp.errors) || throw(
        ArgumentError(
            "Error estimate :$metric is not available in WorkPrecision $(wp.name); " *
                "available estimates: $(propertynames(wp.errors))"
        )
    )
    errs = getproperty(wp.errors, metric)
    n = min(length(errs), length(wp.times), length(wp.abstols), length(wp.reltols))
    count = 0
    for j in 1:n
        e = Float64(errs[j])
        t = Float64(wp.times[j])
        if isfinite(e) && e >= 0 && isfinite(t) && t > 0
            count += 1
        end
    end
    return count
end

function _pareto_eligibility_tier(wp::WorkPrecision; error_estimate::Union{Nothing, Symbol} = nothing)
    n = _valid_nonnegative_count(wp; error_estimate)
    return n >= 2 ? 0 : (n == 1 ? 1 : 2)
end

function _best_report_indices(
        wp_set::WorkPrecisionSet, tag::Symbol, n::Int;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    candidates = findall(wp -> tag in wp.tags && _has_usable_point(wp; error_estimate), wp_set.wps)
    isempty(candidates) && return candidates
    perm = sortperm([_wp_report_rank(wp_set.wps[i]; error_estimate) for i in candidates])
    return candidates[perm[1:min(n, length(perm))]]
end

function _best_report_family_indices(
        wp_set::WorkPrecisionSet, family_tags, n::Int;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    indices = Int[]
    for tag in family_tags
        append!(indices, _best_report_indices(wp_set, tag, n; error_estimate))
    end
    return sort!(unique!(indices))
end

function _best_report_pareto_indices(
        wp_set::WorkPrecisionSet, tag::Symbol, n::Int;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    candidates = findall(wp -> tag in wp.tags && _has_usable_point(wp; error_estimate), wp_set.wps)
    isempty(candidates) && return candidates
    tiers = [_pareto_eligibility_tier(wp_set.wps[i]; error_estimate) for i in candidates]
    multi_local = findall(==(0), tiers)
    seen = Dict{Int, Set{Tuple{Float64, Float64}}}()
    if !isempty(multi_local)
        multi_sub = _subset_wps(wp_set, candidates[multi_local]; error_estimate)
        for pt in pareto_frontier(multi_sub; error_estimate, rtol = 0.0)
            key = multi_local[pt.index]
            push!(get!(seen, key, Set{Tuple{Float64, Float64}}()), (pt.error, pt.time))
        end
    end
    ranks = [_wp_report_rank(wp_set.wps[i]; error_estimate) for i in candidates]
    keys_for_sort = [
        (tiers[idx], -(haskey(seen, idx) ? length(seen[idx]) : 0), ranks[idx][2], idx)
            for idx in eachindex(candidates)
    ]
    perm = sortperm(keys_for_sort)
    return candidates[perm[1:min(n, length(perm))]]
end

function _best_report_pareto_family_indices(
        wp_set::WorkPrecisionSet, family_tags, n::Int;
        error_estimate::Union{Nothing, Symbol} = nothing
    )
    indices = Int[]
    for tag in family_tags
        append!(indices, _best_report_pareto_indices(wp_set, tag, n; error_estimate))
    end
    return sort!(unique!(indices))
end

## AutoDiff comparison helpers

# Short name of an AD backend, e.g. AutoForwardDiff() -> "ForwardDiff".
function ad_backend_name(backend)
    name = string(nameof(typeof(backend)))
    return startswith(name, "Auto") ? name[5:end] : name
end

"""
    with_autodiff_variants(setups; ad_backends, tag_prefix = :autodiff)
        -> Vector{Dict{Symbol, Any}}

Expand `setups` with one copy per entry of `ad_backends`, each copy replacing `:alg`
with the same algorithm rebuilt for that backend. Setups whose algorithm takes no
`autodiff` argument (explicit Runge-Kutta methods, say) are passed through unexpanded.

The originals are kept and tagged `\$(tag_prefix)_default`; each variant is tagged with
the lowercased backend name, e.g. `:autodiff_forwarddiff` for `AutoForwardDiff()`, and
named after its backend so the legends stay readable. Existing tags are preserved and
the input setups are not mutated, so the result plots as an AD comparison via
`plot(wp_set, tags = [:autodiff_forwarddiff])`.
"""
function with_autodiff_variants(setups; ad_backends, tag_prefix::Symbol = :autodiff)
    result = Vector{Dict{Symbol, Any}}()
    for setup in setups
        original = Dict{Symbol, Any}(setup)
        original[:tags] = [_setup_tags(setup); Symbol(tag_prefix, :_default)]
        push!(result, original)

        hasfield(typeof(setup[:alg]), :autodiff) || continue
        for backend in ad_backends
            variant = Dict{Symbol, Any}(setup)
            variant[:alg] = remake(setup[:alg]; autodiff = backend)
            variant[:name] = "$(_setup_name(setup)) ($(ad_backend_name(backend)))"
            variant[:tags] = [
                _setup_tags(setup);
                Symbol(tag_prefix, :_, lowercase(ad_backend_name(backend)))
            ]
            push!(result, variant)
        end
    end
    return result
end

Base.length(wp::WorkPrecision) = wp.N
Base.size(wp::WorkPrecision) = length(wp)
Base.getindex(wp::WorkPrecision, i::Int) = wp.times[i]
Base.getindex(wp::WorkPrecision, ::Colon) = wp.times
Base.firstindex(wp::WorkPrecision) = 1
Base.lastindex(wp::WorkPrecision) = lastindex(wp.times)

function Base.show(io::IO, wp::WorkPrecision)
    println(io, "Name: $(wp.name)")
    println(io, "Times: $(wp.times)")
    return println(io, "Errors: $(wp.errors)")
end

Base.length(wp_set::WorkPrecisionSet) = wp_set.N
Base.size(wp_set::WorkPrecisionSet) = length(wp_set)
Base.getindex(wp_set::WorkPrecisionSet, i::Int) = wp_set.wps[i]
Base.getindex(wp_set::WorkPrecisionSet, ::Colon) = wp_set.wps
Base.firstindex(wp_set::WorkPrecisionSet) = 1
Base.lastindex(wp_set::WorkPrecisionSet) = lastindex(wp_set.wps)

function Base.show(io::IO, wp_set::WorkPrecisionSet)
    return println(io, "WorkPrecisionSet of $(wp_set.N) wps")
end
