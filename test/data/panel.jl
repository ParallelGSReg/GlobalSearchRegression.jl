# Fixed-effects data preparation: holdout, panel identifiers, gaps in time and input types.
@testset "panel data" begin
    grunfeld = stata_data("grunfeld.csv")
    fe = (; estimator = "ols_fe", panel_id = :firm, time = :year, ttest = true, method = "qr_64")
    tests = (; residualtests = true, paneltests = true)
    equation = "invest value capital"
    reference = gsreg(equation, grunfeld; fe..., tests...)
    same(r) = isapprox(r.results, reference.results; nans = true, rtol = 1e-8)

    @testset "outsample = $held_out" for held_out in (1, 3)
        # least squares with a dummy variable per firm, on every year but the last ones
        r = gsreg(equation, grunfeld; fe..., outsample = held_out)
        estimation = filter(:year => <=(1954 - held_out), grunfeld)
        holdout = filter(:year => >(1954 - held_out), grunfeld)
        design(d) = [d.value d.capital (d.firm .== unique(grunfeld.firm)')]
        f = textbook_fit(estimation.invest, design(estimation))
        @test stored(r, :nobs) == 80 - 4 * held_out
        @test stored(r, :value_b) ≈ f.b[1] rtol = 1e-8
        @test stored(r, :capital_b) ≈ f.b[2] rtol = 1e-8
        @test stored(r, :value_bstd) ≈ sqrt(f.XtX_inv[1, 1] * f.sse / (80 - 4 * held_out - 6)) rtol = 1e-8
        @test stored(r, :rmseout) ≈ sqrt(sum(abs2, holdout.invest - design(holdout) * f.b) / nrow(holdout)) rtol = 1e-8

        # the estimates and the tests use only the estimation sample
        options = (; fe..., tests..., criteria = [:aic])
        r = gsreg(equation, grunfeld; options..., outsample = held_out)
        short = gsreg(equation, estimation; options...)
        for name in keys(short.header)
            @test stored(r, name) ≈ stored(short, name) rtol = 1e-8
        end
    end
    @test_throws GlobalSearchRegression.OUTSAMPLE_PANEL_HIGHER_VALUE gsreg(equation, grunfeld; fe..., outsample = 19)

    @testset "identifiers and input types" begin
        for relabel in (id -> 1000 - 7id, id -> "firm $id")
            panel = transform(grunfeld, :firm => ByRow(relabel) => :firm)
            r = gsreg(equation, panel; fe..., tests...)
            @test isapprox(stored(r, :value_b), stored(reference, :value_b); rtol = 1e-8)
            for test in (:hettest, :corrtest, :anovaftest, :bplmtest)
                @test stored(r, test) ≈ stored(reference, test) rtol = 1e-6
            end
        end
        for T in (Float64, Any, Union{Missing, Float64})
            @test same(gsreg(equation, Matrix{T}(grunfeld); datanames = names(grunfeld), fe..., tests...))
        end
        # the time variable can also be a covariate
        @test isfinite(stored(gsreg("invest value year", grunfeld; fe...), :year_b))
    end

    @testset "row order" begin
        shuffled = grunfeld[sortperm(sin.(1:80)), :]
        before = copy(shuffled)
        @test same(gsreg(equation, shuffled; fe..., tests...))
        @test shuffled == before                  # the caller's data is not sorted in place
        gsreg("invest value", shuffled; time = :year)
        @test shuffled == before
    end

    @testset "periods" begin
        # a gap breaks the differences and the lags of xtserial; every second year does not
        biennial = transform(grunfeld, :year => ByRow(t -> 2t) => :year)
        @test same(gsreg(equation, biennial; fe..., tests...))
        gap = filter([:firm, :year] => (i, t) -> !(i == 3 && t == 1940), grunfeld)
        differences, ids, has_lag = GlobalSearchRegression.firstdiff_transformation(
            Matrix(gap[:, [:invest]]), Int.(gap.firm), Int.(gap.year))
        @test size(differences, 1) == 4 * 19 - 2
        @test count(has_lag) == 4 * 18 - 3
        # times that are not whole numbers cannot show a period that every panel misses
        text = transform(grunfeld, :year => ByRow(string) => :year)
        @test_throws GlobalSearchRegression.TIME_NOT_INTEGER gsreg(equation, text; fe..., residualtests = true)
        @test isfinite(stored(gsreg(equation, text; fe..., paneltests = true), :bplmtest))
        # NaN in the time or the panel stops, as in the covariates
        for column in (:year, :firm)
            broken = copy(grunfeld)
            broken[10, column] = NaN
            @test_throws GlobalSearchRegression.NON_FINITE_DATA gsreg(equation, broken; fe...)
        end
        repeated = vcat(grunfeld, grunfeld[1:1, :])
        @test_throws GlobalSearchRegression.REPEATED_TIME_IN_PANEL gsreg(equation, repeated; fe..., tests...)
    end

    @testset "without an intercept, vce = $vce" for vce in (nothing, "cluster")
        # xtreg, fe always has a constant: leaving it out changes nothing else
        with = gsreg(equation, grunfeld; fe..., vce = vce)
        without = gsreg(equation, grunfeld; fe..., vce = vce, intercept = false)
        for name in (:value_b, :capital_b, :value_bstd, :capital_bstd, :r2, :F, :sse)
            @test stored(without, name) ≈ stored(with, name) rtol = 1e-8
        end
    end
end
