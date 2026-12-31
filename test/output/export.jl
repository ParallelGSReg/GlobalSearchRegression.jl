# The two CSV files: every model, and the best one.
@testset "export" begin
    auto = stata_data("auto.csv")
    mktempdir() do dir
        for (file, best) in (("results.csv", "results_OBM.csv"), ("results.txt", "results_OBM.txt"), ("results", "results_OBM"))
            r = gsreg("mpg weight length", auto; resultscsv = joinpath(dir, file))
            rows = readdlm(joinpath(dir, file), ',')
            best_rows = readdlm(joinpath(dir, best), ',')
            @test size(rows, 1) == 4
            @test size(best_rows, 1) == 2
            @test Symbol.(rows[1, :]) == sort(collect(keys(r.header)); by = name -> r.header[name])
            @test best_rows[2, :] == rows[r.bestmodelindex+1, :]
        end
    end
end
