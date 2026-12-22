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
        # F(1, 72) = 13.13: the Wald F of the robust covariance, here the square of t
        @test stored(r, :F) ≈ 13.13 atol = 5e-3
        @test stored(r, :F) ≈ stored(r, :foreign_t)^2 rtol = rtol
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
        # xtreg, fe vce(cluster) prints the Wald F of the slopes, without the constant
        @test stored(r, :F) ≈ f.b[1:2]' * (V[1:2, 1:2] \ f.b[1:2]) / 2 rtol = 1e-8
        # without ttest the standard errors are not stored, but F is the same
        @test stored(gsreg("invest value capital", copy(grunfeld); fe..., ttest = false, vce = vce, method = "qr_64"), :F) ≈
            stored(r, :F) rtol = 1e-8
    end
    # with fewer clusters than slopes the covariance of the slopes is singular: Stata leaves F out
    two = filter(:firm => in(unique(grunfeld.firm)[1:2]), grunfeld)
    @test isnan(stored(gsreg("invest value capital", two; fe..., vce = "cluster", method = "qr_64"), :F))

    @testset "large covariates, $method" for method in ("svd_32", "svd_16", "qr_16")
        # SVD in low precision with a covariate a hundred times longer than the constant, and the
        # bread of the sandwich, whose entries overflow Float16
        rng = MersenneTwister(4)
        data = DataFrame(x = 10 .* randn(rng, 1000), z = randn(rng, 1000))
        data.y = 1 .+ 0.1 .* data.x .+ data.z .+ randn(rng, 1000)
        rtol = endswith(method, "32") ? 1e-4 : 2e-2
        for vce in (nothing, "robust")
            r = gsreg("y x z", data; ttest = true, vce = vce, method = method)
            exact = gsreg("y x z", data; ttest = true, vce = vce, method = "qr_64")
            @test stored(r, :x_bstd) ≈ stored(exact, :x_bstd) rtol = rtol
            @test stored(r, :x_b) ≈ stored(exact, :x_b) rtol = rtol
        end
    end
    @testset "classical standard errors in Float16, $method" for method in ("qr_16", "svd_16")
        # with a covariate of sd 1000 the squares of the entries of R⁻¹ underflowed Float16: se = 0, t = Inf.
        # The data are rounded to Float16 first, so that only the arithmetic differs from qr_64.
        rng = MersenneTwister(9)
        data = DataFrame(x = Float64.(Float16.(1000 .* randn(rng, 200))), z = Float64.(Float16.(randn(rng, 200))))
        data.y = Float64.(Float16.(1 .+ 0.001 .* data.x .+ data.z .+ randn(rng, 200)))
        r = gsreg("y x z", data; ttest = true, method = method)
        @test stored(r, :x_bstd) ≈ stored(gsreg("y x z", data; ttest = true, method = "qr_64"), :x_bstd) rtol = 1e-2
    end
    # svd_32 fits as qr_64 when a covariate is in the millions; factoring the columns as they are lost
    # the fifth digit of sse, 1043.688 against 1043.676
    w, z = randn(MersenneTwister(3), 1000) .* 1e6, randn(MersenneTwister(7), 1000)
    data = DataFrame(w = w, z = z, y = 1 .+ w ./ std(w) .+ 0.2 .* z .+ randn(MersenneTwister(8), 1000))
    svd32, qr64 = gsreg("y w z", data; method = "svd_32"), gsreg("y w z", data; method = "qr_64")
    @test svd32.bestresult[svd32.header[:index]] == qr64.bestresult[qr64.header[:index]]
    @test stored(svd32, :sse) ≈ stored(qr64, :sse) rtol = 1e-6
end
