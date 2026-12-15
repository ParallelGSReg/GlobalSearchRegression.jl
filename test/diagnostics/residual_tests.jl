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
