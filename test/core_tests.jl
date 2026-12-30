using SciMLBenchmarkTools, StructArrays, Plots, Test
using Unitful: @u_str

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

@testset "Pareto frontier accepts dimensional errors" begin
    tols = [0.01, 0.001, 0.0001]
    errors = StructArray((; weak_final = [0.25f0u"m", 0.125f0u"m", NaN32 * u"m"]))
    wp = WorkPrecision(nothing, tols, tols, errors, [1.0, 2.0, NaN], nothing, nothing, "EM", :weak_final, 3)
    wp_set = WorkPrecisionSet(
        [wp], 1, tols, tols, nothing, [Dict(:alg => :EM)], ["EM"], :weak_final, 4, [:weak_final]
    )
    frontier = pareto_frontier(wp_set)
    @test [point.error for point in frontier] == [0.125u"m", 0.25u"m"]
    @test [point.time for point in frontier] == [2.0, 1.0]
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

    @test !SciMLBenchmarkTools._needs_timeseries([:final])
    @test SciMLBenchmarkTools._needs_timeseries([:final, :l2])
    @test SciMLBenchmarkTools._needs_timeseries([:L2])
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

@testset "report_summary_markdown below-floor measurements" begin
    abstols = [1.0e-8, 1.0e-7, 1.0e-6, 1.0e-5, 1.0e-4, 1.0e-3]
    reltols = 10 .* abstols
    errs = StructArray(
        (
            final = [1.0e-6, 1.0e-5, 1.0e-4, 1.0e-7, NaN, 1.0e-8],
            l2 = [1.0e-6, 1.0e-5, 1.0e-4, 1.0e-7, 1.0e-9, 1.0e-8],
        )
    )
    times = [0.001, 0.02, 0.01, NaN, 0.004, 0.0]
    wp = WorkPrecision(nothing, abstols, reltols, errs, times, nothing, nothing, "FloorAlg", :final, 6, [:ode])
    setups = [Dict{Symbol, Any}(:alg => :floor_alg)]
    wp_set = WorkPrecisionSet([wp], 1, abstols, reltols, nothing, setups, ["FloorAlg"], :final, nothing, [:final, :l2])
    lane = LaneSpec(:endpoint, setups, [:floor_alg], abstols, reltols, [:final, :l2], :final, NamedTuple(), nothing)
    ctx = BenchmarkContext(:ode, 2, false, false, false, false, false, :none, :none, false, :dense, :cpu, false, :standard, Symbol[])
    plan = BenchmarkPlan("floor-check", nothing, MockProfile(), ctx, [lane], CandidateDisposition[], CandidateDisposition[], PlotPlan(PlotSpec[]), (; numruns = 2), "fp-floor")
    failures = SciMLBenchmarkTools._collect_lane_failures!(BenchmarkFailure[], lane, wp_set)
    rep = BenchmarkReport(plan, Dict(:endpoint => wp_set), [:endpoint], failures, CandidateDisposition[], Dict{Symbol, Any}(), "fp-floor")

    md = report_summary_markdown(rep; error_floor = 1.0e-5)
    @test occursin("| FloorAlg | 2/6 | 1e-05 | 0.01 | ode |", md)
    @test occursin(
        """
        ## Measurements Below the Error Floor

        | Lane | Algorithm | abstol | reltol | Error | Time (s) | Reason |
        |:--|:--|--:|--:|--:|--:|:--|
        | endpoint | FloorAlg | 1e-08 | 1e-07 | 1e-06 | 0.001 | Below error floor (1.0e-5) |

        ## Failures and Timeouts
        """, md
    )
    @test length(failures) == 2
    @test occursin(failure_table(rep), md)

    md_no_floor = report_summary_markdown(rep)
    @test occursin("| FloorAlg | 3/6 | 1e-06 | 0.001 | ode |", md_no_floor)
    @test !occursin("## Measurements Below the Error Floor", md_no_floor)
    @test report_summary_markdown(rep; error_floor = 1.0e-6) == md_no_floor

    wp_set.error_estimate = :l2
    @test report_summary_markdown(rep; error_floor = 1.0e-5) == replace(md, "`:final`" => "`:l2`")
