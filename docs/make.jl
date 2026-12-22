using Documenter
using SciMLBenchmarkTools

docs_dir = @__DIR__
manifest_src = joinpath(docs_dir, "Manifest.toml")
project_src = joinpath(docs_dir, "Project.toml")
manifest_dst = joinpath(docs_dir, "src", "assets", "Manifest.toml")
project_dst = joinpath(docs_dir, "src", "assets", "Project.toml")

if isfile(manifest_src)
    cp(manifest_src, manifest_dst; force = true)
end
if isfile(project_src)
    cp(project_src, project_dst; force = true)
end

include("pages.jl")

makedocs(;
    sitename = "SciMLBenchmarkTools.jl",
    authors = "Chris Rackauckas",
    modules = [SciMLBenchmarkTools],
    clean = true,
    doctest = false,
    linkcheck = true,
    linkcheck_ignore = [
        # Populated on docs.sciml.ai once the first release tag is published.
        r"^https://docs\.sciml\.ai/SciMLBenchmarkTools/stable/",
    ],
    checkdocs = :exports,
    format = Documenter.HTML(;
        assets = ["assets/favicon.ico"],
        canonical = "https://docs.sciml.ai/SciMLBenchmarkTools/stable/",
        prettyurls = get(ENV, "CI", nothing) == "true",
    ),
    pages = pages,
)

deploydocs(;
    repo = "github.com/SciML/SciMLBenchmarkTools.jl.git",
    devbranch = "main",
    push_preview = true,
)
