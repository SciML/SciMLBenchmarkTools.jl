using SciMLBenchmarkTools, StructArrays, Plots, Test

ENV["GKSwstype"] = "100"

struct MockProfile <: AbstractBenchmarkProfile end

@testset "Catalog & Provider Registration" begin
    cat = default_catalog(; env = @__MODULE__)
    @test cat isa AlgorithmCatalog

    register_catalog_provider!(
        :mock_provider, _env -> [
            AlgorithmSpec(
                id = :mock_alg,
                name = "MockAlg",
                factory = (_ctx, _e) -> :mock,
                families = (:test_family,),
                provider = :mock_provider,
                domains = (:generic,),
                coverage = :core,
                extra = (; custom_flag = true),
            ),
        ],
    )
    try
        cat2 = default_catalog(; env = @__MODULE__)
        s = only(x for x in cat2.specs if x.id === :mock_alg)
        @test s.extra.custom_flag == true
        @test length(catalog_specs(cat2; domain = :generic, coverage = :core)) == 1
    finally
        unregister_catalog_provider!(:mock_provider)
    end
end

@testset "WorkPrecision, Pareto Ranking, Autoplot, and Persistence" begin
    errs1 = StructArray([(final = 1.0e-3,), (final = 1.0e-6,)])
    errs2 = StructArray([(final = 2.0e-3,), (final = 2.0e-6,)])
    wp1 = WorkPrecision(nothing, [1.0e-3, 1.0e-6], [1.0e-3, 1.0e-6], errs1, [0.01, 0.05], nothing, nothing, "A", :final, 2, [:newton, :reference])
    wp2 = WorkPrecision(nothing, [1.0e-3, 1.0e-6], [1.0e-3, 1.0e-6], errs2, [0.02, 0.08], nothing, nothing, "B", :final, 2, [:newton])
    wp_set = WorkPrecisionSet([wp1, wp2], 2, [1.0e-3, 1.0e-6], [1.0e-3, 1.0e-6], nothing, [Dict{Symbol, Any}(:alg => :A), Dict{Symbol, Any}(:alg => :B)], ["A", "B"], :final, nothing, [:final])

    @test available_errors(wp_set) == [:final]
    @test length(filter_by_tags(wp_set, :reference).wps) == 1
    @test length(exclude_by_tags(wp_set, :reference).wps) == 1
    @test !isempty(pareto_frontier(wp_set))
    @test !isempty(rank_methods(wp_set))

    lane = LaneSpec(:endpoint, wp_set.setups, [:a, :b], [1.0e-3, 1.0e-6], [1.0e-3, 1.0e-6], [:final], :final, NamedTuple(), nothing)
    ctx = BenchmarkContext(:generic, 2, false, false, false, false, false, :none, :none, false, :dense, :cpu, false, :standard, Symbol[])
    plan = BenchmarkPlan("mock", nothing, MockProfile(), ctx, [lane], CandidateDisposition[], CandidateDisposition[], PlotPlan(PlotSpec[]), (; numruns = 2), "fp-mock")
    rep = BenchmarkReport(plan, Dict(:endpoint => wp_set), [:endpoint], BenchmarkFailure[], CandidateDisposition[], Dict{Symbol, Any}(), "fp-mock")
    @test !isempty(pareto_summary(rep))
    tbl = report_table(rep)
    @test length(tbl.algorithm_id) == 4
    mktempdir() do dir
        path = joinpath(dir, "report.jls")
        save_report(path, rep)
        loaded = load_report(path)
        @test loaded.fingerprint == "fp-mock"
        @test loaded.lane_order == [:endpoint]
    end

    ap = autoplot(wp_set; families = [:newton], reference_tags = [:reference])
    @test haskey(ap, "family_newton")
    @test haskey(ap, "best_of_families")
    @test haskey(ap, "all")
    @test plot(wp_set) !== nothing

    @test occursin("without executing any solves", string(@doc SciMLBenchmarkTools.benchmark_plan))
end

struct HookProfile <: AbstractBenchmarkProfile end
struct _MockHookODEAlg end
struct _MockHookSDEAlg end

SciMLBenchmarkTools._collect_extra_metadata(::BenchmarkPlan, ::HookProfile) = ("hook_extra" => "ok",)