end

@testset "failure_table detail sanitization" begin
    lane = LaneSpec(:endpoint, Dict{Symbol, Any}[], Symbol[], [1.0e-4], [1.0e-4], [:final], :final, NamedTuple(), nothing)
    ctx = BenchmarkContext(:generic, 2, false, false, false, false, false, :none, :none, false, :dense, :cpu, false, :standard, Symbol[])
    plan = BenchmarkPlan("fail-sanitize", nothing, MockProfile(), ctx, [lane], CandidateDisposition[], CandidateDisposition[], PlotPlan(PlotSpec[]), (; numruns = 1), "fp-fail")
    long_msg = "Boom | pipe\r\n   line2\t\tline3 " * repeat("x", 260)
    f = BenchmarkFailure(:endpoint, :bad, "BadAlg", 1.0e-4, 1.0e-4, :error, long_msg)
    rep = BenchmarkReport(plan, Dict{Symbol, WorkPrecisionSet}(), Symbol[], [f], CandidateDisposition[], Dict{Symbol, Any}(), "fp-fail")

    md = failure_table(rep)
    lines = split(chomp(md), '\n')
    @test length(lines) == 3
    row = lines[3]
    @test occursin("Boom \\| pipe line2 line3", row)
    @test !occursin('\r', row)
    @test occursin("...", row)
    # Count unescaped pipes: 6 columns => 7 unescaped pipe delimiters
    unescaped_pipes = length(collect(eachmatch(r"(?<!\\)\|", row)))
    @test unescaped_pipes == 7
end

@testset "best_of_families excludes 0-usable candidates" begin
    errs_ok = StructArray([(final = 1.0e-3,), (final = 1.0e-5,)])
    errs_bad = StructArray([(final = NaN,), (final = Inf,)])
    errs_neg_t = StructArray([(final = 1.0e-4,), (final = 1.0e-6,)])
    wp_ok = WorkPrecision(nothing, [1.0e-3, 1.0e-5], [1.0e-3, 1.0e-5], errs_ok, [0.01, 0.02], nothing, nothing, "GoodA", :final, 2, [:newton])
    wp_bad_a = WorkPrecision(nothing, [1.0e-3, 1.0e-5], [1.0e-3, 1.0e-5], errs_bad, [0.01, 0.02], nothing, nothing, "DeadA", :final, 2, [:newton])
    wp_bad_b = WorkPrecision(nothing, [1.0e-3, 1.0e-5], [1.0e-3, 1.0e-5], errs_bad, [0.01, 0.02], nothing, nothing, "DeadB", :final, 2, [:trust_region])
    wp_zero_t = WorkPrecision(nothing, [1.0e-3, 1.0e-5], [1.0e-3, 1.0e-5], errs_neg_t, [0.0, -1.0], nothing, nothing, "ZeroTimeC", :final, 2, [:quasi_newton])
    wp_set = WorkPrecisionSet(
        [wp_ok, wp_bad_a, wp_bad_b, wp_zero_t], 4, [1.0e-3, 1.0e-5], [1.0e-3, 1.0e-5], nothing,
        [Dict{Symbol, Any}(:alg => i) for i in 1:4],
        ["GoodA", "DeadA", "DeadB", "ZeroTimeC"], :final, nothing, [:final],
    )

    @test isempty(best_by_tag(wp_set, :trust_region).wps)
    @test isempty(best_by_tag(wp_set, :quasi_newton).wps)
    @test [wp.name for wp in best_by_tag(wp_set, :newton; n = 2).wps] == ["GoodA"]
    @test [wp.name for wp in best_of_families(wp_set, [:newton, :trust_region, :quasi_newton]).wps] == ["GoodA"]
    @test_throws ArgumentError best_of_families(wp_set, [:trust_region, :quasi_newton])

    for kind in (:best_of_families, :best_of_families_pareto)
        spec = PlotSpec("best", "Best", :endpoint, kind, :final, nothing, nothing, nothing, 1)
        sub = SciMLBenchmarkTools._execute_plot_spec(wp_set, spec)
        @test [wp.name for wp in sub.wps] == ["GoodA"]
    end
