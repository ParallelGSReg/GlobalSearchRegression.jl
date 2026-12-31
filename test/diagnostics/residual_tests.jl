# Residual tests: p-values against published Stata output or the defining formula.
@testset "residual tests" begin
    grunfeld = stata_data("grunfeld.csv")
    grunfeld.firm = indexin(grunfeld.firm, unique(grunfeld.firm))
    r = gsreg("invest value capital", copy(grunfeld); estimator = "ols_fe", panel_id = :firm, time = :year,
        residualtests = true, method = "qr_64")
    # xttest3: chi2(4) = 279.13 (Baum 2001)
    @test stored(r, :hettest) ≈ ccdf(Chisq(4), 279.13) rtol = 1e-2

    # xtserial: regress D.y D.x, noconstant; then test that the residuals' lag coefficient is -0.5,
    # with standard errors clustered by panel.
    d(v) = reduce(vcat, diff(v[grunfeld.firm .== i]) for i in unique(grunfeld.firm))
    u = textbook_fit(d(grunfeld.invest), [d(grunfeld.value) d(grunfeld.capital)]).e
    e = reshape(u, 19, 4)
    y, X, ids = vec(e[2:end, :]), reshape(vec(e[1:end-1, :]), :, 1), repeat(1:4, inner = 18)
    f = textbook_fit(y, X)
    V = f.XtX_inv * cluster_meat(X, f.e, ids) * f.XtX_inv * (4 / 3)
    @test stored(r, :corrtest) ≈ ccdf(FDist(1, 3), (f.b[1] + 0.5)^2 / V[1]) rtol = 1e-6

    # White test (special form): n times the centered R² of e² on ŷ, ŷ² and a constant
    auto = stata_data("auto.csv")
    r = gsreg("mpg weight foreign", auto; residualtests = true, method = "qr_64")
    X = [auto.weight auto.foreign ones(74)]
    f = textbook_fit(auto.mpg, X)
    yhat, e2 = X * f.b, f.e .^ 2
    aux = textbook_fit(e2, [yhat .^ 2 yhat ones(74)])
    @test stored(r, :hettest) ≈ ccdf(Chisq(2), 74 * (1 - aux.sse / sum(abs2, e2 .- mean(e2)))) rtol = 1e-6

    @testset "White test, $method" for method in ("qr_64", "cho_64", "svd_64", "qr_32", "cho_32")
        white(equation, data) = stored(gsreg(equation, data; residualtests = true, method = method), :hettest)
        rtol = endswith(method, "64") ? 1e-6 : 1e-2
        # a single dummy gives two fitted values: the test has one degree of freedom
        f = textbook_fit(auto.mpg, [auto.foreign ones(74)])
        aux = textbook_fit(f.e .^ 2, [auto.foreign ones(74)])
        r2 = 1 - aux.sse / sum(abs2, f.e .^ 2 .- mean(f.e .^ 2))
        @test white("mpg foreign", auto) ≈ ccdf(Chisq(1), 74 * r2) rtol = rtol
        # adding a constant to the dependent variable does not change the residuals
        shifted = transform(auto, :mpg => (v -> v .+ 1000) => :mpg)
        @test white("mpg weight foreign", shifted) ≈ white("mpg weight foreign", auto) rtol = 10rtol
    end
    # the fitted values do not vary: there is nothing to test
    constant = transform(auto, :mpg => (v -> one.(v)) => :one)
    @test isnan(stored(gsreg("mpg one", constant; intercept = false, residualtests = true), :hettest))

    @testset "covariates that the auxiliary regressions lose, $method" for method in ("qr_64", "cho_64", "svd_64")
        # identified in levels, but always zero in the differences: they only change across the gap
        fe = (; estimator = "ols_fe", panel_id = :firm, time = :year, residualtests = true, method = method)
        gap = transform(filter(:year => !=(1945), grunfeld), [:firm, :year] => ByRow((i, t) -> i > 2 && t > 1945) => :after)
        r = gsreg("invest value after", gap; fe...)
        alone = gsreg("invest value", gap; fe...)
        @test stored(r, :corrtest) ≈ stored(alone, :corrtest) rtol = 1e-6
        # and a dummy for the first period, the one that Breusch-Godfrey leaves out
        dated = transform(auto, :mpg => (v -> 1:74) => :t, :mpg => (v -> (1:74) .== 1) => :first)
        r = gsreg("mpg weight first", dated; time = :t, residualtests = true, method = method)
        @test 0 < stored(r, :corrtest) < 1
    end

    @testset "residuals in the billions, $method" for method in ("qr_32", "cho_32")
        # the fourth powers and the squared squares of the residuals overflow Float32
        rng = MersenneTwister(2)
        cross = DataFrame(x = randn(rng, 300))
        cross.y = (1 .+ cross.x .+ randn(rng, 300)) .* 1e9
        panel = DataFrame(id = repeat(1:10, inner = 30), t = repeat(1:30, 10), x = randn(rng, 300))
        panel.y = (1 .+ panel.x .+ randn(rng, 300) .* panel.id) .* 3e9
        fe = (; estimator = "ols_fe", panel_id = :id, time = :t)
        for (data, options) in ((cross, (;)), (panel, fe))
            r = gsreg("y x", data; options..., residualtests = true, method = method)
            exact = gsreg("y x", data; options..., residualtests = true, method = "qr_64")
            for test in (:normtest, :hettest)
                @test stored(r, test) ≈ stored(exact, test) rtol = 1e-2 atol = 1e-12
            end
        end
    end

    # a panel with a small variance is tested whatever the size of the others: four panels with errors
    # of sd 1, and one of sd 2000 that does not move the slope
    rng = MersenneTwister(6)
    panels = DataFrame(id = repeat(1:5, inner = 20), t = repeat(1:20, 5), x = randn(rng, 100))
    panels.x[panels.id .== 5] .= 0
    panels.y = panels.x .+ randn(rng, 100) .* [1, 1, 1, 1, 2000][panels.id]
    f = textbook_fit(panels.y, [panels.x (panels.id .== (1:5)')])
    wald = sum(1:5) do i
        e2 = f.e[panels.id .== i] .^ 2
        (mean(e2) - f.sse / 100)^2 / (sum(abs2, e2 .- mean(e2)) / 20 / 19)
    end
    r = gsreg("y x", panels; estimator = "ols_fe", panel_id = :id, time = :t, residualtests = true, method = "qr_64")
    @test stored(r, :hettest) ≈ ccdf(Chisq(5), wald) rtol = 1e-6 atol = 1e-300
    @test stored(r, :hettest) < 1e-10      # skipping the four small panels gave 0.37

    @testset "Breusch-Godfrey with gaps" begin
        # er[t] on the covariates and er[t - 1], over the rows whose previous period is in the sample
        rng = MersenneTwister(5)
        u = accumulate((a, ε) -> 0.6a + ε, randn(rng, 60))
        series = DataFrame(t = 1:60, x = randn(rng, 60))
        series.y = allowmissing(series.x .+ u)
        series.y[[20, 41]] .= missing      # two rows dropped: the rows after them have no lag
        kept = filter(:y => !ismissing, series)
        fit = textbook_fit(Float64.(kept.y), [kept.x ones(58)])
        lagged = [i for i in 2:58 if kept.t[i] - kept.t[i - 1] == 1]
        aux = textbook_fit(fit.e[lagged], [kept.x[lagged] ones(length(lagged)) fit.e[lagged .- 1]])
        statistic = length(lagged) * (1 - aux.sse / sum(abs2, fit.e[lagged]))
        r = gsreg("y x", series; time = :t, residualtests = true, method = "qr_64")
        @test length(lagged) == 55
        @test stored(r, :corrtest) ≈ ccdf(Chisq(1), statistic) rtol = 1e-6
        # without the time of the dropped rows, the gap is still there
        @test stored(gsreg("y x", series[[1:19; 21:40; 42:60], :]; time = :t, residualtests = true, method = "qr_64"), :corrtest) ≈
            stored(r, :corrtest) rtol = 1e-6
        # every second row dropped: no row has a lag, and there is nothing to test
        series.y[2:2:end] .= missing
        @test isnan(stored(gsreg("y x", series; time = :t, residualtests = true), :corrtest))
        # times that are not whole numbers order the rows, and a dropped row still leaves a gap
        text = transform(series, :t => ByRow(t -> string(1000 + t)) => :t)
        @test isnan(stored(gsreg("y x", text; time = :t, residualtests = true), :corrtest))
    end

    # xttest3 skips the panels with one or two observations, but counts them in the degrees of freedom
    for extra in (1, 2)
        added = DataFrame(firm = 9, year = 1:extra, invest = [5.0, 90.0][1:extra], value = [30.0, 10.0][1:extra], capital = [1.0, 7.0][1:extra])
        panel = vcat(grunfeld, added)
        design = [panel.value panel.capital (panel.firm .== unique(panel.firm)')]
        f = textbook_fit(panel.invest, design)
        wald = sum(1:4) do i
            e2 = f.e[panel.firm .== i] .^ 2
            (mean(e2) - f.sse / nrow(panel))^2 / (sum(abs2, e2 .- mean(e2)) / 20 / 19)
        end
        r = gsreg("invest value capital", panel; estimator = "ols_fe", panel_id = :firm, time = :year,
            residualtests = true, method = "qr_64")
        @test stored(r, :hettest) ≈ ccdf(Chisq(5), wald) rtol = 1e-5
    end
end
