# Options and data: what is accepted, and the error for what is not.
@testset "options and data" begin
    auto = stata_data("auto.csv")
    n = nrow(auto)
    G = GlobalSearchRegression
    default = gsreg("mpg weight length", auto)

    @testset "nothing is the default of $option" for option in (:intercept, :outsample, :criteria, :ttest, :method,
            :estimator, :modelavg, :residualtests, :time, :panel_id, :orderresults, :onmessage, :parallel, :fixedvars, :vce)
        @test isequal(gsreg("mpg weight length", auto; Dict(option => nothing)...).results, default.results)
    end
    @test isequal(gsreg("mpg weight length", auto; time = "foreign").results,
        gsreg("mpg weight length", auto; time = :foreign).results)

    @testset "the caller's arguments are not modified" begin
        fixedvars, names_ = [:foreign], Symbol.(names(auto))
        first_call = gsreg("mpg weight length", Matrix(auto); datanames = names_, fixedvars = fixedvars)
        @test fixedvars == [:foreign]
        @test names_ == Symbol.(names(auto))
        second_call = gsreg("mpg weight length", Matrix(auto); datanames = names_, fixedvars = fixedvars)
        @test isequal(first_call.results, second_call.results)
    end
    for fixedvars in (:weight, :mpg, [:foreign, :length])
        @test_throws G.SELECTED_FIXED_VARIABLES_IN_EQUATION gsreg("mpg weight length", auto; fixedvars = fixedvars)
    end

    @testset "collinear covariates, $method" for method in ("qr_64", "cho_64", "svd_64", "qr_32", "cho_32", "qr_16")
        dependent(column; kw...) = gsreg("mpg weight length z", transform(auto, [:weight, :length] => column => :z); method = method, kw...)
        @test_throws G.NON_LINEARLY_INDEPENDENT_EXPVARS dependent((w, l) -> w .+ l)
        @test_throws G.NON_LINEARLY_INDEPENDENT_EXPVARS dependent((w, l) -> -w)
        @test_throws G.NON_LINEARLY_INDEPENDENT_EXPVARS dependent((w, l) -> fill(3.0, n))
        @test_throws G.NON_LINEARLY_INDEPENDENT_EXPVARS gsreg("mpg weight", transform(auto, :weight => (w -> 2w) => :z); fixedvars = :z, method = method)
    end
    # a correlation of 0.9999 is not perfect collinearity, and a constant is a covariate without an intercept
    close_to = transform(auto, :weight => (w -> w .+ 10 .* sin.(1:n)) => :z)
    @test cor(close_to.weight, close_to.z) > 0.9999
    f = textbook_fit(auto.mpg, [auto.weight .- mean(auto.weight) close_to.z .- mean(close_to.z) ones(n)])
    @test stored(gsreg("mpg weight z", close_to; method = "qr_64"), :z_b) ≈ f.b[2] rtol = 1e-6
    @test isfinite(stored(gsreg("mpg weight one", transform(auto, :mpg => (v -> one.(v)) => :one); intercept = false), :one_b))
    # within a panel, a covariate that never changes is absorbed by the fixed effects
    panel = transform(stata_data("grunfeld.csv"), :firm => (i -> i .^ 2) => :size)
    for intercept in (true, false)
        @test_throws G.NON_LINEARLY_INDEPENDENT_EXPVARS gsreg("invest value size", panel; estimator = "ols_fe",
            panel_id = :firm, time = :year, intercept = intercept)
    end

    @testset "observations" begin
        @test_throws G.NO_ENOUGH_OBSERVATIONS gsreg("mpg weight length foreign", auto[[1, 2, 60, 70], :]; criteria = :r2adj)
        r = gsreg("mpg weight length", auto[1:4, :]; criteria = :r2adj, method = "qr_64")
        @test stored(r, :nobs) == 4 && isfinite(stored(r, :r2adj))
        @test_throws G.NO_ENOUGH_OBSERVATIONS gsreg("mpg weight length", auto[1:4, :]; criteria = :aicc)
        # the holdout is checked on the rows and the columns that the models use
        wide = hcat(auto, DataFrame([cos.(j .* (1:n)) for j in 1:60], :auto))
        @test stored(gsreg("mpg weight", wide; outsample = 10), :nobs) == n - 10
        sparse = allowmissing(auto)
        sparse.weight[1:50] .= missing
        @test_throws G.OUTSAMPLE_HIGHER_VALUE gsreg("mpg weight", sparse; outsample = 10)
        @test_throws G.OUTSAMPLE_HIGHER_VALUE gsreg("mpg weight", auto; outsample = 100)
    end

    @testset "values" begin
        for value in (NaN, Inf)
            data = copy(auto)
            data.weight[3] = value
            @test_throws "$(G.NON_FINITE_DATA): weight" gsreg("mpg weight length", data)
            @test size(gsreg("mpg length foreign", data).results, 1) == 3     # an unused column is not checked
        end
        @test_throws "$(G.WRONG_DATASET_DATATYPE): make" gsreg("mpg make", transform(auto, :mpg => ByRow(string) => :make))
        @test_throws G.CONSTANT_DEPENDENT_VARIABLE gsreg("mpg weight", transform(auto, :mpg => (v -> fill(0.1, n)) => :mpg))
        @test_throws G.DATA_OVERFLOWS_PRECISION gsreg("mpg weight", transform(auto, :weight => (w -> 100w) => :weight); method = "qr_16")
    end

    @testset "rows without a time or a panel" begin
        panel = stata_data("grunfeld.csv")[:, [:invest, :value, :capital, :firm, :year]]
        fe = (; estimator = "ols_fe", panel_id = :firm, time = :year, residualtests = true, method = "qr_64")
        for empty in ("", missing), column in (4, 5)
            cells = Matrix{Any}(panel)
            cells[7, column] = empty
            r = gsreg("invest value capital", cells; datanames = names(panel), fe...)
            @test isequal(r.results, gsreg("invest value capital", panel[Not(7), :]; fe...).results)
        end

        # without a panel, the row counts for the estimates, but it is not the last period
        dated = allowmissing(transform(auto, :mpg => (v -> 1.0:n) => :t))
        dated.t[5] = missing
        options = (; time = :t, residualtests = true, method = "qr_64")
        r = gsreg("mpg weight", dated; options...)
        @test stored(r, :nobs) == n
        @test stored(r, :weight_b) ≈ stored(gsreg("mpg weight", auto; method = "qr_64"), :weight_b) rtol = 1e-10
        held_out = gsreg("mpg weight", dated; options..., outsample = 1)
        f = textbook_fit(auto.mpg[1:n-1], [auto.weight[1:n-1] ones(n - 1)])
        @test stored(held_out, :rmseout) ≈ abs(auto.mpg[n] - auto.weight[n] * f.b[1] - f.b[2]) rtol = 1e-8
        # Breusch-Godfrey leaves it out, with the first period
        f = textbook_fit(auto.mpg, [auto.weight ones(n)])
        order = [5; 1:4; 6:n]
        rows, lags = order[3:end], order[2:end-1]
        aux = textbook_fit(f.e[rows], [auto.weight[rows] ones(n - 2) f.e[lags]])
        @test stored(r, :corrtest) ≈ ccdf(Chisq(1), (n - 2) * (1 - aux.sse / sum(abs2, f.e[rows]))) rtol = 1e-6
    end

    @testset "a matrix is sorted like a DataFrame" begin
        # the last panel has two rows, in the wrong order
        rows = [1 1; 2 2; 2 1; 1 2; 1 3; 3 2; 3 1]
        @test G.gsregsortrows(rows, [1, 2]) == sortslices(rows, dims = 1)
    end

    @test_throws G.DATANAMES_MISMATCH gsreg("mpg weight", Matrix(auto); datanames = [names(auto); "extra"])
    @test_throws G.DATANAMES_MISMATCH gsreg("a b", Matrix(auto); datanames = ["a", "b", "b", "c"])
    @test_throws G.RESERVED_NAME gsreg("mpg _cons", rename(auto, :weight => :_cons))
end
