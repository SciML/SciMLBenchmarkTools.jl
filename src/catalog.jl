const _CATALOG_LOCK = ReentrantLock()
const _CATALOG_PROVIDERS = Dict{Symbol, Function}()

"""
    AlgorithmSpec(; id, name, factory, families = (), provider = :generic,
        domains = (), coverage = :recommended, roles = (), tags = (),
        applicable = nothing, solve_kwargs = NamedTuple(), supports_dense = false,
        supports_inplace = true, supports_static = false, supports_autodiff = false,
        supports_mass_matrix = false, supports_differential_vars_dense = false,
        unavailable_reason = nothing, extra = NamedTuple())

Specification for a benchmarkable solver configuration in an [`AlgorithmCatalog`](@ref).
Domain-specific capability flags (such as nonlinear, optimization, or linear-solver traits)
are stored in `extra`.
"""
struct AlgorithmSpec
    id::Symbol
    name::String
    factory::Any
    families::Tuple{Vararg{Symbol}}
    provider::Symbol
    domains::Tuple{Vararg{Symbol}}
    coverage::Symbol
    roles::Tuple{Vararg{Symbol}}
    tags::Tuple{Vararg{Symbol}}
    applicable::Any
    solve_kwargs::NamedTuple
    supports_dense::Bool
    supports_inplace::Bool
    supports_static::Bool
    supports_autodiff::Bool
    supports_mass_matrix::Bool
    supports_differential_vars_dense::Bool
    unavailable_reason::Union{Nothing, String}
    extra::NamedTuple
end

function AlgorithmSpec(
        id,
        name,
        factory,
        families,
        provider,
        domains,
        coverage,
        roles,
        tags,
        applicable,
        solve_kwargs,
        supports_dense,
        supports_inplace,
        supports_static,
        supports_autodiff,
        supports_mass_matrix,
        supports_differential_vars_dense,
        unavailable_reason,
    )
    return AlgorithmSpec(
        id,
        name,
        factory,
        families,
        provider,
        domains,
        coverage,
        roles,
        tags,
        applicable,
        solve_kwargs,
        supports_dense,
        supports_inplace,
        supports_static,
        supports_autodiff,
        supports_mass_matrix,
        supports_differential_vars_dense,
        unavailable_reason,
        NamedTuple(),
    )
end

function AlgorithmSpec(;
        id::Symbol,
        name::AbstractString = String(id),
        factory,
        families = (),
        provider::Symbol = :generic,
        domains = (),
        coverage::Symbol = :recommended,
        roles = (),
        tags = (),
        applicable = nothing,
        solve_kwargs::NamedTuple = NamedTuple(),
        supports_dense::Bool = false,
        supports_inplace::Bool = true,
        supports_static::Bool = false,
        supports_autodiff::Bool = false,
        supports_mass_matrix::Bool = false,
        supports_differential_vars_dense::Bool = false,
        unavailable_reason::Union{Nothing, AbstractString} = nothing,
        extra::NamedTuple = NamedTuple(),
    )
    coverage in (:core, :recommended, :comprehensive) || throw(
        ArgumentError("Unknown coverage level :$coverage; expected :core, :recommended, or :comprehensive")
    )
    reason = unavailable_reason === nothing ? nothing : String(unavailable_reason)
    return AlgorithmSpec(
        id,
        String(name),
        factory,
        Tuple{Vararg{Symbol}}(families),
        provider,
        Tuple{Vararg{Symbol}}(domains),
        coverage,
        Tuple{Vararg{Symbol}}(roles),
        Tuple{Vararg{Symbol}}(tags),
        applicable,
        solve_kwargs,
        supports_dense,
        supports_inplace,
        supports_static,
        supports_autodiff,
        supports_mass_matrix,
        supports_differential_vars_dense,
        reason,
        extra,
    )
end

function Base.show(io::IO, spec::AlgorithmSpec)
    return print(
        io, "AlgorithmSpec(:", spec.id, ", name=\"", spec.name,
        "\", provider=:", spec.provider, ", coverage=:", spec.coverage, ")"
    )
end

"""
    CandidateDisposition(spec_id, name, provider, included, reason)

Record whether a catalog candidate was included in a [`BenchmarkPlan`](@ref) or skipped,
along with the human-readable reason.
"""
struct CandidateDisposition
    spec_id::Symbol
    name::String
    provider::Symbol
    included::Bool
    reason::String
end

