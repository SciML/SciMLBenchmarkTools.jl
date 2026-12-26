"""
    BenchmarkContext

Structured summary of the problem and environment properties used by [`benchmark_plan`](@ref)
to select and configure compatible solvers.
"""
struct BenchmarkContext
    domain::Symbol
    state_dim::Int
    isinplace::Bool
    has_static_variant::Bool
    has_analytic::Bool
    has_jac::Bool
    has_mass_matrix::Bool
    mass_matrix_structure::Symbol
    mass_matrix_representation::Symbol
    has_callbacks::Bool
    jacobian_structure::Symbol
    device::Symbol
    dense_output::Bool
    accuracy_regime::Symbol
    providers::Vector{Symbol}
end

"""
    AbstractBenchmarkProfile

Supertype for declarative cross-domain benchmark profiles.
"""
abstract type AbstractBenchmarkProfile end

"""
    _profile_domain(profile::AbstractBenchmarkProfile) -> Symbol

Extension hook returning the domain symbol used for catalog filtering and
[`BenchmarkContext`](@ref) metadata. Defaults to `:generic`.
"""
_profile_domain(::AbstractBenchmarkProfile) = :generic
function _detect_providers(env::Module)
    providers = Symbol[]
    (isdefined(env, :LinearSolve) || isdefined(env, :LUFactorization)) && push!(providers, :linearsolve)
    (isdefined(env, :Krylov) || isdefined(env, :KrylovJL_GMRES)) && push!(providers, :krylov)
    (isdefined(env, :OptimizationOptimJL) || isdefined(env, :Optim)) && push!(providers, :optim)
    (isdefined(env, :OptimizationBBO) || isdefined(env, :BlackBoxOptim)) && push!(providers, :blackboxoptim)
    (isdefined(env, :OptimizationEvolutionary) || isdefined(env, :Evolutionary)) && push!(providers, :evolutionary)
    (isdefined(env, :OptimizationMetaheuristics) || isdefined(env, :Metaheuristics)) && push!(providers, :metaheuristics)
    (isdefined(env, :OptimizationNLopt) || isdefined(env, :NLopt)) && push!(providers, :nlopt)
    (isdefined(env, :OptimizationNOMAD) || isdefined(env, :NOMAD)) && push!(providers, :nomad)
    (isdefined(env, :OptimizationOptimisers) || isdefined(env, :Optimisers)) && push!(providers, :optimisers)
    isdefined(env, :OptimizationPRIMA) && push!(providers, :prima)
    isdefined(env, :OptimizationCMAEvolutionStrategy) && push!(providers, :cmaes)
    (
        isdefined(env, :NonlinearSolve) || isdefined(env, :NonlinearSolveFirstOrder) ||
            isdefined(env, :NewtonRaphson) || isdefined(env, :TrustRegion)
    ) && push!(providers, :nonlinearsolve)
    (
        isdefined(env, :SimpleNonlinearSolve) || isdefined(env, :SimpleNewtonRaphson) ||
            isdefined(env, :SimpleTrustRegion)
    ) && push!(providers, :simplenonlinearsolve)
    (
        isdefined(env, :BracketingNonlinearSolve) || isdefined(env, :Brent) ||
            isdefined(env, :Bisection)
    ) && push!(providers, :bracketingnonlinearsolve)
    (
        isdefined(env, :OrdinaryDiffEq) || isdefined(env, :OrdinaryDiffEqCore) ||
            isdefined(env, :Tsit5) || isdefined(env, :Rosenbrock23)
    ) && push!(providers, :ordinarydiffeq)
    (
        isdefined(env, :ODEInterfaceDiffEq) || isdefined(env, :dopri5) ||
            isdefined(env, :radau)
    ) && push!(providers, :odeinterface)
    (
        isdefined(env, :Sundials) || isdefined(env, :CVODE_BDF) ||
            isdefined(env, :CVODE_Adams) || isdefined(env, :IDA)
    ) && push!(providers, :sundials)
    (isdefined(env, :DASKR) || isdefined(env, :daskr)) && push!(providers, :daskr)
    (isdefined(env, :DASSL) || isdefined(env, :dassl)) && push!(providers, :dassl)
    (isdefined(env, :DelayDiffEq) || isdefined(env, :MethodOfSteps)) && push!(providers, :delaydiffeq)
    (
        isdefined(env, :StochasticDiffEq) || isdefined(env, :StochasticDiffEqCore) ||
            isdefined(env, :EM) || isdefined(env, :SRIW1) ||
            isdefined(env, :ImplicitEM) || isdefined(env, :SROCK1) || isdefined(env, :DRI1)
    ) && push!(providers, :stochasticdiffeq)
    (isdefined(env, :LSODA) || isdefined(env, :lsoda)) && push!(providers, :lsoda)
    (isdefined(env, :IRKGaussLegendre) || isdefined(env, :IRKGL16)) && push!(providers, :irkgl)
    return providers