end

@testset "_build_plot_plan concise family and direct-linear rules" begin
    mk_setup = (name, tags) -> Dict{Symbol, Any}(:alg => nothing, :name => name, :tags => tags, :auto_tags => false)

    # 1 distinct family => omit best_of_families, emit only family plot
    lane_1fam = LaneSpec(
        :endpoint,
        [mk_setup("N1", [:newton]), mk_setup("N2", [:newton])],
        [:n1, :n2], [1.0e-4], [1.0e-4], [:final], :final, NamedTuple(), nothing,
    )
    ids_1fam = Set(ps.id for ps in SciMLBenchmarkTools._build_plot_plan([lane_1fam]).specs)
    @test "family_newton" in ids_1fam
    @test !("best_of_families" in ids_1fam)

    # >1 families => omit 1-solver family plots
    lane_multi = LaneSpec(
        :endpoint,
        [mk_setup("N1", [:newton]), mk_setup("N2", [:newton]), mk_setup("T1", [:trust_region])],
        [:n1, :n2, :t1], [1.0e-4], [1.0e-4], [:final], :final, NamedTuple(), nothing,
    )
    ids_multi = Set(ps.id for ps in SciMLBenchmarkTools._build_plot_plan([lane_multi]).specs)
    @test "best_of_families" in ids_multi
    @test "family_newton" in ids_multi
    @test !("family_trust_region" in ids_multi)

    # Direct-only linear lane with <= 1 multi-solver families emits best_of_families + multi + all
    lane_lin_1 = LaneSpec(
        :factorize,
        [mk_setup("LU1", [:lu, :direct]), mk_setup("LU2", [:lu, :direct]), mk_setup("QR1", [:qr, :direct]), mk_setup("SVD1", [:svd, :direct])],
        [:lu1, :lu2, :qr1, :svd1], [1.0e-4], [1.0e-4], [:relres], :relres, NamedTuple(), nothing,
    )
    ids_lin_1 = Set(ps.id for ps in SciMLBenchmarkTools._build_plot_plan([lane_lin_1]).specs)
    @test ids_lin_1 == Set(["all", "best_of_families", "family_lu"])

    # Direct-only linear lane with >= 2 multi-solver families omits :all and 1-solver families
    lane_lin_2 = LaneSpec(
        :factorize,
        [
            mk_setup("LU1", [:lu, :direct]), mk_setup("LU2", [:lu, :direct]),
            mk_setup("QR1", [:qr, :direct]), mk_setup("QR2", [:qr, :direct]),
            mk_setup("SVD1", [:svd, :direct]),
        ],
        [:lu1, :lu2, :qr1, :qr2, :svd1], [1.0e-4], [1.0e-4], [:relres], :relres, NamedTuple(), nothing,
    )
    ids_lin_2 = Set(ps.id for ps in SciMLBenchmarkTools._build_plot_plan([lane_lin_2]).specs)
    @test ids_lin_2 == Set(["best_of_families", "family_lu", "family_qr"])

    # Linear lane with :iterative setup does not emit :all when <= 1 multi-solver family
    lane_lin_iter = LaneSpec(
        :factorize,
        [mk_setup("LU1", [:lu, :direct]), mk_setup("LU2", [:lu, :direct]), mk_setup("GMRES", [:krylov, :iterative])],
        [:lu1, :lu2, :gmres], [1.0e-4], [1.0e-4], [:relres], :relres, NamedTuple(), nothing,
    )
    ids_lin_iter = Set(ps.id for ps in SciMLBenchmarkTools._build_plot_plan([lane_lin_iter]).specs)
    @test ids_lin_iter == Set(["best_of_families", "family_lu"])
