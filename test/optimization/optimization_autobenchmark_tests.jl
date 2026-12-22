using SciMLBenchmarkTools
using SciMLBase
using ADTypes
using Plots
using Test

ENV["GKSwstype"] = "100"

struct _MockGenericProfile <: AbstractBenchmarkProfile end

# --- Mock Optimization algorithms & specs (run without Optimization.jl installed) ---

struct _MockLocalGradAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalHessAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalDFAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalBoundedOnlyAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalNoBoundsAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalConsAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalFailAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalMaxItersAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalNaNObjAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockLocalKwargAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockGlobalAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockGlobalBoundedAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockGlobalFailAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockCrossDomainOptAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockFakeAD <: ADTypes.AbstractADType end

SciMLBase.allowsbounds(::_MockLocalGradAlg) = true
SciMLBase.requiresgradient(::_MockLocalGradAlg) = true
SciMLBase.allowsbounds(::_MockLocalHessAlg) = true
SciMLBase.requiresgradient(::_MockLocalHessAlg) = true
SciMLBase.requireshessian(::_MockLocalHessAlg) = true
SciMLBase.allowsbounds(::_MockLocalDFAlg) = true
SciMLBase.allowsbounds(::_MockLocalBoundedOnlyAlg) = true
SciMLBase.requiresbounds(::_MockLocalBoundedOnlyAlg) = true
SciMLBase.allowsbounds(::_MockLocalNoBoundsAlg) = false
SciMLBase.allowsbounds(::_MockLocalConsAlg) = true
SciMLBase.allowsconstraints(::_MockLocalConsAlg) = true
SciMLBase.requiresgradient(::_MockLocalConsAlg) = true
SciMLBase.allowsbounds(::_MockLocalFailAlg) = true
SciMLBase.allowsbounds(::_MockLocalMaxItersAlg) = true
SciMLBase.allowsbounds(::_MockLocalNaNObjAlg) = true
SciMLBase.allowsbounds(::_MockLocalKwargAlg) = true
SciMLBase.allowsbounds(::_MockGlobalAlg) = true
SciMLBase.allowsbounds(::_MockGlobalBoundedAlg) = true
SciMLBase.requiresbounds(::_MockGlobalBoundedAlg) = true
SciMLBase.allowsbounds(::_MockGlobalFailAlg) = true
SciMLBase.allowsbounds(::_MockCrossDomainOptAlg) = true

const _OPT_KWARG_SEEN = Ref{Any}(nothing)

