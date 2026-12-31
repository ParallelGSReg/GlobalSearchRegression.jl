# Package hygiene checks (Aqua.jl): method ambiguities, unbound type parameters, undefined
# exports, stale dependencies, a compat entry for every dependency, type piracy and persistent
# tasks. Run first by runtests.jl, so a broken Project.toml fails before the long regressions.
using Aqua
using GlobalSearchRegression

@testset "Aqua" begin
    Aqua.test_all(GlobalSearchRegression)
end