function SciMLBenchmarkTools._execute_lane(
        plan::BenchmarkPlan,
        ::HookProfile,
        lane::LaneSpec;
        verbose = nothing,
    )
    errs = StructArray([(final = 1.0e-4,)])
    wp = WorkPrecision(nothing, [1.0e-4], [1.0e-4], errs, [0.001], nothing, nothing, "Hook", :final, 1, [:hook])
    return WorkPrecisionSet([wp], 1, [1.0e-4], [1.0e-4], nothing, [Dict{Symbol, Any}(:alg => :hook)], ["Hook"], :final, 1, [:final])
end

@testset "DiffEqDevTools Interop Hooks" begin
    lane = LaneSpec(:strong, Dict{Symbol, Any}[], Symbol[], [1.0e-4], [1.0e-4], [:final], :final, NamedTuple(), nothing)
    ctx = BenchmarkContext(:sde, 2, false, false, false, false, false, :none, :none, false, :dense, :cpu, false, :standard, Symbol[])
    plan = BenchmarkPlan("hook", nothing, HookProfile(), ctx, [lane], CandidateDisposition[], CandidateDisposition[], PlotPlan(PlotSpec[]), (; numruns = 1, maxiters = 100, timeout = nothing), "fp-hook")
    rep = execute_plan(plan)
    @test rep.lane_order == [:strong]
    @test only(rep.strong.wps).name == "Hook"

    @test SciMLBenchmarkTools._needs_dense([:L2])
    @test !SciMLBenchmarkTools._needs_dense([:final, :l2])
    @test tag_kind(:sri) === :family
    @test tag_kind(:diagonal_only) === :trait
    @test tag_kind(:stochasticdiffeq) === :provider
    @test tag_kind(:stratonovich) === :variant
    @test tag_kind(:weak) === :variant
    @test tag_kind(:bounded) === :variant
    @test tag_kind(:bounded_nonlinear) === :family
    @test SciMLBenchmarkTools._lane_label(:strong) == "Strong Error"
    @test SciMLBenchmarkTools._family_label(:weak_srk) == "Weak SRK"
    @eval module OrdinaryDiffEqMockSublib
    struct MockAlg end
    end
    @eval module StochasticDiffEqMockSublib
    struct MockAlg end
    end
    @test SciMLBenchmarkTools._default_provider_for_type(OrdinaryDiffEqMockSublib.MockAlg) === :ordinarydiffeq
    @test SciMLBenchmarkTools._default_provider_for_type(StochasticDiffEqMockSublib.MockAlg) === :stochasticdiffeq

    # Converting 18-arg positional AlgorithmSpec constructor
    pos_spec = AlgorithmSpec(
        :legacy_pos,
        SubString("LegacyPosSpec", 1, 13),
        (_ctx, _e) -> :legacy,
        (:explicit_rk,),
        :generic,
        (:ode,),
        :core,
        (),
        (),
        nothing,
        NamedTuple(),
        1,
        1,
        0,
        0,
        0,
        1,
        nothing,
    )
    @test pos_spec.name === "LegacyPosSpec"
    @test pos_spec.supports_dense === true
    @test pos_spec.supports_static === false

    # noise_type filtering on catalog_specs
    cat_nt = AlgorithmCatalog(
        [
            AlgorithmSpec(; id = :diag_alg, factory = (_c, _e) -> :d, domains = (:sde,), extra = (; noise_types = (:diagonal,))),
            AlgorithmSpec(; id = :non_diag_alg, factory = (_c, _e) -> :n, domains = (:sde,), extra = (; noise_types = (:non_diagonal,))),
        ]
    )
    @test [s.id for s in catalog_specs(cat_nt; domain = :sde, noise_type = :diagonal)] == [:diag_alg]

    # _collect_extra_metadata hook
    @test haskey(rep.metadata, :hook_extra)
    @test rep.metadata[:hook_extra] == "ok"

    if isdefined(SciMLBenchmarkTools.SciMLBase, :ODEAlgSpec)
        ode_entry = SciMLBenchmarkTools.SciMLBase.ODEAlgSpec(;
            id = :mock_ode,
            name = "MockODE",
            families = (:explicit_rk,),
            domains = (:ode,),
            coverage = :core,
            dense = true,
            mass_matrix = false,
            extra = (; custom_ode = 1),
        )
        ode_spec = SciMLBenchmarkTools._spec_from_scimlbase(_MockHookODEAlg, ode_entry)
        @test ode_spec isa AlgorithmSpec
        @test ode_spec.extra.spec_kind === :ode
        @test ode_spec.extra.custom_ode == 1
        @test ode_spec.supports_dense
    end

    if isdefined(SciMLBenchmarkTools.SciMLBase, :SDEAlgSpec)
        empty_sde = SciMLBenchmarkTools.SciMLBase.SDEAlgSpec(;
            id = :empty_sde,
            name = "EmptySDE",
            families = (:sri,),
            domains = (:sde,),
            coverage = :core,
            noise_types = (),
        )
        @test SciMLBenchmarkTools._spec_from_scimlbase(_MockHookSDEAlg, empty_sde) === nothing

        sde_entry = SciMLBenchmarkTools.SciMLBase.SDEAlgSpec(;
            id = :mock_sde,
            name = "MockSDE",
            families = (:sri,),
            domains = (:sde,),
            coverage = :core,
            noise_types = (:diagonal, :additive),
            extra = (; custom_sde = 2),
        )
        sde_spec = SciMLBenchmarkTools._spec_from_scimlbase(_MockHookSDEAlg, sde_entry)
        @test sde_spec isa AlgorithmSpec
        @test sde_spec.extra.spec_kind === :sde
        @test sde_spec.extra.noise_types == (:diagonal, :additive)
        @test sde_spec.extra.custom_sde == 2
    end
