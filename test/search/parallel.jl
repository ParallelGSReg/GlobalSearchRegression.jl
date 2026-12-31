# Every way to split the search gives the same results as the others.
@testset "parallel search" begin
    auto = stata_data("auto.csv")
    data = hcat(auto, DataFrame([sin.(j .* (1:74) .^ 2) for j in 1:4], :auto))
    panel = stata_data("grunfeld.csv")
    if nworkers() < 3
        addprocs(3 - (nprocs() == 1 ? 0 : nworkers()))
        @everywhere using GlobalSearchRegression
    end
    search(p) = gsreg("mpg *", data; ttest = true, residualtests = true, modelavg = true, criteria = [:bic, :cp],
        method = "qr_64", parallel = p).results
    panel_search(p) = gsreg("invest value capital", panel; estimator = "ols_fe", panel_id = :firm, time = :year,
        ttest = true, residualtests = true, paneltests = true, outsample = 2, method = "qr_64", parallel = p).results
    reference, panel_reference = search(1), panel_search(1)
    @test size(reference, 1) == 2^7 - 1
    for p in (2, 3)
        @test isequal(search(p), reference)
        @test isequal(panel_search(p), panel_reference)
    end
    # the same seed before each search gives the shared memory the same name: the first one has to be gone
    # and the results of the first one are its own: a later search of the same size does not write there
    seeded(f) = (Random.seed!(1); f())
    first_search = seeded(() -> gsreg("mpg weight", auto; method = "qr_32", parallel = 2))
    kept = copy(first_search.results)
    @test isequal(seeded(() -> search(2)), reference)
    seeded(() -> gsreg("mpg length", auto; method = "qr_32", parallel = 2))
    @test isequal(first_search.results, kept)
    # worker ids with a gap, as rmprocs leaves them
    rmprocs(first(workers()))
    @test first(workers()) > 2
    @test isequal(search(nworkers()), reference)
    # without workers
    rmprocs(workers())
    @test nprocs() == 1
    @test isequal(search(nothing), reference)
    @test isequal(panel_search(nothing), panel_reference)
end