end

"""
    benchmark_context(prob, profile::AbstractBenchmarkProfile; env = Main,
        static_prob = nothing, dense_output = false, accuracy_regime = :standard)
        -> BenchmarkContext

Inspect `prob` and `env` to construct a [`BenchmarkContext`](@ref) for `profile`.
"""
function benchmark_context(
        prob,
        profile::AbstractBenchmarkProfile;
        env::Module = Main,
        static_prob = nothing,
        dense_output::Bool = false,
        accuracy_regime::Symbol = (hasproperty(profile, :accuracies) && !isempty(profile.accuracies)) ? first(profile.accuracies) : :standard,
    )
    f = hasproperty(prob, :f) ? prob.f : nothing
    state_dim = if hasproperty(prob, :u0) && prob.u0 !== nothing
        length(prob.u0)
    elseif prob isa SciMLBase.AbstractIntervalNonlinearProblem
        1
    else
        0
    end
    iip = f !== nothing ? SciMLBase.isinplace(prob) : false
    analytic = f !== nothing && hasproperty(f, :analytic) && SciMLBase.has_analytic(f)
    has_jac = f !== nothing && hasproperty(f, :jac) && f.jac !== nothing
    has_cb = hasproperty(prob, :kwargs) && haskey(prob.kwargs, :callback)
    jac_struct = if f !== nothing && hasproperty(f, :jac_prototype) && f.jac_prototype !== nothing
        nameof(typeof(f.jac_prototype)) == :SparseMatrixCSC ? :sparse : :structured
    else
        :dense
    end
    return BenchmarkContext(
        _profile_domain(profile),
        state_dim,
        iip,
        static_prob !== nothing,
        analytic,
        has_jac,
        false,
        :none,
        :uniform_scaling,
        has_cb,
        jac_struct,
        :cpu,
        dense_output,
        accuracy_regime,
        _detect_providers(env),
    )
end

"""
    LaneSpec

Concrete execution specification for one work-precision lane inside a [`BenchmarkPlan`](@ref).
"""
struct LaneSpec
    name::Symbol
    setups::Vector{Dict{Symbol, Any}}
    spec_ids::Vector{Symbol}
    abstols::Vector{Float64}
    reltols::Vector{Float64}
    error_estimates::Vector{Symbol}
    default_error_estimate::Symbol
    solve_kwargs::NamedTuple
    reference::Any
end

function Base.show(io::IO, lane::LaneSpec)
    return print(
        io, "LaneSpec(:", lane.name, ", setups=", length(lane.setups),
        ", errors=", lane.error_estimates, ", default=:", lane.default_error_estimate, ")"
    )
end

"""
    PlotSpec

One deterministic view entry in a [`PlotPlan`](@ref).
"""
struct PlotSpec
    id::String
    title::String
    lane::Symbol
    kind::Symbol
    error_estimate::Symbol
    family::Union{Nothing, Symbol}
    tags::Union{Nothing, Vector{Symbol}}
    reference_tags::Union{Nothing, Vector{Symbol}}
    best_n::Int
end

"""
    PlotPlan(specs::Vector{PlotSpec})

Deterministic, inspectable sequence of views built by [`benchmark_plan`](@ref) and
executed by [`autoplot`](@ref) / [`plot_views`](@ref).
"""
struct PlotPlan
    specs::Vector{PlotSpec}
end

function Base.show(io::IO, plan::PlotPlan)
    return print(io, "PlotPlan(", length(plan.specs), " views)")
end

"""
    BenchmarkPlan

Fully expanded, inspectable benchmark execution plan produced by [`benchmark_plan`](@ref).
Inspect `plan` (or `show(plan)`) before running [`execute_plan`](@ref) to review all
lanes, included/skipped configurations, budgets, and plot views.

The `fingerprint` field is a SHA-256 digest covering the problem name, profile metadata
(including the shape and values of `expected_value` on SDE profiles), problem context
(`state_dim`, `isinplace`, `has_static_variant`), execution `budget` (`numruns`, `maxiters`,
`timeout`), lane names, tolerances and error estimates, and each setup's ID, name, and tags.
Algorithm objects and solver keyword values are omitted.
"""
struct BenchmarkPlan
    problem_name::String
    prob::Any
    profile::AbstractBenchmarkProfile
    context::BenchmarkContext
    lanes::Vector{LaneSpec}
    dispositions::Vector{CandidateDisposition}
    skipped::Vector{CandidateDisposition}
    plot_plan::PlotPlan
    budget::NamedTuple
    fingerprint::String