end

@testset "report_summary_markdown usable-points denominator" begin
    errs_partial = StructArray([(final = 1.0e-3,), (final = NaN,), (final = 1.0e-5,)])
    errs_none = StructArray([(final = NaN,), (final = Inf,), (final = 1.0e-4,)])
    wp_partial = WorkPrecision(nothing, [1.0e-3, 1.0e-4, 1.0e-5], [1.0e-3, 1.0e-4, 1.0e-5], errs_partial, [0.01, 0.02, 0.03], nothing, nothing, "PartialAlg", :final, 5, [:sde])
    wp_none = WorkPrecision(nothing, [1.0e-3, 1.0e-4, 1.0e-5], [1.0e-3, 1.0e-4, 1.0e-5], errs_none, [0.01, 0.02, 0.0], nothing, nothing, "EmptyAlg", :final, 5, [:sde])
    @test wp_partial.N == 5
    @test length(wp_partial.times) == 3
    @test wp_none.N == 5
    @test length(wp_none.times) == 3

    wp_set = WorkPrecisionSet([wp_partial, wp_none], 3, [1.0e-3, 1.0e-4, 1.0e-5], [1.0e-3, 1.0e-4, 1.0e-5], nothing, [Dict{Symbol, Any}(:alg => :partial), Dict{Symbol, Any}(:alg => :empty)], ["PartialAlg", "EmptyAlg"], :final, nothing, [:final])
    lane = LaneSpec(:strong, wp_set.setups, [:partial, :empty], [1.0e-3, 1.0e-4, 1.0e-5], [1.0e-3, 1.0e-4, 1.0e-5], [:final], :final, NamedTuple(), nothing)
    ctx = BenchmarkContext(:sde, 2, false, false, false, false, false, :none, :none, false, :dense, :cpu, false, :standard, Symbol[])
    plan = BenchmarkPlan("denom-check", nothing, MockProfile(), ctx, [lane], CandidateDisposition[], CandidateDisposition[], PlotPlan(PlotSpec[]), (; numruns = 2), "fp-denom")
    rep = BenchmarkReport(plan, Dict(:strong => wp_set), [:strong], BenchmarkFailure[], CandidateDisposition[], Dict{Symbol, Any}(), "fp-denom")

    md = report_summary_markdown(rep)
    @test occursin("| PartialAlg | 2/3 |", md)
    @test !occursin("| PartialAlg | 2/5 |", md)
    @test occursin("| EmptyAlg | 0/3 |", md)
    @test !occursin("| EmptyAlg | 0/5 |", md)
end
