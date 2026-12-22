# The criteria of every model against their formulas, and the order they produce.
@testset "selection criteria" begin
    auto = stata_data("auto.csv")
    in_sample = [:r2adj, :bic, :aic, :aicc, :cp, :rmse, :sse]
    subsets = [[:weight], [:length], [:weight, :length], [:foreign], [:weight, :foreign], [:length, :foreign],
        [:weight, :length, :foreign]]

    @testset "formulas, intercept = $intercept" for intercept in (true, false)
        r = gsreg("mpg weight length foreign", auto; criteria = in_sample, intercept = intercept, method = "qr_64")
        design(names) = Matrix(hcat(auto[:, names], DataFrame(_cons = ones(74))[:, intercept ? [1] : Int[]]))
        full = textbook_fit(auto.mpg, design(last(subsets)))
        s2 = full.sse / (74 - 3 - intercept)
        total = sum(abs2, auto.mpg .- intercept * mean(auto.mpg))
        for (row, names) in enumerate(subsets)
            sse = textbook_fit(auto.mpg, design(names)).sse
            k = length(names) + intercept
            log_likelihood = -74 / 2 * (log(2π) + log(sse / 74) + 1)
            r2 = 1 - sse / total
            @test stored(r, :sse, row) ≈ sse rtol = 1e-8
            @test stored(r, :r2, row) ≈ r2 rtol = 1e-8
            @test stored(r, :r2adj, row) ≈ 1 - (1 - r2) * (74 - intercept) / (74 - k) rtol = 1e-8
            @test stored(r, :F, row) ≈ (r2 / length(names)) / ((1 - r2) / (74 - k)) rtol = 1e-6
            @test stored(r, :rmse, row) ≈ sqrt(sse / (74 - k)) rtol = 1e-8
            @test stored(r, :aic, row) ≈ -2 * log_likelihood + 2 * k rtol = 1e-8
            @test stored(r, :aicc, row) ≈ -2 * log_likelihood + 2 * k + 2 * k * (k + 1) / (74 - k - 1) rtol = 1e-8
            @test stored(r, :bic, row) ≈ -2 * log_likelihood + k * log(74) rtol = 1e-8
            @test stored(r, :cp, row) ≈ sse / s2 - 74 + 2 * k rtol = 1e-6
        end
    end

    # The AICc correction of estat ic is 2 df (df + 1) / (N - df - 1): 1.8461 in the manual's example,
    # with N = 87 and df = 8. For regress mpg weight foreign, df = 3 and N = 74.
    r = gsreg("mpg weight foreign", auto; criteria = [:aic, :aicc], method = "qr_64")
    @test stored(r, :aicc) - stored(r, :aic) ≈ 2 * 3 * 4 / (74 - 3 - 1) rtol = 1e-8
    # Root MSE of regress mpg weight foreign
    @test stored(gsreg("mpg weight foreign", auto), :rmse) ≈ 3.4071 atol = 5e-5
    # regress weight length, noconstant: Root MSE = 451.68, F(1, 73) = 3450.13, R2 = 0.9793, adjusted R2 = 0.9790
    r = gsreg("weight length", auto; intercept = false, criteria = [:r2adj])
    @test stored(r, :F) ≈ 3450.13 atol = 5e-2
    @test stored(r, :r2) ≈ 0.9793 atol = 5e-5
    @test stored(r, :r2adj) ≈ 0.9790 atol = 5e-5
    @test stored(r, :rmse) ≈ 451.68 atol = 5e-3

    @testset "order" begin
        # with outsample, rmseout is reported but only the requested criteria rank the models
        r = gsreg("mpg weight length foreign", auto; criteria = [:aic], outsample = 10)
        @test r.criteria == [:aic]
        @test all(isfinite, r.results[:, r.header[:rmseout]])
        @test argmax(r.results[:, r.header[:order]]) == argmin(r.results[:, r.header[:aic]])
        # the default with outsample is still rmseout
        @test gsreg("mpg weight length", auto; outsample = 10).criteria == [:rmseout]
        # a single Symbol is a criterion, and the vector of the caller is left alone
        @test gsreg("mpg weight length", auto; criteria = :bic).criteria == [:bic]
        criteria = [:bic]
        gsreg("mpg weight length", auto; criteria = criteria, outsample = 10)
        @test criteria == [:bic]
        @test_throws GlobalSearchRegression.INVALID_CRITERIA gsreg("mpg weight", auto; criteria = [:foo])
        # a single model has nothing to be compared with
        r = gsreg("mpg weight", auto; modelavg = true)
        @test stored(r, :order) == 0
        @test r.average[r.header[:weight_b]] ≈ stored(r, :weight_b)
        @test isnan(r.average[r.header[:sse]])      # not averaged, and not uninitialized memory
        r = gsreg("mpg weight length", auto; modelavg = true, intercept = false)
        @test isfinite(r.average[r.header[:weight_b]])
    end

    @testset "half precision" begin
        # more models and larger sums than Float16 can count
        n, k = 3000, 12
        X = [sin(i * j) + cos(i + j^2) for i in 1:n, j in 1:k]
        data = DataFrame(X, :auto)
        data.y = 500 .* X[:, 1] .- 300 .* X[:, 5] .+ 800 .* sin.((1:n) .^ 2)
        equation = "y " * join(("x$j" for j in 1:k), " ")
        half, double = gsreg(equation, data; method = "qr_16"), gsreg(equation, data; method = "qr_64")
        @test size(half.results, 1) == 2^k - 1
        @test half.results[:, half.header[:index]] == 1:2^k-1
        @test all(isfinite, half.results[:, half.header[:order]])
        @test half.bestresult[half.header[:sse]] ≈ double.bestresult[double.header[:sse]] rtol = 1e-2
    end
end
