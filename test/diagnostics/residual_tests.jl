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
end