function Base.show(io::IO, disp::CandidateDisposition)
    state = disp.included ? "included" : "skipped"
    return print(io, "CandidateDisposition(:", disp.spec_id, ", ", state, ": ", disp.reason, ")")
end

"""
    AlgorithmCatalog(specs::Vector{AlgorithmSpec})

Collection of [`AlgorithmSpec`](@ref) entries across solver providers and domains.
"""
struct AlgorithmCatalog
    specs::Vector{AlgorithmSpec}
end

AlgorithmCatalog() = AlgorithmCatalog(AlgorithmSpec[])

function Base.show(io::IO, catalog::AlgorithmCatalog)
    return print(io, "AlgorithmCatalog(", length(catalog.specs), " specs)")
end

"""
    register_catalog_provider!(provider_id::Symbol, builder::Function)

Register an external catalog provider `builder(env::Module) -> Vector{AlgorithmSpec}` to be
included by [`default_catalog`](@ref).
"""
function register_catalog_provider!(provider_id::Symbol, builder::Function)
    lock(_CATALOG_LOCK) do
        return _CATALOG_PROVIDERS[provider_id] = builder
    end
    return provider_id
end

"""
    unregister_catalog_provider!(provider_id::Symbol)

Remove a catalog provider previously added with [`register_catalog_provider!`](@ref).
"""
function unregister_catalog_provider!(provider_id::Symbol)
    lock(_CATALOG_LOCK) do
        return delete!(_CATALOG_PROVIDERS, provider_id)
    end
    return provider_id
end

function _unwrap_unionall(T)
    u = T
    while u isa UnionAll
        u = u.body
    end
    return u
end

function _extract_spec_type(m::Method)
    sig = _unwrap_unionall(m.sig)
    sig isa DataType || return nothing
    length(sig.parameters) == 2 || return nothing
    arg = _unwrap_unionall(sig.parameters[2])
    target = if isdefined(Core, :TypeEq) && arg isa Core.TypeEq
        arg.T
    elseif arg isa DataType && arg <: Type && length(arg.parameters) == 1
        arg.parameters[1]
    else
        return nothing
    end
    T = target isa TypeVar ? target.ub : target
    (T === Any || T === Union{} || T isa Union) && return nothing
    return T
end

function _type_has_autodiff(T)
    u = _unwrap_unionall(T)
    return u isa DataType && (:autodiff in fieldnames(u))
end

const _NATIVE_NONLINEAR_PROVIDERS = Set{Symbol}(
    (:nonlinearsolve, :simplenonlinearsolve, :bracketingnonlinearsolve)
)

function _default_provider_for_type(T)
    mod_str = String(nameof(parentmodule(_unwrap_unionall(T))))
    startswith(mod_str, "NonlinearSolve") && return :nonlinearsolve
    startswith(mod_str, "OrdinaryDiffEq") && return :ordinarydiffeq
    startswith(mod_str, "StochasticDiffEq") && return :stochasticdiffeq
    return Symbol(lowercase(mod_str))
end

function _call_applicable(app, ctx, env)
    if applicable(app, ctx, env)
        return app(ctx, env)
    elseif applicable(app, ctx)
        return app(ctx)
    end
    return app()
end

function _wrap_applicable(app, mass_matrix::Union{Nothing, Bool}, inplace::Bool)
    if app === nothing && mass_matrix === true && inplace
        return nothing
    end
    return function (ctx, env)
        if mass_matrix !== true && ctx.has_mass_matrix
            reason = mass_matrix === false ?
                "Algorithm does not support mass matrices" :
                "Algorithm does not declare mass-matrix support"
            return (false, reason)
        end
        if !inplace && ctx.isinplace && !ctx.has_static_variant
            return (false, "Algorithm does not support in-place problems")
        end
        app === nothing && return true
        return _call_applicable(app, ctx, env)
    end
end

function _wrap_constructor(ctor, T, solve_kwargs::NamedTuple)
    if ctor !== nothing
        return (ctx, env) -> applicable(ctor, ctx, env) ? ctor(ctx, env) : ctor()
    end
    return (_ctx, _env) -> isempty(solve_kwargs) ? T() : T(; solve_kwargs...)
end

"""
    _spec_from_scimlbase(T, entry::SciMLBase.AbstractAlgSpec)

Extension hook converting a loaded `SciMLBase.alg_spec(T)` entry into an
[`AlgorithmSpec`](@ref). Returns `nothing` for unsupported spec subtypes.
"""
_spec_from_scimlbase(T, entry) = nothing

