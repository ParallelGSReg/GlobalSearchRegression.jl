# The ways to write the equation, and the names it accepts.
@testset "equation" begin
    auto = stata_data("auto.csv")
    covariates(r) = filter(!=(:_cons), r.expvars)
    fit(equation, data = auto; kw...) = gsreg(equation, data; kw...)

    expected = fit("mpg weight length").results
    for equation in ("mpg, weight, length", " mpg  weight length ", "mpg,weight,length", "mpg ~ weight + length ",
            "mpg~weight+length", ["mpg", "weight", "length"], [:mpg, :weight, :length], [:mpg, :weight, :length, :weight])
        @test isequal(fit(equation).results, expected)
        @test isequal(fit(equation, Matrix(auto); datanames = names(auto)).results, expected)
    end

    @testset "wildcards" begin
        @test covariates(fit("mpg *")) == [:weight, :length, :foreign]
        @test covariates(fit("mpg ~ .")) == [:weight, :length, :foreign]
        @test covariates(fit("mpg wei*")) == [:weight]
        @test covariates(fit("mpg foreign l*")) == [:foreign, :length]
        long = rename(auto, :weight => :weight_in_pounds)     # longer than the name `mpg`
        @test covariates(fit("mpg weight_in*", long)) == [:weight_in_pounds]
        # the panel identifier is absorbed by the fixed effects, so a wildcard leaves it out
        panel = stata_data("grunfeld.csv")[:, [:invest, :firm, :value, :capital, :year]]
        r = fit("invest *", panel; estimator = "ols_fe", panel_id = "firm", time = "year", method = "qr_64")
        @test covariates(r) == [:value, :capital, :year]
    end

    @testset "covariate named $name" for name in ("gdp.pc", "log_bank", "x_total", "sd_bstd", "año", "nobs")
        renamed = rename(auto, :weight => Symbol(name))
        r = fit("mpg $name length", renamed; ttest = true, method = "qr_64")
        plain = fit("mpg weight length", auto; ttest = true, method = "qr_64")
        @test isequal(r.results, plain.results)
        for suffix in ("_b", "_bstd", "_t")
            @test r.header[Symbol(name, suffix)] == plain.header[Symbol("weight", suffix)]
        end
    end

    unknown = GlobalSearchRegression.SELECTED_VARIABLES_DOES_NOT_EXISTS
    @test_throws "$unknown: z*" fit("mpg z*")
    @test_throws "$unknown: price" fit("mpg weight price")
    @test_throws GlobalSearchRegression.NO_COVARIATES fit("mpg")
    @test_throws GlobalSearchRegression.VARIABLES_NOT_VALID_OR_NOT_DEFINED fit("")
    @test_throws GlobalSearchRegression.DATANAMES_REQUIRED fit("mpg weight", Matrix(auto))
end