end

abstract type _MockSpecSuper end
struct _MockSpecSub <: _MockSpecSuper end
_mock_extract_probe(::Type{_MockSpecSub}) = :exact
_mock_extract_probe(::Type{<:_MockSpecSuper}) = :sub
_mock_extract_probe(::_MockSpecSub) = :instance
_mock_extract_probe(::Type{Any}) = :any
_mock_extract_probe(::Type{Union{Int, Float64}}) = :union

@testset "_extract_spec_type" begin
    extracted = Any[SciMLBenchmarkTools._extract_spec_type(m) for m in methods(_mock_extract_probe)]
    @test _MockSpecSub in extracted
    @test _MockSpecSuper in extracted
    @test count(x -> x === nothing, extracted) == 3
end

@testset "empty and all-empty error dicts" begin
    default_ks = (:L2, :L∞, :final, :l2, :l∞)

    sa_empty_typed = SciMLBenchmarkTools._dicts_to_structarray(
        [Dict{Symbol, Float64}(), Dict{Symbol, Float64}()]
    )
    @test length(sa_empty_typed) == 2
    @test propertynames(sa_empty_typed) == default_ks
    for k in default_ks
        @test all(isnan, getproperty(sa_empty_typed, k))
    end

    sa_empty_untyped = SciMLBenchmarkTools._dicts_to_structarray([Dict(), Dict()])
    @test length(sa_empty_untyped) == 2
    @test propertynames(sa_empty_untyped) == default_ks
    for k in default_ks
        @test all(isnan, getproperty(sa_empty_untyped, k))
    end

    sa_empty_int = SciMLBenchmarkTools._dicts_to_structarray(
        [Dict{Symbol, Int}(), Dict{Symbol, Int}()], (:final,)
    )
    @test length(sa_empty_int) == 2
    @test propertynames(sa_empty_int) == (:final,)
    @test eltype(sa_empty_int.final) == Float64
    @test all(isnan, sa_empty_int.final)

    sa_custom = SciMLBenchmarkTools._dicts_to_structarray(
        [Dict(), Dict(), Dict()], [:weak_final, :l2]
    )
    @test length(sa_custom) == 3
    @test propertynames(sa_custom) == (:l2, :weak_final)
    @test all(isnan, sa_custom.l2)
    @test all(isnan, sa_custom.weak_final)

    sa_empty_default = SciMLBenchmarkTools._dicts_to_structarray([Dict(), Dict()], ())
    @test length(sa_empty_default) == 2
    @test propertynames(sa_empty_default) == default_ks

    sa_no_dicts = SciMLBenchmarkTools._dicts_to_structarray(Dict{Symbol, Float64}[], (:final,))
    @test isempty(sa_no_dicts)
    @test propertynames(sa_no_dicts) == (:final,)
    @test eltype(sa_no_dicts.final) == Float64

    sa_no_dicts_default = SciMLBenchmarkTools._dicts_to_structarray(Dict{Symbol, Float64}[])
    @test isempty(sa_no_dicts_default)
    @test propertynames(sa_no_dicts_default) == default_ks

    sa_mixed = SciMLBenchmarkTools._dicts_to_structarray(
        [Dict{Symbol, Float64}(), Dict(:final => 0.5, :l2 => 0.25)], (:weak_final,)
    )
    @test length(sa_mixed) == 2
    @test propertynames(sa_mixed) == (:final, :l2)
    @test isnan(sa_mixed.final[1]) && sa_mixed.final[2] == 0.5
    @test isnan(sa_mixed.l2[1]) && sa_mixed.l2[2] == 0.25

    sa_nonempty_int = SciMLBenchmarkTools._dicts_to_structarray(
        [Dict(:final => 1), Dict(:final => 2)]
    )
    @test propertynames(sa_nonempty_int) == (:final,)
    @test eltype(sa_nonempty_int.final) == Int
    @test sa_nonempty_int.final == [1, 2]

    wp = WorkPrecision(
        nothing, [1.0e-3, 1.0e-4], [1.0e-3, 1.0e-4],
        SciMLBenchmarkTools._dicts_to_structarray([Dict(), Dict()], (:final,)),
        [NaN, NaN], zeros(2), nothing, "failed", :final, 2
    )
    @test propertynames(wp.errors) == (:final,)
    @test all(isnan, wp.errors.final)
    @test wp_area(wp) == Inf