function _wrap_linear_applicable(app)
    app === nothing && return nothing
    return function (ctx, env)
        if applicable(app, ctx, env)
            return app(ctx, env)
        elseif applicable(app, ctx)
            return app(ctx)
        else
            return app()
        end
    end
end

function _wrap_linear_constructor(ctor, T, id::Symbol, solve_kwargs::NamedTuple)
    if ctor === nothing && id === :default_linear_solver && !hasmethod(T, Tuple{})
        return (_ctx, _env) -> nothing
    end
    return _wrap_constructor(ctor, T, solve_kwargs)
end

if isdefined(SciMLBase, :LinearAlgSpec)
    function _spec_from_scimlbase(T, entry::SciMLBase.LinearAlgSpec)
        provider = entry.provider === nothing ? _default_provider_for_type(T) : entry.provider
        solve_kwargs = entry.kwargs isa NamedTuple ? entry.kwargs : NamedTuple(entry.kwargs)
        domains = isempty(entry.domains) ? (:linear,) : entry.domains
        extra = (;
            linear_alg = true,
            dense = entry.dense,
            sparse = entry.sparse,
            iterative = entry.iterative,
            spd_only = entry.spd_only,
            rectangular = entry.rectangular,
            gpu = entry.gpu,
            distributed = entry.distributed,
        )
        return AlgorithmSpec(
            id = entry.id,
            name = entry.name,
            factory = _wrap_linear_constructor(entry.constructor, T, entry.id, solve_kwargs),
            families = entry.families,
            provider = provider,
            domains = domains,
            coverage = entry.coverage,
            roles = entry.roles,
            tags = entry.tags,
            applicable = _wrap_linear_applicable(entry.applicable),
            solve_kwargs = solve_kwargs,
            supports_dense = entry.dense,
            supports_inplace = true,
            supports_static = false,
            supports_autodiff = false,
            supports_mass_matrix = false,
            supports_differential_vars_dense = false,
            extra = extra,
        )
    end
end

const _OPT_FAMILY_ALIASES = Dict{Symbol, Symbol}(
    :first_order => :first_order_optimization,
)

_translate_opt_families(families) = Tuple(get(_OPT_FAMILY_ALIASES, f, f) for f in families)

_eval_applicable(app, ctx, env) = applicable(app, ctx, env) ? app(ctx, env) : app(ctx)

function _wrap_opt_applicable(app)
    app === nothing && return nothing
    return (ctx, env) -> _eval_applicable(app, ctx, env)
end

if isdefined(SciMLBase, :OptimizationAlgSpec)
    function _spec_from_scimlbase(T, entry::SciMLBase.OptimizationAlgSpec)
        provider = entry.provider === nothing ? _default_provider_for_type(T) : entry.provider
        alg_kwargs = entry.kwargs isa NamedTuple ? entry.kwargs : NamedTuple(entry.kwargs)
        opt_solve_kwargs = entry.solve_kwargs isa NamedTuple ? entry.solve_kwargs : NamedTuple(entry.solve_kwargs)
        return AlgorithmSpec(
            id = entry.id,
            name = entry.name,
            factory = _wrap_constructor(entry.constructor, T, alg_kwargs),
            families = _translate_opt_families(entry.families),
            provider = provider,
            domains = entry.domains,
            coverage = entry.coverage,
            roles = entry.roles,
            tags = entry.tags,
            applicable = _wrap_opt_applicable(entry.applicable),
            solve_kwargs = opt_solve_kwargs,
            supports_dense = false,
            supports_inplace = true,
            supports_static = true,
            supports_autodiff = false,
            supports_mass_matrix = false,
            supports_differential_vars_dense = false,
            extra = (;
                spec_kind = :optimization,
                global_opt = entry.global_opt,
                derivative_free = entry.derivative_free,
                stochastic = entry.stochastic,
                fixed_budget = entry.fixed_budget,
                alg_kwargs = alg_kwargs,
                opt_solve_kwargs = opt_solve_kwargs,
            ),
        )
    end
end

const _NL_FAMILY_ALIASES = Dict{Symbol, Symbol}(
    :bounded => :bounded_nonlinear,
)

_translate_nl_families(families) = Tuple(get(_NL_FAMILY_ALIASES, f, f) for f in families)

