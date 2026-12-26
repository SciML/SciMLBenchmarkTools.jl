module SciMLBenchmarkTools

using CommonSolve: init, solve, solve!
using Dates: Dates, UTC, now
using LinearAlgebra: LinearAlgebra, norm
using Printf: @sprintf
using RecipesBase: RecipesBase, @recipe, @series
using SHA: sha256
using SciMLBase: SciMLBase, ReturnCode, remake
using Serialization: Serialization, deserialize, serialize
using Statistics: mean, median
using StructArrays: StructArray


const TIMESERIES_ERRORS = Set([:l2, :l∞, :L2, :L∞])
const DENSE_ERRORS = Set([:L2, :L∞])
const WEAK_TIMESERIES_ERRORS = Set([:weak_l2, :weak_l∞])
const WEAK_DENSE_ERRORS = Set([:weak_L2, :weak_L∞])
const WEAK_ERRORS = union(
    Set([:weak_final]),
    WEAK_TIMESERIES_ERRORS, WEAK_DENSE_ERRORS
)
const ALL_ERRORS = union(
    [:final],
    TIMESERIES_ERRORS, DENSE_ERRORS, WEAK_TIMESERIES_ERRORS, WEAK_DENSE_ERRORS, WEAK_ERRORS
)

include("workprecision.jl")
include("plotrecipes.jl")
include("autoplot.jl")
include("catalog.jl")
include("profiles.jl")
include("linear_profiles.jl")
include("optimization_profiles.jl")
include("nonlinear_profiles.jl")
include("report.jl")
include("persistence.jl")
include("analysis.jl")

export WorkPrecision, WorkPrecisionSet, available_errors
export auto_tags, preset_algorithm_tags, tag_kind, filter_by_tags, exclude_by_tags,
    get_tags, unique_tags, merge_wp_sets
export wp_area, best_by_tag, best_of_families, with_autodiff_variants
export autoplot
export AlgorithmSpec, AlgorithmCatalog, CandidateDisposition,
    default_catalog, catalog_specs, register_catalog_provider!,
    unregister_catalog_provider!
export AbstractBenchmarkProfile, DenseLinearSolve, SparseLinearSolve,
    NonlinearRootfind, NonlinearLeastSquares, IntervalNonlinear,
    BenchmarkContext, benchmark_context,
    LaneSpec, PlotSpec, PlotPlan, BenchmarkPlan, benchmark_plan
export LocalOptimization, GlobalOptimization
export BenchmarkFailure, BenchmarkReport, execute_plan, autobenchmark,
    plot_views, failure_table, exclusion_table, report_summary_markdown
export save_report, load_report, report_table, pareto_frontier, pareto_summary,
    rank_methods, summarize_reports, ReportDiff, diff_reports

@static if VERSION >= v"1.11"
    eval(Expr(:public, :_profile_domain, :_execute_lane, :_sanitize_profile, :_collect_extra_metadata))
end

end # module