SciMLBase.alg_spec(::Type{<:_MockLocalGradAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_local_grad,
    name = "MockLocalGrad",
    provider = :mock_opt,
    families = (:quasi_newton,),
    coverage = :core,
    roles = (:reference,),
)
SciMLBase.alg_spec(::Type{<:_MockLocalHessAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_local_hess,
    name = "MockLocalHess",
    provider = :mock_opt,
    families = (:newton,),
    coverage = :recommended,
)
SciMLBase.alg_spec(::Type{<:_MockLocalDFAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_local_df,
    name = "MockLocalDF",
    provider = :mock_opt,
    families = (:simplex,),
    coverage = :core,
    derivative_free = true,
)
SciMLBase.alg_spec(::Type{<:_MockLocalBoundedOnlyAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_bounded_only,
    name = "MockBoundedOnly",
    provider = :mock_opt,
    families = (:trust_region,),
    coverage = :recommended,
)
SciMLBase.alg_spec(::Type{<:_MockLocalNoBoundsAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_no_bounds,
    name = "MockNoBounds",
    provider = :mock_opt,
    families = (:conjugate_gradient,),
    coverage = :recommended,
)
SciMLBase.alg_spec(::Type{<:_MockLocalConsAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_cons,
    name = "MockCons",
    provider = :mock_opt,
    families = (:interior_point,),
    coverage = :recommended,
)
SciMLBase.alg_spec(::Type{<:_MockLocalFailAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_fail,
    name = "MockFail",
    provider = :mock_opt,
    families = (:first_order,),
    coverage = :comprehensive,
)
SciMLBase.alg_spec(::Type{<:_MockLocalMaxItersAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_maxiters,
    name = "MockMaxIters",
    provider = :mock_opt,
    families = (:first_order,),
    coverage = :comprehensive,
)
SciMLBase.alg_spec(::Type{<:_MockLocalNaNObjAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_nanobj,
    name = "MockNaNObj",
    provider = :mock_opt,
    families = (:first_order,),
    coverage = :comprehensive,
)
SciMLBase.alg_spec(::Type{<:_MockLocalKwargAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_kwarg,
    name = "MockKwarg",
    provider = :mock_opt,
    families = (:quasi_newton,),
    coverage = :comprehensive,
    solve_kwargs = (; custom_opt_kw = 42),
)
SciMLBase.alg_spec(::Type{<:_MockGlobalAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_global,
    name = "MockGlobal",
    provider = :mock_opt,
    families = (:evolutionary,),
    coverage = :recommended,
    global_opt = true,
    derivative_free = true,
    stochastic = true,
    fixed_budget = true,
)
SciMLBase.alg_spec(::Type{<:_MockGlobalBoundedAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_global_bounded,
    name = "MockGlobalBounded",
    provider = :mock_opt,
    families = (:metaheuristic,),
    coverage = :recommended,
    global_opt = true,
    derivative_free = true,
    stochastic = true,
    fixed_budget = true,
)
SciMLBase.alg_spec(::Type{<:_MockGlobalFailAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_global_fail,
    name = "MockGlobalFail",
    provider = :mock_opt,
    families = (:swarm,),
    coverage = :comprehensive,
    global_opt = true,
    derivative_free = true,
    stochastic = true,
    fixed_budget = true,
)
# Intentionally carries :nonstiff domain to verify ODE profiles ignore OptimizationAlgSpecs
SciMLBase.alg_spec(::Type{<:_MockCrossDomainOptAlg}) = SciMLBase.OptimizationAlgSpec(
    id = :mock_opt_misdomain,
    name = "MockCrossDomainOpt",
    provider = :mock_opt,
    families = (:quasi_newton,),
    domains = (:nonstiff, :optimization),
    coverage = :core,
)

function _mock_opt_sol(prob, alg, u, obj, retcode; fevals = 10)
    stats = SciMLBase.OptimizationStats(; iterations = 5, time = 1.0e-4, fevals = fevals)
    return SciMLBase.build_solution(SciMLBase.DefaultOptimizationCache(prob.f, prob.p), alg, u, obj; retcode, stats)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalGradAlg; abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    tol = min(Float64(abstol), Float64(reltol))
    u = [1.0, 1.0]
    obj = max(tol * 0.5, 0.0)
    return _mock_opt_sol(prob, alg, u, obj, SciMLBase.ReturnCode.Success; fevals = round(Int, -10 * log10(max(tol, 1.0e-12))))
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalHessAlg; abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    tol = min(Float64(abstol), Float64(reltol))
    return _mock_opt_sol(prob, alg, [1.0, 1.0], tol * 0.25, SciMLBase.ReturnCode.Success; fevals = 8)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalDFAlg; abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    tol = min(Float64(abstol), Float64(reltol))
    return _mock_opt_sol(prob, alg, [1.0, 1.0], tol * 2.0, SciMLBase.ReturnCode.Success; fevals = 50)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalBoundedOnlyAlg; abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    return _mock_opt_sol(prob, alg, [1.0, 1.0], min(Float64(abstol), Float64(reltol)), SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalNoBoundsAlg; abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    return _mock_opt_sol(prob, alg, [1.0, 1.0], min(Float64(abstol), Float64(reltol)), SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalConsAlg; abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    return _mock_opt_sol(prob, alg, [0.5, 0.5], 0.25 + min(Float64(abstol), Float64(reltol)), SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalFailAlg; kwargs...)
    # Deliberately return objective = 0.0 with Failure retcode to prove failed solves never win!
    return _mock_opt_sol(prob, alg, [0.0, 0.0], 0.0, SciMLBase.ReturnCode.Failure)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalMaxItersAlg; kwargs...)
    return _mock_opt_sol(prob, alg, [0.9, 0.9], 0.05, SciMLBase.ReturnCode.MaxIters)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalNaNObjAlg; kwargs...)
    return _mock_opt_sol(prob, alg, [NaN, NaN], NaN, SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockLocalKwargAlg; custom_opt_kw = nothing, abstol = 1.0e-6, reltol = 1.0e-6, kwargs...)
    _OPT_KWARG_SEEN[] = custom_opt_kw
    return _mock_opt_sol(prob, alg, [1.0, 1.0], min(Float64(abstol), Float64(reltol)), SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockGlobalAlg; maxiters = 100, kwargs...)
    obj = 1.0 / max(Int(maxiters), 1)
    return _mock_opt_sol(prob, alg, [1.0, 1.0], obj, SciMLBase.ReturnCode.MaxIters; fevals = Int(maxiters))
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockGlobalBoundedAlg; maxiters = 100, kwargs...)
    obj = 0.5 / max(Int(maxiters), 1)
    return _mock_opt_sol(prob, alg, [1.0, 1.0], obj, SciMLBase.ReturnCode.MaxIters; fevals = Int(maxiters))
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockGlobalFailAlg; maxiters = 100, kwargs...)
    return _mock_opt_sol(prob, alg, [0.0, 0.0], 0.0, SciMLBase.ReturnCode.Failure; fevals = Int(maxiters))
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockCrossDomainOptAlg; kwargs...)
    return _mock_opt_sol(prob, alg, [1.0, 1.0], 1.0e-6, SciMLBase.ReturnCode.Success)
end

_mock_rosenbrock(x, p) = (p[1] - x[1])^2 + p[2] * (x[2] - x[1]^2)^2

@testset "Optimization tags" begin
    @test tag_kind(:quasi_newton) === :family
    @test tag_kind(:simplex) === :family
    @test tag_kind(:metaheuristic) === :family
    @test tag_kind(:swarm) === :family
    @test tag_kind(:interior_point) === :family
    @test tag_kind(:evolutionary) === :family
    @test tag_kind(:first_order) === :unknown
    @test tag_kind(:first_order_optimization) === :family
    @test tag_kind(:global_opt) === :trait
    @test tag_kind(:derivative_free) === :trait
    @test tag_kind(:stochastic) === :trait
    @test tag_kind(:fixed_budget) === :trait
    @test tag_kind(:optim) === :provider
    @test tag_kind(:blackboxoptim) === :provider
    @test tag_kind(:optimization) === :domain
    @test tag_kind(:objective_gap) === :variant
    @test tag_kind(:bounded) === :variant
end

@testset "Mock OptimizationAlgSpec discovery, filtering, and ODE isolation" begin
    cat = default_catalog(; env = @__MODULE__)
    mock_ids = Set(s.id for s in cat.specs)
    @test :mock_opt_local_grad in mock_ids
    @test :mock_opt_global in mock_ids
    @test :mock_opt_misdomain in mock_ids

    # Imported OptimizationAlgSpec entries carry spec_kind = :optimization in extra
    cross_spec = only(s for s in cat.specs if s.id === :mock_opt_misdomain)
    @test get(cross_spec.extra, :spec_kind, nothing) === :optimization
    @test !SciMLBenchmarkTools._is_optimization_spec(
        AlgorithmSpec(
            id = :mock_non_opt_spec,
            name = "MockNonOpt",
            factory = (_ctx, _env) -> :mock,
            domains = (:nonstiff,),
            coverage = :core,
            extra = (; spec_kind = :other),
        )
    )

    opt_f_noad = SciMLBase.OptimizationFunction(_mock_rosenbrock)
    opt_f_grad = SciMLBase.OptimizationFunction(_mock_rosenbrock, _MockFakeAD())
    prob_u_noad = SciMLBase.OptimizationProblem(opt_f_noad, zeros(2), [1.0, 100.0])
    prob_u = SciMLBase.OptimizationProblem(opt_f_grad, zeros(2), [1.0, 100.0])
    prob_b = SciMLBase.OptimizationProblem(opt_f_grad, zeros(2), [1.0, 100.0]; lb = [-2.0, -2.0], ub = [2.0, 2.0])
    prob_inf_b = SciMLBase.OptimizationProblem(opt_f_grad, zeros(2), [1.0, 100.0]; lb = [-Inf, -Inf], ub = [Inf, Inf])
    cons_fn(res, x, p) = (res[1] = x[1]^2 + x[2]^2; nothing)
    opt_f_cons = SciMLBase.OptimizationFunction(_mock_rosenbrock, _MockFakeAD(); cons = cons_fn)
    prob_c = SciMLBase.OptimizationProblem(opt_f_cons, [0.5, 0.5], [1.0, 100.0]; lcons = [0.5], ucons = [0.5])

    # Passing OptimizationProblem to a non-optimization profile errors cleanly
    @test_throws ArgumentError benchmark_plan(prob_u, _MockGenericProfile())

    # Unbounded with NoAD: gradient/Hessian solvers skipped, derivative-free included
    plan_noad = benchmark_plan(
        prob_u_noad,
        LocalOptimization(; coverage = :recommended, numruns = 2);
        catalog = cat,
        env = @__MODULE__,
    )
    inc_noad = Set(d.spec_id for d in plan_noad.dispositions if d.included)
    @test :mock_opt_local_df in inc_noad
    @test :mock_opt_local_grad ∉ inc_noad
    @test :mock_opt_local_hess ∉ inc_noad
    @test :mock_opt_global ∉ inc_noad
    @test :mock_opt_bounded_only ∉ inc_noad
    @test plan_noad.lanes[1].default_error_estimate === :objective

    # Unbounded with AD: gradient/Hessian/no_bounds included, bounded_only skipped
    plan_u = benchmark_plan(
        prob_u,
        LocalOptimization(; coverage = :recommended, numruns = 2, exclude = [:mock_opt_misdomain]);
        catalog = cat,
        env = @__MODULE__,
    )
    inc_u = Set(d.spec_id for d in plan_u.dispositions if d.included)
    @test :mock_opt_local_grad in inc_u
    @test :mock_opt_local_hess in inc_u
    @test :mock_opt_no_bounds in inc_u
    @test :mock_opt_bounded_only ∉ inc_u
    @test :mock_opt_global ∉ inc_u

    # Infinite bounds count as unbounded
    plan_inf_b = benchmark_plan(
        prob_inf_b,
        LocalOptimization(; coverage = :recommended, numruns = 2);
        catalog = cat,
        env = @__MODULE__,
    )
    inc_inf_b = Set(d.spec_id for d in plan_inf_b.dispositions if d.included)
    @test :mock_opt_bounded_only ∉ inc_inf_b
    @test :mock_opt_no_bounds in inc_inf_b

    # Finite box bounds: bounded_only included, no_bounds skipped
    plan_b = benchmark_plan(
        prob_b,
        LocalOptimization(; coverage = :recommended, numruns = 2);
        catalog = cat,
        env = @__MODULE__,
    )
    inc_b = Set(d.spec_id for d in plan_b.dispositions if d.included)
    @test :mock_opt_bounded_only in inc_b
    @test :mock_opt_no_bounds ∉ inc_b

    # Nonlinear constraints: only allowsconstraints solvers included
    plan_c = benchmark_plan(
        prob_c,
        LocalOptimization(; coverage = :recommended, numruns = 2);
        catalog = cat,
        env = @__MODULE__,
    )
    inc_c = Set(d.spec_id for d in plan_c.dispositions if d.included)
    @test inc_c == Set([:mock_opt_cons])

    # LocalOptimization include_derivative_free = false & include_global = true
    plan_flags = benchmark_plan(
        prob_b,
        LocalOptimization(;
            coverage = :recommended,
            include_derivative_free = false,
            include_global = true,
            include_stochastic = true,
            include_fixed_budget = true,
            numruns = 2,
        );
        catalog = cat,
        env = @__MODULE__,
    )
    inc_flags = Set(d.spec_id for d in plan_flags.dispositions if d.included)
    @test :mock_opt_local_df ∉ inc_flags
    @test :mock_opt_global ∉ inc_flags # also marked derivative_free=true
    @test :mock_opt_local_grad in inc_flags

    # GlobalOptimization filtering
    plan_g_u = benchmark_plan(
        prob_u,
        GlobalOptimization(; coverage = :recommended, budgets = [20, 50], numruns = 2, opt_value = 0.0);
        catalog = cat,
        env = @__MODULE__,
    )
    inc_g_u = Set(d.spec_id for d in plan_g_u.dispositions if d.included)
    @test :mock_opt_global in inc_g_u
    @test :mock_opt_global_bounded ∉ inc_g_u
    @test :mock_opt_local_grad ∉ inc_g_u
    @test plan_g_u.lanes[1].default_error_estimate === :objective_gap
    @test plan_g_u.lanes[1].error_estimates == [:objective, :objective_gap]
end

@testset "Mock execution, retcodes, solve_kwargs, pareto views, and persistence" begin
    cat = default_catalog(; env = @__MODULE__)
    opt_f = SciMLBase.OptimizationFunction(_mock_rosenbrock, _MockFakeAD())
    prob = SciMLBase.OptimizationProblem(opt_f, zeros(2), [1.0, 100.0]; lb = [-2.0, -2.0], ub = [2.0, 2.0])

    # Explicit :objective_gap without opt_value throws
    @test_throws ArgumentError WorkPrecision(prob, _MockLocalGradAlg(), [1.0e-3], [1.0e-3]; error_estimate = :objective_gap, numruns = 1)

    # solve_kwargs passthrough (non-allowedkeywords kwarg reaches solver!)
    _OPT_KWARG_SEEN[] = nothing
    plan_local = benchmark_plan(
        prob,
        LocalOptimization(;
            coverage = :comprehensive,
            abstols = [1.0e-3, 1.0e-6],
            reltols = [1.0e-3, 1.0e-6],
            numruns = 2,
            opt_value = 0.0,
            exclude = [:mock_opt_misdomain],
        );
        catalog = cat,
        env = @__MODULE__,
        best_ranking = :pareto,
    )
    report_local = execute_plan(plan_local)
    @test _OPT_KWARG_SEEN[] == 42
    @test report_local.optimization.error_estimate === :objective_gap

    by_name = Dict(wp.name => wp for wp in report_local.optimization.wps)
    @test all(isnan, by_name["MockFail"].errors.objective_gap)
    @test all(isnan, by_name["MockFail"].times)
    @test all(isnan, by_name["MockMaxIters"].errors.objective_gap)
    @test all(isnan, by_name["MockNaNObj"].errors.objective_gap)
    @test all(isfinite, by_name["MockLocalGrad"].errors.objective_gap)
    @test all(>(0), by_name["MockLocalGrad"].times)
    @test !isempty(report_local.failures)

    # Pareto frontier never picks MockFail despite its fake 0.0 objective
    ps = pareto_summary(report_local; lane = :optimization)
    @test "MockFail" ∉ ps.winning_algorithms
    @test "MockMaxIters" ∉ ps.winning_algorithms
    @test "MockNaNObj" ∉ ps.winning_algorithms

    # plot_views with best_ranking = :pareto emits :best_of_families_pareto
    views = plot_views(report_local)
    @test any(spec.kind === :best_of_families_pareto for (spec, _) in views)
    @test any(spec.id == "family_first_order_optimization" for (spec, _) in views)
    @test !any(spec.id == "family_first_order" for (spec, _) in views)
    @test !isempty(views)

    # Persistence round-trip (LocalOptimization)
    mktempdir() do dir
        path = joinpath(dir, "local_opt.jls")
        save_report(path, report_local)
        loaded = load_report(path)
        @test loaded.fingerprint == report_local.fingerprint
        @test loaded.plan.profile isa LocalOptimization
        @test loaded.plan.profile.opt_value == 0.0
        tbl = report_table(loaded)
        @test length(tbl.problem) > 0
        @test :objective_gap in tbl.error_metric
        @test occursin("MockFail", failure_table(loaded))
        @test !isempty(report_summary_markdown(loaded))
    end

    # GlobalOptimization execution: MaxIters accepted with finite objective, Failure rejected
    plan_global = benchmark_plan(
        prob,
        GlobalOptimization(;
            coverage = :comprehensive,
            budgets = [10, 50, 100],
            numruns = 2,
            opt_value = 0.0,
        );
        catalog = cat,
        env = @__MODULE__,
        best_ranking = :pareto,
    )
    report_global = execute_plan(plan_global)
    g_by_name = Dict(wp.name => wp for wp in report_global.optimization.wps)
    @test g_by_name["MockGlobal"].errors.objective_gap ≈ [1 / 10, 1 / 50, 1 / 100]
    @test g_by_name["MockGlobalBounded"].errors.objective_gap ≈ [0.5 / 10, 0.5 / 50, 0.5 / 100]
    @test all(isnan, g_by_name["MockGlobalFail"].errors.objective_gap)
    @test all(isnan, g_by_name["MockGlobalFail"].times)
    @test g_by_name["MockGlobal"].dts == [10, 50, 100]

    g_ps = pareto_summary(report_global; lane = :optimization)
    @test "MockGlobalFail" ∉ g_ps.winning_algorithms

    mktempdir() do dir
        path = joinpath(dir, "global_opt.jls")
        save_report(path, report_global)
        loaded = load_report(path)
        @test loaded.fingerprint == report_global.fingerprint
        @test loaded.plan.profile isa GlobalOptimization
        @test loaded.plan.profile.budgets == [10, 50, 100]
    end
end


struct _MockRepeatFailAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockRepeatMaxItersFailAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockThrowAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockStrictNoBoundsAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockSpyAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockBigObjAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockNoCBAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockOneArgPredAlg <: SciMLBase.AbstractOptimizationAlgorithm end
struct _MockTwoArgPredAlg <: SciMLBase.AbstractOptimizationAlgorithm end

const _REPEAT_FAIL_COUNT = Ref(0)
const _REPEAT_MI_COUNT = Ref(0)
const _SPY_KWARGS = Ref{Any}(nothing)
const _SPY_MAXITERS = Int[]
const _FACTORY_CALLS = Ref(0)

SciMLBase.allowsbounds(::_MockRepeatFailAlg) = true
SciMLBase.allowsbounds(::_MockRepeatMaxItersFailAlg) = true
SciMLBase.allowsbounds(::_MockThrowAlg) = true
SciMLBase.allowsbounds(::_MockStrictNoBoundsAlg) = false
SciMLBase.allowsbounds(::_MockSpyAlg) = true
SciMLBase.allowsbounds(::_MockBigObjAlg) = true
SciMLBase.allowsbounds(::_MockNoCBAlg) = true
SciMLBase.allowscallback(::_MockNoCBAlg) = false

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockRepeatFailAlg; kwargs...)
    _REPEAT_FAIL_COUNT[] += 1
    if _REPEAT_FAIL_COUNT[] == 1
        return _mock_opt_sol(prob, alg, [1.0, 1.0], 1.0e-12, SciMLBase.ReturnCode.Success)
    end
    return _mock_opt_sol(prob, alg, [0.0, 0.0], 10.0, SciMLBase.ReturnCode.Failure)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockRepeatMaxItersFailAlg; kwargs...)
    _REPEAT_MI_COUNT[] += 1
    if _REPEAT_MI_COUNT[] == 1
        return _mock_opt_sol(prob, alg, [1.0, 1.0], 1.0e-4, SciMLBase.ReturnCode.MaxIters)
    end
    return _mock_opt_sol(prob, alg, [0.0, 0.0], NaN, SciMLBase.ReturnCode.Failure)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockThrowAlg; kwargs...)
    error("simulated incompatible solver crash")
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockStrictNoBoundsAlg; kwargs...)
    (prob.lb === nothing && prob.ub === nothing) || error("received unexpected bound vectors")
    return _mock_opt_sol(prob, alg, [1.0, 1.0], 1.0e-5, SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockSpyAlg; maxiters = 0, kwargs...)
    _SPY_KWARGS[] = (; kwargs...)
    push!(_SPY_MAXITERS, Int(maxiters))
    return _mock_opt_sol(prob, alg, [1.0, 1.0], 1.0 / max(Int(maxiters), 1), SciMLBase.ReturnCode.MaxIters)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockBigObjAlg; kwargs...)
    obj = one(BigFloat) + BigFloat("1e-18")
    return _mock_opt_sol(prob, alg, [BigFloat("1e-9")], obj, SciMLBase.ReturnCode.Success)
end

function SciMLBase.solve(prob::SciMLBase.OptimizationProblem, alg::_MockNoCBAlg; kwargs...)
    return _mock_opt_sol(prob, alg, [1.0, 1.0], 1.0e-6, SciMLBase.ReturnCode.Success)
end

@testset "Astra round 1 regressions" begin
    opt_f = SciMLBase.OptimizationFunction(_mock_rosenbrock, _MockFakeAD())
    prob_u = SciMLBase.OptimizationProblem(opt_f, zeros(2), [1.0, 100.0])
    prob_inf = SciMLBase.OptimizationProblem(opt_f, zeros(2), [1.0, 100.0]; lb = [-Inf, -Inf], ub = [Inf, Inf])

    # 1. Failed repetitions cannot supply winning times (local Success + Failures, global MaxIters + NaNs)
    _REPEAT_FAIL_COUNT[] = 0
    _REPEAT_MI_COUNT[] = 0
    rep_fail_plan = benchmark_plan(
        prob_u,
        LocalOptimization(;
            coverage = :core,
            abstols = [1.0e-6],
            reltols = [1.0e-6],
            numruns = 2,
            opt_value = 0.0,
            exclude = [:mock_opt_local_grad, :mock_opt_local_df, :mock_opt_misdomain],
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockRepeatFailAlg(), :name => "RepeatFail", :spec_id => :repeat_fail),
                Dict{Symbol, Any}(:alg => _MockLocalGradAlg(), :name => "AllSuccess", :spec_id => :all_success),
            ],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    rep_fail = execute_plan(rep_fail_plan)
    rf_by_name = Dict(wp.name => wp for wp in rep_fail.optimization.wps)
    @test all(isnan, rf_by_name["RepeatFail"].errors.objective_gap)
    @test all(isnan, rf_by_name["RepeatFail"].times)
    @test all(isfinite, rf_by_name["AllSuccess"].errors.objective_gap)
    @test any(f.algorithm_id === :repeat_fail for f in rep_fail.failures)
    @test "RepeatFail" ∉ pareto_summary(rep_fail; lane = :optimization).winning_algorithms

    g_rep_fail_plan = benchmark_plan(
        prob_u,
        GlobalOptimization(;
            budgets = [50],
            numruns = 2,
            opt_value = 0.0,
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockRepeatMaxItersFailAlg(), :name => "RepeatMIFail", :spec_id => :repeat_mi_fail),
                Dict{Symbol, Any}(:alg => _MockGlobalAlg(), :name => "GlobalOK", :spec_id => :global_ok),
            ],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    g_rep_fail = execute_plan(g_rep_fail_plan)
    grf_by_name = Dict(wp.name => wp for wp in g_rep_fail.optimization.wps)
    @test all(isnan, grf_by_name["RepeatMIFail"].errors.objective_gap)
    @test all(isnan, grf_by_name["RepeatMIFail"].times)
    @test any(f.algorithm_id === :repeat_mi_fail for f in g_rep_fail.failures)
    @test "RepeatMIFail" ∉ pareto_summary(g_rep_fail; lane = :optimization).winning_algorithms

    # 2. Direct single-solver errors still throw; report execution isolates throwing candidates
    @test_throws ErrorException WorkPrecision(prob_u, _MockThrowAlg(), [1.0e-6], [1.0e-6]; numruns = 1)
    iso_plan = benchmark_plan(
        prob_u,
        LocalOptimization(;
            abstols = [1.0e-6],
            reltols = [1.0e-6],
            numruns = 1,
            opt_value = 0.0,
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockThrowAlg(), :name => "ThrowAlg", :spec_id => :throw_alg),
                Dict{Symbol, Any}(:alg => _MockLocalGradAlg(), :name => "WorkingAlg", :spec_id => :working_alg),
            ],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    iso_rep = execute_plan(iso_plan)
    iso_by_name = Dict(wp.name => wp for wp in iso_rep.optimization.wps)
    @test all(isnan, iso_by_name["ThrowAlg"].times)
    @test all(isfinite, iso_by_name["WorkingAlg"].times)
    @test any(f.algorithm_id === :throw_alg && f.status === :exception && occursin("simulated incompatible solver crash", f.detail) for f in iso_rep.failures)

    # 3. All-infinite bounds are normalized to absent bounds in execution problem
    inf_plan = benchmark_plan(
        prob_inf,
        LocalOptimization(;
            abstols = [1.0e-6],
            reltols = [1.0e-6],
            numruns = 1,
            opt_value = 0.0,
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockStrictNoBoundsAlg(), :name => "StrictNoBounds", :spec_id => :strict_nb),
            ],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    @test inf_plan.prob.lb === nothing
    @test inf_plan.prob.ub === nothing
    inf_rep = execute_plan(inf_plan)
    @test all(isfinite, inf_rep.optimization[1].times)

    # 4. High-precision objective gap subtraction (BigFloat near 1.0)
    wp_big = WorkPrecision(prob_u, _MockBigObjAlg(), [1.0e-10], [1.0e-10]; appxsol = 1, numruns = 1)
    @test wp_big.errors.objective_gap[1] ≈ 1.0e-18 rtol = 1.0e-6
    big_plan = benchmark_plan(
        prob_u,
        LocalOptimization(;
            abstols = [1.0e-10],
            reltols = [1.0e-10],
            numruns = 1,
            opt_value = big"1.0",
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockBigObjAlg(), :name => "BigObj", :spec_id => :big_obj),
            ],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    big_rep = execute_plan(big_plan)
    @test big_rep.optimization[1].errors.objective_gap[1] ≈ 1.0e-18 rtol = 1.0e-6
    big_sol_plan = benchmark_plan(
        prob_u,
        LocalOptimization(;
            abstols = [1.0e-10],
            reltols = [1.0e-10],
            numruns = 1,
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockBigObjAlg(), :name => "BigObj", :spec_id => :big_obj),
            ],
        );
        reference = (; objective = big"1.0"),
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    big_sol_rep = execute_plan(big_sol_plan)
    @test big_sol_rep.optimization[1].errors.objective_gap[1] ≈ 1.0e-18 rtol = 1.0e-6
    mktempdir() do dir
        path = joinpath(dir, "big_opt.jls")
        save_report(path, big_rep)
        loaded = load_report(path)
        @test loaded.optimization[1].errors.objective_gap[1] ≈ 1.0e-18 rtol = 1.0e-6
        @test loaded.plan.profile.opt_value == big"1.0"
    end

    # 5. GlobalOptimization(maxiters = 12) caps derived budgets; fingerprint changes with budgets
    empty!(_SPY_MAXITERS)
    _SPY_KWARGS[] = nothing
    b_plan = benchmark_plan(
        prob_u,
        GlobalOptimization(;
            maxiters = 12,
            numruns = 1,
            extra_setups = [Dict{Symbol, Any}(:alg => _MockSpyAlg(), :name => "Spy", :spec_id => :spy, :custom_tag => 7)],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    @test b_plan.lanes[1].solve_kwargs.dts == [12]
    b_rep = execute_plan(b_plan)
    @test all(==(12), _SPY_MAXITERS)
    @test haskey(_SPY_KWARGS[], :custom_tag) && _SPY_KWARGS[].custom_tag == 7

    b_plan2 = benchmark_plan(
        prob_u,
        GlobalOptimization(; budgets = [12, 24], numruns = 1, extra_setups = [Dict{Symbol, Any}(:alg => _MockSpyAlg(), :name => "Spy", :spec_id => :spy)]),
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    @test b_plan2.fingerprint != b_plan.fingerprint

    # Local extra_setup with :fixed_budget => true accepts finite MaxIters and strips metadata
    empty!(_SPY_MAXITERS)
    _SPY_KWARGS[] = nothing
    fb_plan = benchmark_plan(
        prob_u,
        LocalOptimization(;
            abstols = [1.0e-3],
            reltols = [1.0e-3],
            maxiters = 25,
            numruns = 1,
            opt_value = 0.0,
            extra_setups = [
                Dict{Symbol, Any}(:alg => _MockSpyAlg(), :name => "SpyFB", :spec_id => :spy_fb, :fixed_budget => true),
            ],
        );
        catalog = AlgorithmCatalog(),
        env = @__MODULE__,
    )
    fb_rep = execute_plan(fb_plan)
    @test isfinite(fb_rep.optimization[1].errors.objective_gap[1])
    @test !haskey(_SPY_KWARGS[], :fixed_budget)

    # 6. Metric selection & outputs validation
    wp_obj = WorkPrecision(prob_u, _MockLocalGradAlg(), [1.0e-4], [1.0e-4]; appxsol = -4, error_estimates = [:objective], numruns = 1)
    @test wp_obj.error_estimate === :objective
    wps_obj = WorkPrecisionSet(
        prob_u, [1.0e-4], [1.0e-4],
        [Dict{Symbol, Any}(:alg => _MockLocalGradAlg(), :name => "G")];
        appxsol = -4, error_estimates = [:objective], numruns = 1,
    )
    @test wps_obj.error_estimate === :objective
    @test !isempty(pareto_frontier(wps_obj))
    @test_throws ArgumentError WorkPrecision(prob_u, _MockLocalGradAlg(), [1.0e-4], [1.0e-4]; error_estimate = :bogus, error_estimates = [:objective], numruns = 1)
    @test_throws ArgumentError WorkPrecision(prob_u, _MockLocalGradAlg(), [1.0e-4], [1.0e-4]; error_estimates = Symbol[], numruns = 1)
    @test_throws ArgumentError LocalOptimization(; outputs = (:bogus,))
    @test_throws ArgumentError GlobalOptimization(; outputs = (:bogus,))

    # 7. Callback and in-place context flags, 1-arg / 2-arg predicates, single factory call, 18-arg AlgorithmSpec
    prob_cb = SciMLBase.OptimizationProblem(opt_f, zeros(2), [1.0, 100.0]; callback = (state, l) -> false)
    ctx_cb = benchmark_context(prob_cb, LocalOptimization(); env = @__MODULE__)
    @test ctx_cb.has_callbacks == true
    @test ctx_cb.isinplace == SciMLBase.isinplace(prob_cb)

    _FACTORY_CALLS[] = 0
    pos_spec = AlgorithmSpec(
        :pos_opt,
        "PosOpt",
        (_ctx, _env) -> (_FACTORY_CALLS[] += 1; _MockLocalGradAlg()),
        (:quasi_newton,),
        :mock_opt,
        (:optimization,),
        :core,
        (),
        (),
        nothing,
        NamedTuple(),
        false,
        true,
        true,
        false,
        false,
        false,
        nothing,
    )
    pred1_spec = AlgorithmSpec(
        id = :pred1_opt,
        name = "Pred1Opt",
        factory = (_ctx, _env) -> _MockLocalGradAlg(),
        domains = (:optimization,),
        coverage = :core,
        applicable = ctx -> !ctx.has_callbacks,
    )
    pred2_spec = AlgorithmSpec(
        id = :pred2_opt,
        name = "Pred2Opt",
        factory = (_ctx, _env) -> _MockLocalGradAlg(),
        domains = (:optimization,),
        coverage = :core,
        applicable = (ctx, _env) -> !ctx.has_callbacks,
    )
    nocb_spec = AlgorithmSpec(
        id = :nocb_opt,
        name = "NoCBOpt",
        factory = (_ctx, _env) -> _MockNoCBAlg(),
        domains = (:optimization,),
        coverage = :core,
    )
    custom_cat = AlgorithmCatalog([pos_spec, pred1_spec, pred2_spec, nocb_spec])
    cb_plan = benchmark_plan(prob_cb, LocalOptimization(; coverage = :core, numruns = 1); catalog = custom_cat, env = @__MODULE__)
    cb_inc = Set(d.spec_id for d in cb_plan.dispositions if d.included)
    @test cb_inc == Set([:pos_opt])
    @test _FACTORY_CALLS[] == 1

    nocb_plan = benchmark_plan(prob_u, LocalOptimization(; coverage = :core, numruns = 1); catalog = custom_cat, env = @__MODULE__)
    nocb_inc = Set(d.spec_id for d in nocb_plan.dispositions if d.included)
    @test nocb_inc == Set([:pos_opt, :pred1_opt, :pred2_opt, :nocb_opt])
end

# --- Optional live OptimizationOptimJL integration testset ---
const _HAS_LIVE_OPT = all(
    pkg -> Base.find_package(pkg) !== nothing,
    ("Optimization", "OptimizationOptimJL", "ForwardDiff", "ADTypes"),
)

if _HAS_LIVE_OPT
    using Optimization
    using OptimizationOptimJL
    using ForwardDiff

    @testset "Live OptimizationOptimJL integration" begin
        rosenbrock(x, p) = (p[1] - x[1])^2 + p[2] * (x[2] - x[1]^2)^2
        x0 = zeros(2)
        p = [1.0, 100.0]
        f = OptimizationFunction(rosenbrock, ADTypes.AutoForwardDiff())
        prob_u = OptimizationProblem(f, x0, p)
        prob_b = OptimizationProblem(f, x0, p; lb = [-2.0, -2.0], ub = [2.0, 2.0])
        cons = (res, x, p) -> (res .= [x[1]^2 + x[2]^2]; nothing)
        f_cons = OptimizationFunction(rosenbrock, ADTypes.AutoForwardDiff(); cons = cons)
        prob_c = OptimizationProblem(f_cons, [0.5, 0.5], p; lcons = [0.5], ucons = [0.5])

        all_cat = default_catalog(; env = @__MODULE__)
        ids = Set(s.id for s in all_cat.specs)
        cat = AlgorithmCatalog([s for s in all_cat.specs if s.provider === :optim])
        @test :optim_lbfgs in ids
        @test :optim_bfgs in ids
        @test :optim_nelder_mead in ids
        @test :optim_samin in ids
        @test :optim_particle_swarm in ids
        @test :optim_simulated_annealing in ids
        @test :optim_ipnewton in ids

        # LocalOptimization on unbounded 2D Rosenbrock
        local_plan = benchmark_plan(
            prob_u,
            LocalOptimization(;
                coverage = :core,
                abstols = [1.0e-3, 1.0e-6],
                reltols = [1.0e-3, 1.0e-6],
                numruns = 2,
                opt_value = 0.0,
                exclude = [:mock_opt_misdomain],
            );
            catalog = cat,
            env = @__MODULE__,
            problem_name = "Rosenbrock2D-Local",
            best_ranking = :pareto,
        )
        local_rep = execute_plan(local_plan)
        l_names = Set(wp.name for wp in local_rep.optimization.wps)
        @test "LBFGS" in l_names
        @test "BFGS" in l_names
        @test "NelderMead" in l_names
        @test any(wp -> wp.name == "LBFGS" && all(isfinite, wp.errors.objective_gap), local_rep.optimization.wps)
        l_views = plot_views(local_rep)
        @test any(spec.kind === :best_of_families_pareto for (spec, _) in l_views)
        plt = plot(first(l_views))
        @test plt !== nothing

        # GlobalOptimization bounded vs unbounded filtering
        gb_plan = benchmark_plan(
            prob_b,
            GlobalOptimization(;
                coverage = :recommended,
                budgets = [200, 1000],
                numruns = 1,
                opt_value = 0.0,
            );
            catalog = cat,
            env = @__MODULE__,
            problem_name = "Rosenbrock2D-Global-Bounded",
            best_ranking = :pareto,
        )
        gb_inc = Set(d.spec_id for d in gb_plan.dispositions if d.included)
        @test :optim_samin in gb_inc
        @test :optim_particle_swarm in gb_inc
        @test :optim_simulated_annealing ∉ gb_inc
        gb_rep = execute_plan(gb_plan)
        @test any(wp -> wp.name == "SAMIN" && all(isfinite, wp.errors.objective_gap), gb_rep.optimization.wps)

        gu_plan = benchmark_plan(
            prob_u,
            GlobalOptimization(;
                coverage = :recommended,
                budgets = [200, 1000],
                numruns = 1,
                opt_value = 0.0,
            );
            catalog = cat,
            env = @__MODULE__,
        )
        gu_inc = Set(d.spec_id for d in gu_plan.dispositions if d.included)
        @test :optim_simulated_annealing in gu_inc
        @test :optim_samin ∉ gu_inc

        # Constrained Rosenbrock selects IPNewton only among Optim specs
        c_plan = benchmark_plan(
            prob_c,
            LocalOptimization(; coverage = :recommended, numruns = 1);
            catalog = cat,
            env = @__MODULE__,
        )
        c_inc = Set(d.spec_id for d in c_plan.dispositions if d.included && d.provider === :optim)
        @test c_inc == Set([:optim_ipnewton])

        # Default recommended LocalOptimization on unconstrained Rosenbrock must not abort on IPNewton
        default_rec_rep = autobenchmark(
            prob_u,
            LocalOptimization(; abstols = [1.0e-3, 1.0e-6], reltols = [1.0e-3, 1.0e-6], numruns = 1, opt_value = 0.0);
            catalog = cat,
            env = @__MODULE__,
            problem_name = "Rosenbrock2D-DefaultRec",
        )
        rec_ok = [wp.name for wp in default_rec_rep.optimization.wps if all(isfinite, wp.times)]
        @test "LBFGS" in rec_ok
        @test "BFGS" in rec_ok
        @test "NelderMead" in rec_ok

        # Live BigFloat shifted quadratic preserves nonzero objective gap
        shifted_quad(x, _p) = one(x[1]) + sum(abs2, x)
        f_sq = OptimizationFunction(shifted_quad, ADTypes.AutoForwardDiff())
        prob_sq = OptimizationProblem(f_sq, [big"1e-9"])
        sq_rep = autobenchmark(
            prob_sq,
            LocalOptimization(;
                abstols = [1.0e-10],
                reltols = [1.0e-10],
                numruns = 1,
                opt_value = 1,
                exclude = [:optim_ipnewton, :optim_nelder_mead, :optim_newton, :optim_newton_trust_region, :optim_conjugate_gradient],
            );
            catalog = cat,
            env = @__MODULE__,
        )
        sq_by_name = Dict(wp.name => wp for wp in sq_rep.optimization.wps)
        @test sq_by_name["LBFGS"].errors.objective_gap[1] > 0
        @test sq_by_name["LBFGS"].errors.objective_gap[1] ≈ 1.0e-18 rtol = 0.1

        # Persistence round-trip on live report
        mktempdir() do dir
            path = joinpath(dir, "live_rosenbrock.jls")
            save_report(path, gb_rep)
            loaded = load_report(path)
            @test loaded.fingerprint == gb_rep.fingerprint
            @test loaded.plan.profile isa GlobalOptimization
        end
    end
end