if isdefined(SciMLBase, :NonlinearAlgSpec)
    function _spec_from_scimlbase(T, entry::SciMLBase.NonlinearAlgSpec)
        provider = entry.provider === nothing ? _default_provider_for_type(T) : entry.provider
        supports_autodiff = entry.autodiff === nothing ? _type_has_autodiff(T) : entry.autodiff
        solve_kwargs = entry.kwargs isa NamedTuple ? entry.kwargs : NamedTuple(entry.kwargs)
        extra = merge(
            entry.extra,
            (
                spec_kind = :nonlinear,
                nlls = entry.nlls,
                bracketing = entry.bracketing,
                bounds = entry.bounds,
                sparse_jac = entry.sparse_jac,
                krylov = entry.krylov,
            ),
        )
        return AlgorithmSpec(
            id = entry.id,
            name = entry.name,
            factory = _wrap_constructor(entry.constructor, T, solve_kwargs),
            families = _translate_nl_families(entry.families),
            provider = provider,
            domains = entry.domains,
            coverage = entry.coverage,
            roles = entry.roles,
            tags = entry.tags,
            applicable = _wrap_applicable(entry.applicable, true, entry.inplace),
            solve_kwargs = solve_kwargs,
            supports_dense = false,
            supports_inplace = entry.inplace,
            supports_static = entry.static,
            supports_autodiff = supports_autodiff,
            supports_mass_matrix = false,
            supports_differential_vars_dense = false,
            extra = extra,
        )
    end
end

const _DIFF_VARS_INCOMPATIBLE_DENSE_MODULES = Set{Symbol}(
    (
        :OrdinaryDiffEqFunctionMap,
        :OrdinaryDiffEqHighOrderRK,
        :OrdinaryDiffEqLowOrderRK,
        :OrdinaryDiffEqRKN,
        :OrdinaryDiffEqSSPRK,
        :OrdinaryDiffEqTsit5,
        :OrdinaryDiffEqVerner,
    )
)

if isdefined(SciMLBase, :ODEAlgSpec)
    function _spec_from_scimlbase(T, entry::SciMLBase.ODEAlgSpec)
        provider = entry.provider === nothing ? _default_provider_for_type(T) : entry.provider
        supports_autodiff = entry.autodiff === nothing ? _type_has_autodiff(T) : entry.autodiff
        solve_kwargs = entry.kwargs isa NamedTuple ? entry.kwargs : NamedTuple(entry.kwargs)
        owner_mod = nameof(parentmodule(_unwrap_unionall(T)))
        supports_diff_vars_dense = (entry.mass_matrix === true) ||
            !(owner_mod in _DIFF_VARS_INCOMPATIBLE_DENSE_MODULES)
        extra = merge(entry.extra, (; spec_kind = :ode))
        return AlgorithmSpec(
            id = entry.id,
            name = entry.name,
            factory = _wrap_constructor(entry.constructor, T, solve_kwargs),
            families = entry.families,
            provider = provider,
            domains = entry.domains,
            coverage = entry.coverage,
            roles = entry.roles,
            tags = entry.tags,
            applicable = _wrap_applicable(entry.applicable, entry.mass_matrix, entry.inplace),
            solve_kwargs = solve_kwargs,
            supports_dense = entry.dense,
            supports_inplace = entry.inplace,
            supports_static = entry.static,
            supports_autodiff = supports_autodiff,
            supports_mass_matrix = (entry.mass_matrix === true),
            supports_differential_vars_dense = supports_diff_vars_dense,
            extra = extra,
        )
    end
end

if isdefined(SciMLBase, :SDEAlgSpec)
    function _spec_from_scimlbase(T, entry::SciMLBase.SDEAlgSpec)
        isempty(entry.noise_types) && return nothing
        provider = entry.provider === nothing ? _default_provider_for_type(T) : entry.provider
        supports_autodiff = entry.autodiff === nothing ? _type_has_autodiff(T) : entry.autodiff
        solve_kwargs = entry.kwargs isa NamedTuple ? entry.kwargs : NamedTuple(entry.kwargs)
        extra = merge(entry.extra, (; spec_kind = :sde, noise_types = entry.noise_types))
        return AlgorithmSpec(
            id = entry.id,
            name = entry.name,
            factory = _wrap_constructor(entry.constructor, T, solve_kwargs),
            families = entry.families,
            provider = provider,
            domains = entry.domains,
            coverage = entry.coverage,
            roles = entry.roles,
            tags = entry.tags,
            applicable = _wrap_applicable(entry.applicable, true, true),
            solve_kwargs = solve_kwargs,
            supports_dense = entry.dense,
            supports_inplace = true,
            supports_static = entry.static,
            supports_autodiff = supports_autodiff,
            supports_mass_matrix = false,
            supports_differential_vars_dense = true,
            extra = extra,
        )
    end
