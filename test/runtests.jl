using SciMLBenchmarkTools, SciMLTesting, Test

const TEST_GROUP = get(ENV, "GROUP", "ALL")

function activate_qa_env()
    return activate_group_env(joinpath(@__DIR__, "qa"); parent = [dirname(@__DIR__)])
end

function activate_linear_env()
    return activate_group_env(joinpath(@__DIR__, "linear"); parent = [dirname(@__DIR__)])
end

function activate_optimization_env()
    return activate_group_env(joinpath(@__DIR__, "optimization"); parent = [dirname(@__DIR__)])
end

function activate_nonlinear_env()
    return activate_group_env(joinpath(@__DIR__, "nonlinear"); parent = [dirname(@__DIR__)])
end

if TEST_GROUP == "Core" || TEST_GROUP == "ALL"
    @time @testset "Core" begin
        include("core_tests.jl")
    end
end

if TEST_GROUP == "Linear" || TEST_GROUP == "ALL"
    activate_linear_env()
    @time @testset "Linear" begin
        include("linear/linear_autobenchmark_tests.jl")
    end
end

if TEST_GROUP == "Optimization" || TEST_GROUP == "ALL"
    activate_optimization_env()
    @time @testset "Optimization" begin
        include("optimization/optimization_autobenchmark_tests.jl")
    end
end

if TEST_GROUP == "Nonlinear" || TEST_GROUP == "ALL"
    activate_nonlinear_env()
    @time @testset "Nonlinear" begin
        include("nonlinear/nonlinearsolve_wpdiagram_tests.jl")
        include("nonlinear/nonlinear_autobenchmark_tests.jl")
    end
end

if (TEST_GROUP == "QA" || TEST_GROUP == "ALL") && isempty(VERSION.prerelease)
    activate_qa_env()
    @time @testset "Aqua" begin
        include("qa/qa.jl")
    end
end
