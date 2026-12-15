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
end