end

function Base.show(io::IO, plan::BenchmarkPlan)
    println(
        io, "BenchmarkPlan(\"", plan.problem_name, "\", profile=", typeof(plan.profile),
        ", lanes=", length(plan.lanes), ", included=", count(d -> d.included, plan.dispositions),
        ", skipped=", length(plan.skipped), ", views=", length(plan.plot_plan.specs),
        ", fingerprint=", plan.fingerprint[1:min(12, end)], "...)"
    )
    for lane in plan.lanes
        println(io, "  lane :", lane.name, " — ", length(lane.setups), " setups, errors=", lane.error_estimates)
    end
    if !isempty(plan.skipped)
        println(io, "  skipped (", length(plan.skipped), "):")
        for disp in plan.skipped[1:min(8, end)]
            println(io, "    - ", disp.spec_id, ": ", disp.reason)
        end
        length(plan.skipped) > 8 && println(io, "    ... and ", length(plan.skipped) - 8, " more")
    end
    return nothing
end

function _evaluate_spec(spec::AlgorithmSpec, ctx::BenchmarkContext, env::Module, exclude_set::Set{Symbol})
    spec.id in exclude_set && return (false, "excluded by profile/caller")
    spec.unavailable_reason !== nothing && return (false, spec.unavailable_reason)
    if spec.applicable !== nothing
        res = spec.applicable(ctx, env)
        if res isa Tuple
            res[1] || return (false, String(res[2]))
        elseif res isa Bool
            res || return (false, "inapplicable to benchmark context")
        end
    end
    return (true, "included")
end

function _spec_to_setup(
        spec::AlgorithmSpec, ctx::BenchmarkContext, env::Module,
        profile::AbstractBenchmarkProfile;
        prob_choice::Union{Nothing, Int} = nothing,
        name_suffix::String = "",
        extra_tags::Vector{Symbol} = Symbol[],
    )
    alg = spec.factory(ctx, env)
    tags = Symbol[]
    append!(tags, spec.families)
    push!(tags, spec.provider)
    append!(tags, spec.domains)
    append!(tags, spec.roles)
    if hasproperty(profile, :reference_ids) && spec.id in profile.reference_ids && :reference ∉ tags
        push!(tags, :reference)
    end
    append!(tags, spec.tags)
    append!(tags, extra_tags)
    if name_suffix == "Static"
        filter!(t -> t !== :reference, tags)
    end
    unique!(tags)
    entry = Dict{Symbol, Any}(
        :alg => alg,
        :tags => tags,
        :spec_id => spec.id,
        :name => isempty(name_suffix) ? spec.name : "$(spec.name) $name_suffix",
    )
    prob_choice !== nothing && (entry[:prob_choice] = prob_choice)
    for (k, v) in pairs(spec.solve_kwargs)
        entry[k] = v
    end
    return entry
end

const _LANE_LABELS = Dict{Symbol, String}(
    :endpoint => "Endpoint",
    :dense_output => "Dense Output",
    :autodiff_variants => "AutoDiff Variants",
    :factorize => "Factorize",
    :resolve => "Cached Re-solve",
    :optimization => "Optimization",
    :strong => "Strong Error",
    :weak => "Weak Error",
)

