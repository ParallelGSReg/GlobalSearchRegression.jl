# Shared by the result tests: published data and a textbook least-squares fit.
using LinearAlgebra, Distributions, DelimitedFiles, DataFrames, Random

stata_data(name) = DataFrame(readdlm(joinpath(@__DIR__, "stata", name), ',', Float64, header = true)[1],
    Symbol.(split(readline(joinpath(@__DIR__, "stata", name)), ',')))

"Value of column `name` for the model in row `row`."
stored(result, name, row = size(result.results, 1)) = result.results[row, result.header[name]]

"Least squares by the normal equations, written independently of the package."
function textbook_fit(y, X)
    XtX_inv = inv(X' * X)
    b = XtX_inv * (X' * y)
    e = y - X * b
    return (; b, e, XtX_inv, sse = e' * e)
end

"The sum over clusters of the outer products of their scores."
function cluster_meat(X, e, ids)
    return sum(unique(ids)) do id
        score = X[ids .== id, :]' * e[ids .== id]
        score * score'
    end
end