end

@testset "linsolve_variant and preconditioned tags and plot filtering" begin
    @test tag_kind(:linsolve_variant) === :variant
    @test tag_kind(:preconditioned) === :variant

    tols = [1.0e-4, 1.0e-6]
    errs = StructArray([(final = 1.0e-4,), (final = 1.0e-6,)])
    wp_anchor = WorkPrecision(
        nothing, tols, tols, errs, [1.0, 2.0], nothing, nothing,
        "FBDF", :final, 2, [:bdf, :ordinarydiffeq, :reference],
    )
    wp_variant = WorkPrecision(
        nothing, tols, tols, errs, [0.1, 0.2], nothing, nothing,
        "FBDF (GMRES + iLU)", :final, 2, [:bdf, :ordinarydiffeq, :linsolve_variant, :preconditioned],
    )
    wp_ext = WorkPrecision(
        nothing, tols, tols, errs, [0.8, 1.6], nothing, nothing,
        "CVODE_BDF", :final, 2, [:bdf, :sundials, :external],
    )
    wp_ext_var = WorkPrecision(
        nothing, tols, tols, errs, [0.5, 1.0], nothing, nothing,
        "CVODE_BDF (KLU)", :final, 2, [:bdf, :sundials, :external, :linsolve_variant],
    )
    synth_set = WorkPrecisionSet(
        [wp_anchor, wp_variant, wp_ext, wp_ext_var], 4, tols, tols, nothing,
        [Dict{Symbol, Any}() for _ in 1:4],
        ["FBDF", "FBDF (GMRES + iLU)", "CVODE_BDF", "CVODE_BDF (KLU)"],
        :final, 1, [:final],
    )
    spec_fam = PlotSpec("endpoint_family_bdf", "BDF", :endpoint, :family, :final, :bdf, [:bdf], [:reference], 1)
    spec_ext = PlotSpec("endpoint_external", "Ext", :endpoint, :tags, :final, nothing, [:external], [:reference], 1)
    spec_lv = PlotSpec("endpoint_linsolves_final", "LS", :endpoint, :tags, :final, nothing, [:linsolve_variant], [:reference], 1)
    spec_bof = PlotSpec("endpoint_bof", "BOF", :endpoint, :best_of_families_pareto, :final, nothing, nothing, nothing, 1)
    @test SciMLBenchmarkTools._execute_plot_spec(synth_set, spec_fam).names == ["FBDF", "CVODE_BDF"]
    @test "FBDF (GMRES + iLU)" ∉ SciMLBenchmarkTools._execute_plot_spec(synth_set, spec_fam).names
    @test "CVODE_BDF (KLU)" ∉ SciMLBenchmarkTools._execute_plot_spec(synth_set, spec_ext).names
    @test Set(SciMLBenchmarkTools._execute_plot_spec(synth_set, spec_lv).names) ==
        Set(["FBDF", "FBDF (GMRES + iLU)", "CVODE_BDF (KLU)"])
    @test SciMLBenchmarkTools._execute_plot_spec(synth_set, spec_bof).names == ["FBDF (GMRES + iLU)"]
end