const _FAMILY_LABELS = Dict{Symbol, String}(
    :adams => "Adams",
    :augmented_lagrangian => "Augmented Lagrangian",
    :bdf => "BDF",
    :bounded_nonlinear => "Bounded Nonlinear",
    :bracketing => "Bracketing",
    :cholesky => "Cholesky",
    :conjugate_gradient => "Conjugate Gradient",
    :direct_search => "Direct Search",
    :euler_maruyama => "Euler-Maruyama",
    :evolutionary => "Evolutionary",
    :explicit_rk => "Explicit RK",
    :exponential => "Exponential",
    :extrapolation => "Extrapolation",
    :firk => "FIRK",
    :first_order_optimization => "First-Order Optimization",
    :fixed_point => "Fixed Point",
    :global_search => "Global Search",
    :gpu_offload => "GPU Offload",
    :higher_order => "Higher Order",
    :implicit_rk => "Implicit RK",
    :implicit_sde => "Implicit SDE",
    :interior_point => "Interior Point",
    :krylov => "Krylov",
    :least_norm => "Least Norm",
    :least_squares => "Least Squares",
    :lu => "LU",
    :metaheuristic => "Metaheuristic",
    :milstein => "Milstein",
    :multistep => "Multistep",
    :newton => "Newton",
    :polyalgorithm => "Polyalgorithm",
    :pseudo_transient => "Pseudo-Transient",
    :qr => "QR",
    :quasi_newton => "Quasi-Newton",
    :random_search => "Random Search",
    :rosenbrock => "Rosenbrock",
    :sdc => "SDC",
    :sdirk => "SDIRK",
    :secant => "Secant",
    :simplex => "Simplex",
    :sparse_cholesky => "Sparse Cholesky",
    :sparse_lu => "Sparse LU",
    :sparse_qr => "Sparse QR",
    :spectral => "Spectral",
    :sqp => "SQP",
    :sra => "SRA",
    :sri => "SRI",
    :srock => "SROCK",
    :ssprk => "SSPRK",
    :stabilized_rk => "Stabilized RK",
    :stochastic_approximation => "Stochastic Approximation",
    :svd => "SVD",
    :swarm => "Swarm",
    :symmetric => "Symmetric",
    :symplectic => "Symplectic",
    :trust_region => "Trust Region",
    :weak_srk => "Weak SRK",
)

_lane_label(lane::Symbol) = _lane_label(Val(lane))
_lane_label(::Val{lane}) where {lane} = get(_LANE_LABELS, lane, titlecase(replace(string(lane), "_" => " ")))
_family_label(fam::Symbol) = _family_label(Val(fam))
_family_label(::Val{fam}) where {fam} = get(_FAMILY_LABELS, fam, titlecase(replace(string(fam), "_" => " ")))

function _build_plot_plan(
        lanes::Vector{LaneSpec};
        best_n::Int = 1,
        include_all::Bool = false,
        all_error_estimates::Bool = false,
        best_ranking::Symbol = :time,
    )
    best_ranking in (:time, :pareto) || throw(
        ArgumentError("Unknown best_ranking :$best_ranking; expected :time or :pareto")
    )
    best_kind = best_ranking === :pareto ? :best_of_families_pareto : :best_of_families
    specs = PlotSpec[]
    for lane in lanes
        has_ref = any(s -> :reference in get(s, :tags, Symbol[]) && :static ∉ get(s, :tags, Symbol[]), lane.setups)
        overlay_ref_tags = has_ref ? [:reference, :pareto_reference] : [:pareto_reference]
        all_ref_tags = has_ref ? [:reference] : nothing
        has_ext = any(s -> :external in get(s, :tags, Symbol[]) && :tuning ∉ get(s, :tags, Symbol[]), lane.setups)
        has_static = any(s -> :static in get(s, :tags, Symbol[]), lane.setups)
        fams = Symbol[]
        fam_counts = Dict{Symbol, Int}()
        tuning_fams = Symbol[]
        for s in lane.setups
            stags = get(s, :tags, Symbol[])
            all_tags = _combined_tags(s[:alg], stags, get(s, :auto_tags, true))
            if :tuning in stags
                for t in all_tags
                    tag_kind(t) === :family && t ∉ tuning_fams && push!(tuning_fams, t)
                end
                continue
            end
            :static in stags && continue
            seen_in_setup = Set{Symbol}()
            for t in all_tags
                if tag_kind(t) === :family
                    t ∉ fams && push!(fams, t)
                    if t ∉ seen_in_setup
                        push!(seen_in_setup, t)
                        fam_counts[t] = get(fam_counts, t, 0) + 1
                    end
                end
            end
        end
        sort!(fams)
        sort!(tuning_fams)
        multi_fams = [fam for fam in fams if get(fam_counts, fam, 0) > 1]
        is_direct_only_linear = (lane.name === :factorize || lane.name === :resolve) &&
            !any(s -> :iterative in get(s, :tags, Symbol[]), lane.setups)
        emit_best = length(fams) > 1
        emitted_fams = if is_direct_only_linear
            multi_fams
        elseif length(fams) == 1
            fams
        else
            multi_fams
        end
        emit_direct_all = is_direct_only_linear && !include_all &&
            length(fams) > 1 && length(multi_fams) <= 1 && !isempty(lane.setups)

        errs = all_error_estimates ? lane.error_estimates : [lane.default_error_estimate]
        lane_lbl = _lane_label(lane.name)
        for err in errs
            before_count = length(specs)
            suffix = length(errs) > 1 ? "_$(err)" : ""
            lane_tag = length(lanes) > 1 ? "$(lane.name)_" : ""
            if include_all || emit_direct_all
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)all$(suffix)",
                        "$(lane_lbl): All Methods ($(err))",
                        lane.name, :all, err, nothing, nothing, all_ref_tags, best_n,
                    ),
                )
            end
            if emit_best
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)best_of_families$(suffix)",
                        "$(lane_lbl): Best of Families ($(err))",
                        lane.name, best_kind, err, nothing, nothing, nothing, best_n,
                    ),
                )
            end
            for fam in emitted_fams
                fam_lbl = _family_label(fam)
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)family_$(fam)$(suffix)",
                        "$(lane_lbl): $(fam_lbl) ($(err))",
                        lane.name, :family, err, fam, [fam], overlay_ref_tags, best_n,
                    ),
                )
            end
            if has_ext
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)external_baselines$(suffix)",
                        "$(lane_lbl): Cross-Package Comparison ($(err))",
                        lane.name, :tags, err, nothing, [:external], overlay_ref_tags, best_n,
                    ),
                )
            end
            if has_static
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)static_comparison$(suffix)",
                        "$(lane_lbl): Static vs Mutable ($(err))",
                        lane.name, :static_comparison, err, nothing, nothing, nothing, best_n,
                    ),
                )
            end
            for fam in tuning_fams
                fam_lbl = _family_label(fam)
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)tuning_$(fam)$(suffix)",
                        "$(lane_lbl): $(fam_lbl) Tuning ($(err))",
                        lane.name, :tuning, err, fam, nothing, overlay_ref_tags, best_n,
                    ),
                )
            end
            if length(specs) == before_count && !isempty(lane.setups)
                push!(
                    specs,
                    PlotSpec(
                        "$(lane_tag)all$(suffix)",
                        "$(lane_lbl): All Methods ($(err))",
                        lane.name, :all, err, nothing, nothing, all_ref_tags, best_n,
                    ),
                )
            end
        end
    end
    return PlotPlan(specs)
