# Standard errors against published Stata output and the textbook formulas.
@testset "standard errors" begin
    auto = stata_data("auto.csv")
    auto.gpmw = 1 ./ auto.mpg ./ auto.weight .* 1e5
    grunfeld = stata_data("grunfeld.csv")
    fe = (; estimator = "ols_fe", panel_id = :firm, time = :year, ttest = true)

    @testset "$method" for method in ("qr_64", "cho_64", "svd_64", "qr_32", "cho_32")
        # the published numbers have 6 to 7 digits
        rtol = endswith(method, "64") ? 1e-5 : 1e-4
        # regress gpmw foreign
        r = gsreg("gpmw foreign", auto; ttest = true, method = method)
        @test stored(r, :foreign_bstd) ≈ 0.0549487 rtol = rtol
        # regress gpmw foreign, vce(robust)
        r = gsreg("gpmw foreign", auto; ttest = true, vce = "robust", method = method)
        @test stored(r, :foreign_b) ≈ 0.2461526 rtol = rtol
        @test stored(r, :foreign_bstd) ≈ 0.0679238 rtol = rtol
        @test stored(r, :_cons_bstd) ≈ 0.0234535 rtol = rtol
        @test stored(r, :foreign_t) ≈ 3.62 atol = 5e-3
        # xtreg i f c if firm != 2, fe (Baum 2001)
        r = gsreg("invest value capital", copy(grunfeld); fe..., method = method)
        @test stored(r, :value_b) ≈ 0.1065863 rtol = rtol
        @test stored(r, :capital_b) ≈ 0.3474248 rtol = rtol
        @test stored(r, :value_bstd) ≈ 0.0179505 rtol = rtol
        @test stored(r, :capital_bstd) ≈ 0.027327 rtol = rtol
        @test stored(r, :_cons_bstd) ≈ 38.467 rtol = rtol
        @test stored(r, :F) ≈ 147.01 rtol = 1e-4
        # sigma_e: the residuals have 80 - 4 - 2 degrees of freedom
        @test stored(r, :rmse) ≈ sqrt(stored(r, :sse) / 74) rtol = rtol
    end

    # Cluster formula of [R] regress. On Stata's regsmpl and nlswork data (28,000 rows, too large to
    # keep here) it reproduces `regress, vce(cluster idcode)` and `xtreg, fe vce(robust)`.
    within(v) = v .- [mean(v[grunfeld.firm .== i]) for i in grunfeld.firm] .+ mean(v)
    X = [within(grunfeld.value) within(grunfeld.capital) ones(80)]
    f = textbook_fit(within(grunfeld.invest), X)
    V = f.XtX_inv * cluster_meat(X, f.e, grunfeld.firm) * f.XtX_inv * (4 / 3) * (79 / 77)
    for vce in ("cluster", "robust")
        r = gsreg("invest value capital", copy(grunfeld); fe..., vce = vce, method = "qr_64")
        @test stored(r, :value_bstd) ≈ sqrt(V[1, 1]) rtol = 1e-8
        @test stored(r, :capital_bstd) ≈ sqrt(V[2, 2]) rtol = 1e-8
    end
end