end

const _COVERAGE_ORDER = Dict{Symbol, Int}(:core => 1, :recommended => 2, :comprehensive => 3)

function _scimlbase_catalog_specs()
    specs = AlgorithmSpec[]
    (isdefined(SciMLBase, :alg_spec) && isdefined(SciMLBase, :AbstractAlgSpec)) || return specs
    seen_types = Set{Any}()
    seen_ids = Set{Symbol}()
    for m in methods(SciMLBase.alg_spec)
        T = _extract_spec_type(m)
        T === nothing && continue
        T in seen_types && continue
        push!(seen_types, T)
        raw = SciMLBase.alg_spec(T)
        raw === nothing && continue
        entries = raw isa SciMLBase.AbstractAlgSpec ? (raw,) : raw
        for entry in entries
            entry isa SciMLBase.AbstractAlgSpec || continue
            spec = _spec_from_scimlbase(T, entry)
            spec === nothing && continue
            spec.id in seen_ids && continue
            push!(seen_ids, spec.id)
            push!(specs, spec)
        end
    end
    sort!(specs; by = s -> (get(_COVERAGE_ORDER, s.coverage, 99), s.provider, s.id))
    return specs
end

function _external_catalog_specs(env::Module)
    return AlgorithmSpec[]
end

"""
    default_catalog(; env::Module = Main) -> AlgorithmCatalog

Construct the default [`AlgorithmCatalog`](@ref) from loaded `SciMLBase.alg_spec`
definitions and any providers registered via [`register_catalog_provider!`](@ref).
"""
function default_catalog(; env::Module = Main)
    specs = _scimlbase_catalog_specs()
    seen_ids = Set(s.id for s in specs)
    providers = lock(_CATALOG_LOCK) do
        return copy(_CATALOG_PROVIDERS)
    end
    for s in _external_catalog_specs(env)
        s.id in seen_ids && continue
        push!(seen_ids, s.id)
        push!(specs, s)
    end
    for k in sort!(collect(keys(providers)))
        for s in providers[k](env)
            s.id in seen_ids && continue
            push!(seen_ids, s.id)
            push!(specs, s)
        end
    end
    return AlgorithmCatalog(specs)
end

"""
    catalog_specs(catalog::AlgorithmCatalog; domain = nothing, coverage = :comprehensive,
        external = :available, internal_providers = nothing, noise_type = nothing)
        -> Vector{AlgorithmSpec}

Filter an [`AlgorithmCatalog`](@ref) by `domain`, `coverage` level (`:core`,
`:recommended`, or `:comprehensive`), `external` policy (`:available`, `:only`, or
`:none`), and optional `noise_type` (matched against `spec.extra.noise_types`).
"""
function catalog_specs(
        catalog::AlgorithmCatalog;
        domain::Union{Nothing, Symbol} = nothing,
        coverage::Symbol = :comprehensive,
        external::Symbol = :available,
        internal_providers = nothing,
        noise_type::Union{Nothing, Symbol} = nothing,
    )
    haskey(_COVERAGE_ORDER, coverage) || throw(
        ArgumentError("Unknown coverage level :$coverage; expected :core, :recommended, or :comprehensive")
    )
    external in (:available, :only, :none) || throw(
        ArgumentError("Unknown external policy :$external; expected :available, :only, or :none")
    )
    max_level = _COVERAGE_ORDER[coverage]
    return filter(catalog.specs) do spec
        (domain === nothing || domain in spec.domains) || return false
        (noise_type === nothing || noise_type in get(spec.extra, :noise_types, ())) || return false
        _COVERAGE_ORDER[spec.coverage] <= max_level || return false
        is_ext = if :external in spec.tags
            true
        elseif internal_providers !== nothing
            !(spec.provider in internal_providers)
        elseif get(spec.extra, :spec_kind, :generic) === :nonlinear
            !(spec.provider in _NATIVE_NONLINEAR_PROVIDERS)
        else
            false
        end
        external === :none && is_ext && return false
        external === :only && !is_ext && return false
        return true
    end
end
