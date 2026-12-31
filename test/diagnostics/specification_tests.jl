# Panel specification tests on the Grunfeld data, against Baum (2001).
@testset "panel specification tests" begin
    grunfeld = stata_data("grunfeld.csv")
    for method in ("qr_64", "cho_64", "svd_64", "qr_32")
        r = gsreg("invest value capital", copy(grunfeld); estimator = "ols_fe", panel_id = :firm,
            time = :year, paneltests = true, method = method)
        # F test that all u_i=0: F(3, 74) = 62.09
        @test stored(r, :anovaftest) ≈ 62.09 atol = 5e-3
        # xttest2: chi2(6) = 19.115
        @test stored(r, :bplmtest) ≈ ccdf(Chisq(6), 19.115) rtol = 1e-3
    end

    # Unbalanced: each pair of panels over the periods it shares, which can differ from pair to pair.
    unbalanced = filter([:firm, :year] => (i, t) -> !(i == 1 && t < 1940) && !(i == 3 && t > 1950) && !(i == 4 && t == 1945), grunfeld)
    r = gsreg("invest value capital", unbalanced; estimator = "ols_fe", panel_id = :firm, time = :year,
        paneltests = true, method = "qr_64")
    f = textbook_fit(unbalanced.invest, [unbalanced.value unbalanced.capital (unbalanced.firm .== unique(unbalanced.firm)')])
    residual = Dict(zip(zip(unbalanced.firm, unbalanced.year), f.e))
    statistic = sum((g, h) for g in 1:4 for h in unique(unbalanced.firm)[1:g-1]; init = 0.0) do (g, h)
        firm = unique(unbalanced.firm)[g]
        years = [t for t in 1935:1954 if haskey(residual, (firm, t)) && haskey(residual, (h, t))]
        length(years) * cor([residual[(firm, t)] for t in years], [residual[(h, t)] for t in years])^2
    end
    @test stored(r, :bplmtest) ≈ ccdf(Chisq(6), statistic) rtol = 1e-6

    # Size with independent errors and a different missing period in each panel: near 5%, not 90%.
    Random.seed!(1)
    rejections = map(1:200) do _
        panel = DataFrame(id = repeat(1:10, inner = 24), t = repeat(1:24, outer = 10), y = randn(240), x = randn(240))
        filter!([:id, :t] => (i, t) -> t != 2i, panel)
        stored(gsreg("y x", panel; estimator = "ols_fe", panel_id = :id, time = :t, paneltests = true), :bplmtest) < 0.05
    end
    @test mean(rejections) < 0.15
end