end

function _plan_fingerprint(
        problem_name::String,
        profile::AbstractBenchmarkProfile,
        ctx::BenchmarkContext,
        lanes::Vector{LaneSpec},
        budget::NamedTuple;
        extra_meta::AbstractString = "",
    )
    io = IOBuffer()
    println(io, "problem=", problem_name)
    println(io, "profile=", nameof(typeof(profile)), "|coverage=", profile.coverage, "|external=", profile.external)
    isempty(extra_meta) || println(io, "extra=", extra_meta)
    println(io, "dim=", ctx.state_dim, "|iip=", ctx.isinplace, "|static=", ctx.has_static_variant)
    println(io, "budget=numruns=", budget.numruns, "|maxiters=", budget.maxiters, "|timeout=", budget.timeout)
    for lane in lanes
        println(io, "lane=", lane.name, "|abstols=", lane.abstols, "|reltols=", lane.reltols, "|errs=", lane.error_estimates)
        for (s, sid) in zip(lane.setups, lane.spec_ids)
            println(io, "  spec=", sid, "|name=", get(s, :name, ""), "|tags=", get(s, :tags, Symbol[]))
        end
    end
    return bytes2hex(sha256(take!(io)))
end

"""
    benchmark_plan(prob, profile::AbstractBenchmarkProfile; kwargs...) -> BenchmarkPlan

Expand `profile` and `prob` into a deterministic, inspectable [`BenchmarkPlan`](@ref)
without executing any solves. Domain packages and profile modules specialize
`benchmark_plan` for concrete [`AbstractBenchmarkProfile`](@ref) subtypes.

For [`NonlinearRootfind`](@ref), [`NonlinearLeastSquares`](@ref), and
[`IntervalNonlinear`](@ref) profiles, omitting `reference` measures errors from `sol.resid`,
while passing `reference` measures errors from the state difference (`sol .- reference`).
The plan fingerprint encodes this error source per setup so residual-norm and state-error
reports are rejected by default in [`diff_reports`](@ref). For vector-state problems paired
with `static_prob`, a numeric state vector is broadcast as one shared reference across both
variants; pass a nested collection of states or solutions for per-problem references.
"""
function benchmark_plan(prob, profile::AbstractBenchmarkProfile; kwargs...)
    throw(ArgumentError("No benchmark_plan method implemented for profile type $(typeof(profile))"))
end
