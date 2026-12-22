"""
Makes a SharedArray with `make`. SharedArrays names its memory with the global random number
generator, which Random.seed! and each @testset reset, so a search can draw the name of an earlier
one. On Windows that memory lives until the garbage collector frees it in every process, and mapping
it with another size is refused: then one draw moves the generator, and the next name is another.
"""
function shared_array(make)
    for _ in 1:99
        try
            return make()
        catch problem
            (Sys.iswindows() && problem isa SystemError) || rethrow()
            rand()
        end
    end
    return make()
end

"""
Data preparation for inner loop in core.gsreg_single_proc_result!() function
"""
@inline function GSPR_data_preparation(order, data, fixedvars, fixedvars_colnum, intercept, in_sample_mask, panel_id, panel_id_column, outsample, id_count)
    depvar_out, expvars_out = nothing, nothing
    cols = get_selected_cols(order)
    data_cols_num = size(data, 2)
    if fixedvars !== nothing
        cols = append!(cols, fixedvars_colnum)
    elseif intercept
        append!(cols, data_cols_num)
    end
    depvar_data = @view(data[in_sample_mask, 1])
    expvars_data = @view(data[in_sample_mask, cols])
    if panel_id !== nothing
        panel_id_column = @view(panel_id_column[in_sample_mask])
    end
    nobs = size(depvar_data, 1)
    ncoef = size(expvars_data, 2)
    if outsample > 0
        depvar_out = @view(data[.!in_sample_mask, 1])
        expvars_out = @view(data[.!in_sample_mask, cols])
    end
    # The within transformation also absorbs one mean per panel (one of them is the intercept)
    absorbed = panel_id === nothing ? 0 : id_count - intercept
    df_e = nobs - ncoef - absorbed
    return depvar_data, expvars_data, nobs, ncoef, panel_id_column, depvar_out, expvars_out, cols, df_e
end

"""
Aggregation of main estimation instructions for inner loop in core.gsreg_single_proc_result!() function V(1) : VCE_CLUSTER === NOTHING && VCE_ROBUST === NOTHING
"""
@inline function GSPR_main_estimation_block(depvar_data, expvars_data, depvar_out, expvars_out, nobs, ncoef, met, ttest, outsample, vce, panel_id_column, df_e, intercept)
    bstd, rmseout = nothing, nothing
    b, er, fact = ols(depvar_data, expvars_data, met)
    er = eltype(er) == Float16 ? Float32.(er) : er  # squares and sums of residuals overflow Float16
    er2 = er .^ 2                           # squared errors
    sse = sum(abs2 ∘ Float64, er)           # residual sum of squares
    var_er = var(er)                      # variance of residuals
    rmse = sqrt(sse / df_e)                 # root mean squared error, as the Root MSE of regress and the sigma_e of xtreg, fe
    ybar = intercept || panel_id_column !== nothing ? sum(Float64, depvar_data) / nobs : 0.0
    r2 = 1 - sse / sum(y -> abs2(y - ybar), depvar_data) # R-squared; uncentered without a constant, as regress, noconstant
    slopes = ncoef - intercept              # the constant, the last column, is not tested by F
    F = (r2 / slopes) / ((1 - r2) / df_e)
    if vce !== nothing
        if panel_id_column !== nothing
            # xtreg, fe: vce(robust) is vce(cluster panelvar)
            # and it counts the constant even if the model has none
            covariance = clustered_covariance(expvars_data, er, panel_id_column, fact, met, !intercept)
            # with fewer clusters than tested coefficients, the covariance of the slopes is singular
            F = slopes < length(unique(panel_id_column)) ? wald_f(b, covariance, slopes) : NaN
        else
            covariance = robust_covariance(expvars_data, er, fact, met)
            F = wald_f(b, covariance, slopes)
        end
        if ttest
            bstd = sqrt.(diag(covariance))
        end
    elseif ttest
        bstd = compute_beta_std(fact, met, sse, df_e, ncoef)
    end
    if outsample > 0
        erout = depvar_out - expvars_out * b          # out-of-sample residuals
        sseout = sum(abs2 ∘ Float64, erout)           # residual sum of squares
        rmseout = sqrt(sseout / size(erout, 1))       # root mean squared error
    end
    return b, er, er2, sse, var_er, rmse, r2, F, bstd, rmseout
end

"""
The Wald F that the coefficients other than the constant are zero, from the covariance of the
coefficients: the F that regress and xtreg, fe print with vce(robust) or vce(cluster).
"""
function wald_f(b, covariance, slopes)
    coefficients = Float64.(b[1:slopes])
    factorization = cholesky(Symmetric(covariance[1:slopes, 1:slopes]); check = false)
    issuccess(factorization) || return NaN
    return dot(coefficients, factorization \ coefficients) / slopes
end


"""
Code for residual tests in inner loop in core.gsreg_single_proc_result!() function
"""
function GSPR_residual_tests(residualtests, panel_id, cols, intercept, has_lag, datadiff, panel_id_columndiff, er, expvars_data, b, er2, met, nobs, id_count, panel_id_column,var_er, time)
    jbtest, wtest, panelwtest, bgtest, wootest = nothing, nothing, nothing, nothing, nothing
    if residualtests !== nothing && residualtests
        # In Float32 the fourth powers and the squared squares of residuals in the billions overflow
        er = Float64.(er)
        er2 = er .^ 2
        # Normality test
        # jbtest
        m1 = sum(er) / nobs
        m2 = sum((er .- m1) .^ 2) / nobs
        m3 = sum((er .- m1) .^ 3) / nobs
        m4 = sum((er .- m1) .^ 4) / nobs
        b1 = (m3 / m2^(3 / 2))^2
        b2 = (m4 / m2^2)
        statistic = nobs * b1 / 6 + nobs * (b2 - 3)^2 / 24
        d = Chisq(2.0)
        jbtest = 1 .- cdf(d, statistic)

        if panel_id === nothing
            # Standard White heteroskedasticity test
            # e² on the fitted values and their squares, centered and scaled so that both can be told apart
            ŷ = Float64.(expvars_data) * Float64.(b)
            spread = std(ŷ)
            z = spread > 1e-12 * abs(mean(ŷ)) ? (ŷ .- mean(ŷ)) ./ spread : zero(ŷ)
            residw, rankw = ols_small(er2, [z .^ 2 z ones(nobs)])
            rsqw = 1 - dot(residw, residw) / sum(abs2, er2 .- mean(er2)) # the regression has a constant: centered R^2
            # with two fitted values, as with a single dummy, the square adds nothing: one degree of freedom
            wtest = rankw > 1 ? ccdf(Chisq(rankw - 1), nobs * rsqw) : NaN
            if time !== nothing
                # Breusch-Godfrey serial correlation test
                lag = 1
                # the rows whose previous period is in the sample: not the first one, nor the rows after
                # a gap or without a time
                dated = findall(has_lag)
                if length(dated) > size(expvars_data, 2) + lag
                    regmatbg = [expvars_data[dated, :] er[dated .- lag]]
                    residbg, _ = ols_small(er[dated], regmatbg)
                    rsqbg = 1 - dot(residbg, residbg) / dot(er[dated], er[dated]) # uncentered R^2
                    statisticbg = length(dated) * rsqbg
                    bgtest = ccdf(Chisq(lag), statisticbg)
                else
                    bgtest = NaN
                end
            end
        else
            # Panel heteroskedasticity test (Wald statistic - based on Stata xttest3 package)
            counts = zeros(Int, id_count)
            variances = zeros(id_count)     # ML variance of each panel
            spreads = zeros(id_count)       # and the variance of that estimate
            for i in 1:nobs
                counts[panel_id_column[i]] += 1
                variances[panel_id_column[i]] += er2[i]
            end
            variances ./= counts
            for i in 1:nobs
                spreads[panel_id_column[i]] += (er2[i] - variances[panel_id_column[i]])^2
            end
            spreads ./= counts .* (counts .- 1)
            pooled_variance = sum(abs2, er .- sum(er) / nobs) / nobs
            # the squared residuals of a panel with one or two observations, or whose residuals are
            # all the same size, do not vary: xttest3 skips it. Each panel against its own variance,
            # so that the size of the others does not hide it.
            tested = [id for id in 1:id_count if counts[id] > 2 && spreads[id] > 1e-12 * variances[id]^2]
            waldval = sum(id -> (variances[id] - pooled_variance)^2 / spreads[id], tested; init = 0.0)
            panelwtest = ccdf(Chisq(id_count), waldval)

            # Panel serial correlation test. Wooldridge test using datadiff matrix with first differences of original data (based on Stata xtserial package)
            if intercept
                colsdiff = cols[1:end-1]
            else
                colsdiff = cols
            end
            wooer, _ = ols_small(datadiff[:, 1], datadiff[:, colsdiff])
            lagwooer = reshape(wooer[findall(has_lag) .- 1], :, 1)
            wooer = wooer[has_lag]
            clusters = panel_id_columndiff[has_lag]
            df2 = length(unique(clusters)) - 1
            if df2 > 0
                β_hat, wooer_new, fact = ols(wooer, lagwooer, met)
                se_β_hat = compute_beta_std_cluster(lagwooer, wooer_new, clusters, fact, met)
                wootest = ccdf(FDist(1, df2), ((β_hat[1] + 0.5) / se_β_hat[1])^2)
            else
                wootest = NaN  # no two panels have three consecutive periods
            end
        end
    end
    return jbtest, wtest, panelwtest, bgtest, wootest
end

"The correlation of two series over the positions where neither is NaN, and how many those are."
function pairwise_correlation(a, b)
    shared, sum_a, sum_b = 0, 0.0, 0.0
    for i in eachindex(a, b)
        isnan(a[i] + b[i]) && continue
        shared += 1
        sum_a += a[i]
        sum_b += b[i]
    end
    mean_a, mean_b = sum_a / shared, sum_b / shared
    s_aa, s_bb, s_ab = 0.0, 0.0, 0.0
    for i in eachindex(a, b)
        isnan(a[i] + b[i]) && continue
        s_aa += (a[i] - mean_a)^2
        s_bb += (b[i] - mean_b)^2
        s_ab += (a[i] - mean_a) * (b[i] - mean_b)
    end
    return s_ab / sqrt(s_aa * s_bb), shared
end

function GSPR_panel_tests(paneltests, data_pooled, id_count, sse, nobs, df_e, cols, intercept, in_sample_mask, unique_times, unique_ids, er, time_column, panel_id_column)
    anovastatistic, bplm = nothing, nothing
    if paneltests !== nothing && paneltests
        # F test that all u_i=0 (xtreg, fe): the fixed-effects model against the same model without
        # them, pooled OLS with a single constant, which is the last column of data_pooled.
        cols_pooled = intercept ? cols : [cols; size(data_pooled, 2)]
        er_pooled, _ = ols_small(data_pooled[in_sample_mask, 1], data_pooled[in_sample_mask, cols_pooled])
        anovastatistic = ((sum(abs2, er_pooled) - sse) / (id_count - 1)) / (sse / df_e)

        # Breusch-Pagan LM test of cross-sectional independence: the squared correlation of the residuals
        # of each pair of panels, times the periods they share. With balanced panels it is Stata's
        # xttest2. That one uses only the periods every panel has but multiplies by the length of the
        # shortest panel, so it rejects too often with unbalanced panels: a deliberate deviation.
        residuals = fill(NaN, length(unique_times), id_count)    # NaN where a panel has no observation
        residuals[CartesianIndex.(indexin(time_column[in_sample_mask], unique_times), panel_id_column)] = er
        statistic, pairs = 0.0, 0
        for g in 2:id_count, h in 1:g-1
            correlation, shared = @views pairwise_correlation(residuals[:, g], residuals[:, h])
            shared > 2 || continue      # two points are always perfectly correlated
            statistic += shared * correlation^2
            pairs += 1
        end
        bplm = pairs > 0 ? ccdf(Chisq(pairs), statistic) : NaN
    end
    return anovastatistic, bplm
end

"""
Stores the F statistic and the selected criteria of one model. `cp` and the composite order need every
model, so `proc!` fills them in.
"""
function store_fit_statistics!(results, order, header, criteria, nobs, ncoef, sse, r2, F, df_e, intercept, panel_id)
    results[order, header[:F]] = F
    if :r2adj in criteria
        df_total = nobs - (intercept || panel_id !== nothing)
        results[order, header[:r2adj]] = 1 - (1 - r2) * df_total / df_e
    end
    # aic and bic as in Stata's estat ic, from the Gaussian log-likelihood
    deviance = nobs * (log(2π) + log(sse / nobs) + 1)
    aic = deviance + 2 * ncoef
    if :aic in criteria
        results[order, header[:aic]] = aic
    end
    if :aicc in criteria
        # the small-sample correction of estat ic: 2k(k + 1) / (N - k - 1), with k the parameters of aic
        results[order, header[:aicc]] = aic + 2 * ncoef * (ncoef + 1) / (nobs - ncoef - 1)
    end
    if :bic in criteria
        results[order, header[:bic]] = deviance + ncoef * log(nobs)
    end
end

"""
Mallows's Cp: sse / s² - nobs + 2 * ncoef, where s² is the residual variance of the model with every
covariate, the last row. The means that the within transformation absorbs are not counted as parameters.
"""
function store_mallows_cp!(results, header, absorbed)
    column(name) = Float64.(results[:, header[name]])
    nobs, ncoef, sse = column(:nobs) .- absorbed, column(:ncoef), column(:sse)
    s2 = sse[end] / (nobs[end] - ncoef[end])
    results[:, header[:cp]] = sse ./ s2 .- nobs .+ 2 .* ncoef
end

"""
The composite order: the average of the standardized criteria, each with the sign that makes higher
better. A criterion on which every model ties, as with a single model, does not rank.
"""
function store_composite_order!(results, header, criteria)
    composite = zeros(size(results, 1))
    for criterion in criteria
        values = Float64.(results[:, header[criterion]])
        all(isfinite, values) || error(NON_FINITE_CRITERION)
        spread = length(values) > 1 ? std(values) : 0.0
        if spread > 0
            composite .+= AVAILABLE_CRITERIA[criterion]["index"] .* (values .- mean(values)) ./ spread ./ length(criteria)
        end
    end
    results[:, header[:order]] = composite
end

"The covariates and the fixed variables, in the order of their columns."
all_variables(expvars, fixedvars) = fixedvars === nothing ? expvars : vcat(expvars, fixedvars)

"""
Function to store estimation results of the inner loop in core.gsreg_single_proc_result!() function ============= RESIDUALTESTS AND PANELTESTS !== NOTHING (V1)
"""
function GSPR_store_results!(results, outsample, ttest, residualtests::Bool, panel_id, time, paneltests::Bool, criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs, ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest, anovastatistic, bplm, header, datatype, df_e, intercept)
    if outsample > 0
        results[order, header[:rmseout]] = rmseout
    end
    all_vars = vcat(expvars, fixedvars)
    results[order, header[:index]] = order
    for (index, col) in enumerate(cols)
        header[Symbol(string(all_vars[col-1], "_b"))]
        results[order, header[Symbol(string(all_vars[col-1], "_b"))]] = b[index]
        if ttest
            results[order, header[Symbol(string(all_vars[col-1], "_bstd"))]] = bstd[index]
        end
    end
    results[order, header[:nobs]] = nobs
    results[order, header[:ncoef]] = ncoef
    results[order, header[:sse]] = sse
    results[order, header[:r2]] = r2
    results[order, header[:rmse]] = rmse
    results[order, header[:order]] = 0

    if residualtests !== nothing && residualtests
        results[order, header[:normtest]] = jbtest
        if panel_id !== nothing
            results[order, header[:hettest]] = panelwtest
            results[order, header[:corrtest]] = wootest
        else
            results[order, header[:hettest]] = wtest
            if time !== nothing
                results[order, header[:corrtest]] = bgtest
            end
        end
    end

    if paneltests !== nothing && paneltests
        results[order, header[:anovaftest]] = anovastatistic
        results[order, header[:bplmtest]] = bplm
    end

    if ttest
        for (index, col) in enumerate(cols)
            pos_b = header[Symbol(string(all_vars[col-1], "_b"))]
            pos_bstd = header[Symbol(string(all_vars[col-1], "_bstd"))]
            pos_t = header[Symbol(string(all_vars[col-1], "_t"))]
            results[order, pos_t] = results[order, pos_b] / results[order, pos_bstd]
        end
    end
    store_fit_statistics!(results, order, header, criteria, nobs, ncoef, sse, r2, F, df_e, intercept, panel_id)
end


"""
Function to store estimation results of the inner loop in core.gsreg_single_proc_result!() function ============= RESIDUALTESTS === NOTHING && PANELTESTS::BOOL (V2)
"""
function GSPR_store_results!(results, outsample, ttest, residualtests::Nothing, panel_id, time, paneltests::Bool, criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs, ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest, anovastatistic, bplm, header, datatype, df_e, intercept)
    if outsample > 0
        results[order, header[:rmseout]] = rmseout
    end
    all_vars = vcat(expvars, fixedvars)
    results[order, header[:index]] = order
    for (index, col) in enumerate(cols)
        header[Symbol(string(all_vars[col-1], "_b"))]
        results[order, header[Symbol(string(all_vars[col-1], "_b"))]] = b[index]
        if ttest
            results[order, header[Symbol(string(all_vars[col-1], "_bstd"))]] = bstd[index]
        end
    end
    results[order, header[:nobs]] = nobs
    results[order, header[:ncoef]] = ncoef
    results[order, header[:sse]] = sse
    results[order, header[:r2]] = r2
    results[order, header[:rmse]] = rmse
    results[order, header[:order]] = 0

    if paneltests !== nothing && paneltests
        results[order, header[:anovaftest]] = anovastatistic
        results[order, header[:bplmtest]] = bplm
    end

    if ttest
        for (index, col) in enumerate(cols)
            pos_b = header[Symbol(string(all_vars[col-1], "_b"))]
            pos_bstd = header[Symbol(string(all_vars[col-1], "_bstd"))]
            pos_t = header[Symbol(string(all_vars[col-1], "_t"))]
            results[order, pos_t] = results[order, pos_b] / results[order, pos_bstd]
        end
    end
    store_fit_statistics!(results, order, header, criteria, nobs, ncoef, sse, r2, F, df_e, intercept, panel_id)
end

"""
Function to store estimation results of the inner loop in core.gsreg_single_proc_result!() function ============= RESIDUALTESTS::BOOL AND PANELTESTS == NOTHING (V3)
"""
function GSPR_store_results!(results, outsample, ttest, residualtests::Bool, panel_id, time, paneltests::Nothing, criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs, ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest, anovastatistic, bplm, header, datatype, df_e, intercept)
    if outsample > 0
        results[order, header[:rmseout]] = rmseout
    end
    all_vars = vcat(expvars, fixedvars)
    results[order, header[:index]] = order
    for (index, col) in enumerate(cols)
        header[Symbol(string(all_vars[col-1], "_b"))]
        results[order, header[Symbol(string(all_vars[col-1], "_b"))]] = b[index]
        if ttest
            results[order, header[Symbol(string(all_vars[col-1], "_bstd"))]] = bstd[index]
        end
    end
    results[order, header[:nobs]] = nobs
    results[order, header[:ncoef]] = ncoef
    results[order, header[:sse]] = sse
    results[order, header[:r2]] = r2
    results[order, header[:rmse]] = rmse
    results[order, header[:order]] = 0

    if residualtests !== nothing && residualtests
        results[order, header[:normtest]] = jbtest
        if panel_id !== nothing
            results[order, header[:hettest]] = panelwtest
            results[order, header[:corrtest]] = wootest
        else
            results[order, header[:hettest]] = wtest
            if time !== nothing
                results[order, header[:corrtest]] = bgtest
            end
        end
    end

    if ttest
        for (index, col) in enumerate(cols)
            pos_b = header[Symbol(string(all_vars[col-1], "_b"))]
            pos_bstd = header[Symbol(string(all_vars[col-1], "_bstd"))]
            pos_t = header[Symbol(string(all_vars[col-1], "_t"))]
            results[order, pos_t] = results[order, pos_b] / results[order, pos_bstd]
        end
    end
    store_fit_statistics!(results, order, header, criteria, nobs, ncoef, sse, r2, F, df_e, intercept, panel_id)
end


"""
Function to store estimation results of the inner loop in core.gsreg_single_proc_result!() function ============= RESIDUALTESTS AND PANELTESTS === NOTHING (V4)
"""
function GSPR_store_results!(results, outsample, ttest, residualtests::Nothing, panel_id, time, paneltests::Nothing, criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs, ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest, anovastatistic, bplm, header, datatype, df_e, intercept)
    if outsample > 0
        results[order, header[:rmseout]] = rmseout
    end
    all_vars = vcat(expvars, fixedvars)
    results[order, header[:index]] = order
    for (index, col) in enumerate(cols)
        header[Symbol(string(all_vars[col-1], "_b"))]
        results[order, header[Symbol(string(all_vars[col-1], "_b"))]] = b[index]
        if ttest
            results[order, header[Symbol(string(all_vars[col-1], "_bstd"))]] = bstd[index]
        end
    end
    results[order, header[:nobs]] = nobs
    results[order, header[:ncoef]] = ncoef
    results[order, header[:sse]] = sse
    results[order, header[:r2]] = r2
    results[order, header[:rmse]] = rmse
    results[order, header[:order]] = 0

    if ttest
        for (index, col) in enumerate(cols)
            pos_b = header[Symbol(string(all_vars[col-1], "_b"))]
            pos_bstd = header[Symbol(string(all_vars[col-1], "_bstd"))]
            pos_t = header[Symbol(string(all_vars[col-1], "_t"))]
            results[order, pos_t] = results[order, pos_b] / results[order, pos_bstd]
        end
    end
    store_fit_statistics!(results, order, header, criteria, nobs, ncoef, sse, r2, F, df_e, intercept, panel_id)
end


"""
Function ols for ordinary least squares regression.
# Arguments
- y::Vector: the dependent variable.
- X::Matrix: the explanatory variables.
-  Method to be used for the estimation.
# Returns
- A tuple with the estimated coefficients and the residuals.
"""

@inline function ols(y, x, met)
    @inbounds @views begin
        if met == 'q'
            fact = qr(x)
            b = fact \ y
        elseif met == 'c'
            fact = cholesky(x' * x)
            b = fact \ (x' * y)
        else
            # the SVD, unlike QR, loses the small covariates next to one in the millions: it factors
            # the columns brought to a similar length, then scales the coefficients back
            scale = column_scales(x)
            decomposition = svd(x ./ scale')
            U, S, V = decomposition.U, decomposition.S, decomposition.V
            b = (V * (Diagonal(1.0 ./ S) * (U' * y))) ./ scale
            fact = ScaledSVD(decomposition, scale)
        end
        er = y - x * b
        return b, er, fact  # Early return with consistent 3 values
    end
end

"The SVD of the covariates divided column by column by `scale`."
struct ScaledSVD{F, T}
    decomposition::F
    scale::Vector{T}
end

"""
A power of two near the length of each column, within the range of its type. Dividing by a power of
two is exact, so only the conditioning of the factorization changes.
"""
function column_scales(x)
    T = eltype(x)
    lowest, highest = exponent(floatmin(T)), exponent(floatmax(T))
    return [T(exp2(clamp(round(log2(norm(Float64.(column)))), lowest, highest))) for column in eachcol(x)]
end

"The rows of V divided by the scale of their column: the SVD of the covariates as they are."
unscaled_v(fact::ScaledSVD) = Float64.(fact.decomposition.V) ./ Float64.(fact.scale)

"QR factorization with column pivoting; `ColumnNorm` only exists since Julia 1.7."
pivoted_qr(X) = isdefined(LinearAlgebra, :ColumnNorm) ? qr(X, LinearAlgebra.ColumnNorm()) : qr(X, Val(true))

"""
Residuals of an auxiliary regression and the rank of its regressors. Covariates that depend linearly
on the others, as a difference that is always zero, are left out, as Stata does.
"""
function ols_small(y, x)
    X = Float64.(x)
    scales = [norm(column) for column in eachcol(X)]
    factorization = pivoted_qr(X ./ ifelse.(scales .> 0, scales, 1.0)')
    rank = count(>(1e-8), abs.(diag(factorization.R)))
    projection = factorization.Q' * Float64.(y)
    projection[1:rank] .= 0
    return factorization.Q * projection, rank
end


"""
Function to compute standard deviation of coefficient
to be used in ttest estimation
# Arguments
- fact: factorization of the matrix
- method: method to be used for the estimation
- sse: sum of squared errors
- df_e: degrees of freedom
- ncoef: number of coefficients
# Returns
- A vector with the standard deviation of the coefficients.
"""
@inline function compute_beta_std(fact, met, sse, df_e, ncoef)
    # in Float64: the entries of R⁻¹ and their squares underflow Float16 with a covariate of sd 100
    if met == 'q' || met == 'c'
        R_inv = inv(UpperTriangular(Float64.(met == 'q' ? fact.R : fact.U)))
        diagvcov = vec(sum(abs2, R_inv, dims = 2)) * (sse / df_e)
    else
        diagvcov = vec(sum(abs2, unscaled_v(fact) ./ Float64.(fact.decomposition.S)', dims = 2)) * (sse / df_e)
    end
    bstd = sqrt.(diagvcov)
    return bstd
end

"(X'X)⁻¹ from the factorization, in Float64: in Float16 its entries overflow or vanish."
@inline function bread(factor_object, met)
    if met == 'q' || met == 'c'
        R_inv = inv(UpperTriangular(Float64.(met == 'q' ? factor_object.R : factor_object.U)))
        return R_inv * R_inv'
    else
        V = unscaled_v(factor_object)
        return V * Diagonal(1 ./ Float64.(factor_object.decomposition.S) .^ 2) * V'
    end
end

# Stata's vce(cluster): (X'X)^-1 (sum_g X_g'u_g u_g'X_g) (X'X)^-1 with the G/(G-1) * (N-1)/(N-K) adjustment
@inline function clustered_covariance(X::AbstractMatrix, residuals, panel_id_column, factor_object, met, absorbed_constant = 0)
    nobs, nvars = size(X)
    clusters = unique(panel_id_column)
    cluster_count = length(clusters)
    sandwich_middle = zeros(nvars, nvars)
    for cluster in clusters
        cluster_indices = findall(==(cluster), panel_id_column)
        score = Float64.(X[cluster_indices, :])' * Float64.(residuals[cluster_indices])
        sandwich_middle += score * score'
    end
    bread_mat = bread(factor_object, met)
    adjustment = cluster_count / (cluster_count - 1) * (nobs - 1) / (nobs - nvars - absorbed_constant)
    clustered_cov = bread_mat * sandwich_middle * bread_mat * adjustment
    return (clustered_cov + clustered_cov') / 2
end

# Function to compute clustered standard errors
@inline function compute_beta_std_cluster(X_matrix, residuals, panel_id_column, factor_object, met, absorbed_constant = 0)
    clustered_cov = clustered_covariance(X_matrix, residuals, panel_id_column, factor_object, met, absorbed_constant)
    clustered_variances = diag(clustered_cov)
    bstd = sqrt.(clustered_variances)
    return bstd
end

# Stata's vce(robust): the White covariance with the N/(N-K) adjustment (HC1)
@inline function robust_covariance(X, residuals, factor_object, met)
    nobs, nvars = size(X)
    xe = Float64.(X) .* Float64.(residuals)
    bread_mat = bread(factor_object, met)
    white_cov = bread_mat * (xe' * xe) * bread_mat * (nobs / (nobs - nvars))
    return (white_cov + white_cov') / 2
end

@inline function compute_beta_std_robust(X_matrix, residuals, factor_object, met)
    white_cov = robust_covariance(X_matrix, residuals, factor_object, met)
    white_variances = diag(white_cov)
    bstd = sqrt.(white_variances)
    return bstd
end

"""
Splits an equation string into its terms, the dependent variable first. The terms are separated by
spaces or commas ("y x1 x2", "y, x1, x2"), or written as in R ("y ~ x1 + x2").
"""
function equation_str_to_strarr(equation::String)
    if occursin("~", equation)
        depvar, covariates = split(equation, "~"; limit = 2)
        terms = [depvar; split(covariates, "+")]
    else
        terms = split(equation, r"[\s,]+")
    end
    return filter(!isempty, String.(strip.(terms)))
end

"""
The names of the variables, as symbols: the columns of a DataFrame, or the `datanames` of a matrix.
"""
function get_datanames(data, datanames)
    if isa(data, DataFrames.DataFrame)
        return Symbol.(names(data))
    elseif datanames === nothing
        error(DATANAMES_REQUIRED)
    end
    return Symbol.(vec(datanames))
end

"""
Converts the terms of an equation to the names of the variables. A term that ends in `*` or `.` and is
not itself a name is a wildcard: it stands for every variable whose name starts with the text before
it, except `excluded`.
"""
function equation_strarr_to_symarr(equation::Vector{String}, datanames::Vector{Symbol}, excluded = nothing)
    selected = Symbol[]
    for term in equation
        if Symbol(term) in datanames || !endswith(term, r"[*.]")
            push!(selected, Symbol(term))
        else
            prefix = chop(term)
            matches = [name for name in datanames if startswith(String(name), prefix) && name != excluded]
            isempty(matches) && error(string(SELECTED_VARIABLES_DOES_NOT_EXISTS, ": ", term))
            append!(selected, matches)
        end
    end
    return unique(selected)
end

"""
Sorts the rows of a matrix by the columns `cols`, the first one first. Tied rows keep their order.
"""
function gsregsortrows(B::AbstractMatrix, cols::Array; kws...)
    return B[sortperm([Tuple(row) for row in eachrow(B[:, cols])]; kws...), :]
end

"The values of one variable of a DataFrame or a matrix."
data_column(data::DataFrames.DataFrame, name, datanames) = data[!, name]
data_column(data::AbstractMatrix, name, datanames) = @view data[:, get_data_column_pos(name, datanames)]

"A missing value, or the empty string that `readdlm` returns for a blank cell."
is_empty_value(value) = ismissing(value) || value == ""

"""
Returns the selected variables as a matrix, in the order of `vars`, and the columns `keys` as they are,
without the rows that have an empty value in any of the `required` variables; and which rows are kept.
"""
function select_complete_data(data, vars, keys, required, datanames)
    columns = [data_column(data, name, datanames) for name in [vars; keys]]
    complete = trues(size(data, 1))
    for name in required
        column = data_column(data, name, datanames)
        complete .&= .!is_empty_value.(column)
    end
    any(complete) || error(NO_ENOUGH_OBSERVATIONS)
    selected = Matrix{Float64}(undef, count(complete), length(vars))
    for i in eachindex(vars)
        values = columns[i][complete]
        all(value -> value isa Real, values) || error(string(WRONG_DATASET_DATATYPE, ": ", vars[i]))
        all(isfinite, values) || error(string(NON_FINITE_DATA, ": ", vars[i]))
        selected[:, i] = values
    end
    for (name, column) in zip(keys, columns[length(vars)+1:end])
        any(value -> value isa Real && !isfinite(value), column[complete]) && error(string(NON_FINITE_DATA, ": ", name))
    end
    return selected, [columns[i][complete] for i in length(vars)+1:length(columns)], complete
end

"Numbers the panels 1, 2, ... in the order of the data, whatever their identifiers are."
function number_panels(ids)
    unique_ids = unique(ids)
    return Vector{Int}(indexin(ids, unique_ids)), collect(1:length(unique_ids))
end

"Whether every time is a whole number, so that a missing period can be told from a gap."
integer_periods(times) = all(t -> t isa Real && isinteger(t), times)

"""
Periods as integers: integer times as they are, and anything else (dates, text) by its rank, which
orders the rows but does not show a period that every panel misses.
"""
function number_periods(times)
    integer_periods(times) && return Vector{Int}(times)
    return Vector{Int}(indexin(times, sort(unique(times))))
end

"""
The period of each row, as a whole number: whole-number times as they are, and other times (dates,
text) by their rank among the times of the data; 0 for a row without a time. Taken with every row,
before the rows with a missing value are dropped, so that a dropped row leaves a gap.
"""
function row_periods(times)
    dated = findall(!is_empty_value, times)
    periods = zeros(Int, length(times))
    periods[dated] = number_periods(times[dated])
    return periods, dated
end

"The length of a period: the shortest step between the periods of the data."
function period_length(periods)
    distinct = sort(unique(periods))
    return length(distinct) > 1 ? minimum(diff(distinct)) : 1
end

"""
Applies the within transformation of the fixed-effects estimator: subtracts the mean of each panel and,
if the model has an intercept, adds the overall mean. The means are those of the in-sample rows, so the
residual of a held-out row is its error when predicted with the estimated fixed effect of its panel.
"""
function within_transformation(data::Matrix{Float64}, panel_id_column::Vector{Int}, unique_ids::Vector{Int}, in_sample_mask, intercept)
    transformed_data = similar(data)
    overall_means = intercept ? mean(data[in_sample_mask, :], dims=1) : zeros(1, size(data, 2))
    for id in unique_ids
        rows = findall(==(id), panel_id_column)
        group_means = mean(data[filter(i -> in_sample_mask[i], rows), :], dims=1)
        transformed_data[rows, :] .= data[rows, :] .- group_means .+ overall_means
    end
    return transformed_data
end

"""
First differences between consecutive periods of the same panel. Also returns the panel of each
difference, and whether the previous row is the difference of the previous period, its lag.
"""
function firstdiff_transformation(data::Matrix{Float64}, panel_id_column::Vector{Int}, time_column::Vector{Int}, step = period_length(time_column))
    follows(i, j) = panel_id_column[i] == panel_id_column[j] && time_column[i] - time_column[j] == step
    rows = [i for i in 2:size(data, 1) if follows(i, i - 1)]
    has_lag = BitVector([k > 1 && rows[k] - 1 == rows[k-1] for k in eachindex(rows)])
    return data[rows, :] .- data[rows .- 1, :], panel_id_column[rows], has_lag
end


"""
Gets the position of a variable in datanames.
# Arguments
- `name::Symbol`: the variable name.
- `datanames::Union{Vector{String}, Vector{Symbol}}`: an array of stings and/or symbols.
"""
function get_data_column_pos(name::Symbol, datanames)
    return findfirst(x -> name == x, datanames)
end

"""
The position of each column of the results: the model index, the coefficient of each covariate with its
standard error and t statistic, the information of the equation, the criteria, the tests, the composite
order and the weight of the model average.
"""
function get_result_header(expvars, fixedvars, ttest, residualtests, time, criteria, modelavg, paneltests)
    names = [INDEX]
    for var in all_variables(expvars, fixedvars), suffix in (ttest ? ("_b", "_bstd", "_t") : ("_b",))
        push!(names, Symbol(var, suffix))
    end
    append!(names, unique([EQUATION_GENERAL_INFORMATION; criteria]))
    if something(residualtests, false)
        append!(names, time !== nothing ? RESIDUAL_TESTS_TIME : RESIDUAL_TESTS_CROSS)
    end
    if something(paneltests, false)
        append!(names, [:anovaftest, :bplmtest])
    end
    push!(names, ORDER)
    modelavg && push!(names, WEIGHT)
    return Dict{Symbol, Int64}(name => position for (position, name) in enumerate(names))
end

function in_vector(sub_vector, vector)
    for sv in sub_vector
        if !in(sv, vector)
            return false
        end
    end
    return true
end

"""
Returns selected appropiate covariates for each iteration
"""
function get_selected_cols(i)
    cols = zeros(Int64, 0)
    binary = string(i, base = 2)
    k = 2
    for i in 1:length(binary)
        if binary[length(binary)-i+1] == '1'
            append!(cols, k)
        end
        k = k + 1
    end
    return cols
end

function export_csv(io::IO, obm_io::IO, result::GSRegResult)
    head = []
    for elem in sort(collect(Dict(value => key for (key, value) in result.header)))
        push!(head, elem[2])
    end
    writedlm(io, [head], ',')
    writedlm(io, result.results, ',')
    writedlm(obm_io, [head], ',')
    if size(result.results, 1) > 0
        writedlm(obm_io, result.results[result.bestmodelindex:result.bestmodelindex, :], ',')
    end
end

"""
Exports main results with headers to file and also creates a second file with _OBM suffix
"""
function export_csv(output::String, result::GSRegResult)
    path, extension = splitext(output)
    open(output, "w") do file
        open(string(path, "_OBM", extension), "w") do obm_file
            export_csv(file, obm_file, result)
        end
    end
end

function all_ids_have_at_least_outsample(panel_id_column, outsample, id_count)::Bool
    id_counts = zeros(Int, id_count)
    reduce((counts, id) -> begin
        counts[id] += 1
        return counts
    end, panel_id_column, init=id_counts)
    return all(count >= (outsample + 2) for count in id_counts) # +2 because of the first difference
end

# Function to get in-sample and out-sample data using boolean masks
function in_sample_mask_func(panel_id_column::Union{Nothing, Vector{Int}}, id_count::Union{Nothing, Int}, outsample::Int, nobsmask::Int)::BitVector
    bool_vector = trues(nobsmask)
    outsample == OUTSAMPLE_DEFAULT && return bool_vector
    if panel_id_column === nothing
        outsample < nobsmask || error(OUTSAMPLE_HIGHER_VALUE)
        bool_vector[end-outsample+1:end] .= false
        return bool_vector
    elseif !all_ids_have_at_least_outsample(panel_id_column, outsample, id_count)
        error(OUTSAMPLE_PANEL_HIGHER_VALUE)
    end
    current_id = panel_id_column[end]
    count = 0
    for i in reverse(1:nobsmask)
        id = panel_id_column[i]
        if id == current_id
            count += 1
        else
            current_id = id
            count = 1
        end
        if count <= outsample
            bool_vector[i] = false
        end
    end
    return bool_vector
end

# Helper functions for validation and preprocessing
function validate_parameters(estimator, equation, panel_id, data, datanames, time, criteria, outsample, parallel, paneltests, expvars, fixedvars, vce, intercept)
    if length(datanames) != size(data, 2) || !allunique(datanames)
        error(DATANAMES_MISMATCH)
    end
    if intercept && (:_cons in equation || :_cons in something(fixedvars, Symbol[]))
        error(RESERVED_NAME)
    end
    unknown = setdiff(equation, datanames)
    if !isempty(unknown)
        error(string(SELECTED_VARIABLES_DOES_NOT_EXISTS, ": ", join(unknown, ", ")))
    end
    if isempty(expvars)
        error(NO_COVARIATES)
    end
    if criteria !== nothing
        if !in_vector(criteria, keys(AVAILABLE_CRITERIA))
            error(INVALID_CRITERIA)
        end
        if outsample == OUTSAMPLE_DEFAULT && :rmseout in criteria
            error(OUTSAMPLE_MISMATCH)
        end
    end
    if (panel_id !== nothing && estimator != "ols_fe") || (paneltests == true && estimator != "ols_fe") || (estimator == "ols_fe" && panel_id === nothing)
        error(WRONG_ESTIMATOR)
    end
    if panel_id !== nothing && time === nothing
        error(REQUIRED_TIME_VARIABLE)
    end
    if estimator ∉ AVAILABLE_ESTIMATORS
        error(INVALID_ESTIMATOR)
    end
    if parallel !== nothing
        if parallel > nworkers()
            error(INVALID_NUMBER_OF_WORKERS)
        elseif parallel < 1
            error(INVALID_NUMBER_OF_WORKERS)
        end
    end
    if outsample != OUTSAMPLE_DEFAULT
        if outsample < 0
            error(OUTSAMPLE_LOWER_VALUE)
        end
    end
    if panel_id !== nothing && panel_id ∉ datanames
        error(PANEL_ID_INEXISTENT)
    end
    if time !== nothing && time ∉ datanames
        error(TIME_VARIABLE_INEXISTENT)
    end
    if fixedvars !== nothing && !in_vector(fixedvars, datanames)
        error(SELECTED_FIXED_VARIABLES_DOES_NOT_EXISTS)
    end
    if fixedvars !== nothing && !isdisjoint(fixedvars, equation)
        error(SELECTED_FIXED_VARIABLES_IN_EQUATION)
    end
    if vce !== nothing && vce ∉ AVAILABLE_VCE
        error(INVALID_VCE)
    end
    if vce === "cluster" && panel_id === nothing
        error(CLUSTER_WITHOUT_PANEL_ID)
    end
end

function preprocess_data(data, depvar, expvars, datanames, time, panel_id, paneltests, outsample, residualtests, fixedvars, intercept, criteria, method)
    panel_id_column=nothing
    panel_id_columndiff=nothing
    id_count=nothing
    data_pooled=nothing
    datadiff=nothing
    unique_ids=nothing
    unique_times=nothing
    time_column=nothing
    has_lag=nothing
    vars = [depvar; expvars; something(fixedvars, Symbol[])]
    if time !== nothing
        times = data_column(data, time, datanames)
        # NaN and infinite times stop in select_complete_data
        all_periods, dated = row_periods(map(t -> t isa Real && !isfinite(t) ? missing : t, times))
        step = period_length(all_periods[dated])
    end
    if panel_id !== nothing
        data, keys, _ = select_complete_data(data, vars, [panel_id, time], [vars; panel_id; time], datanames)
        rows = sortperm(collect(zip(keys...)))
        data, keys = data[rows, :], [key[rows] for key in keys]
    elseif time !== nothing
        data, keys, complete = select_complete_data(data, vars, [time], vars, datanames)
        # the rows without a time go first: they count for the estimates, but they are not the last
        # periods that outsample holds out, and they have no lag
        undated = is_empty_value.(keys[1])
        dated_rows = findall(.!undated)
        dated_rows = dated_rows[sortperm(keys[1][dated_rows])]
        rows = [findall(undated); dated_rows]
        data = data[rows, :]
        outsample <= length(dated_rows) || error(OUTSAMPLE_HIGHER_VALUE)
        # a row has a lag when the row before it is the previous period: not after a gap, nor after
        # a row dropped for a missing value
        periods = all_periods[complete][dated_rows]
        has_lag = falses(length(rows))
        has_lag[count(undated)+2:end] .= diff(periods) .== step
        has_lag = has_lag[1:end-outsample]
    else
        data, _, _ = select_complete_data(data, vars, Symbol[], vars, datanames)
    end
    if panel_id !== nothing
        panel_id_column, unique_ids = number_panels(keys[1])
        if something(residualtests, false) && !integer_periods(keys[2])
            error(string(TIME_NOT_INTEGER, ": ", time))
        end
        time_column = number_periods(keys[2])
        id_count = length(unique_ids)
        unique_times = unique(time_column)
    end
    in_sample_mask = in_sample_mask_func(panel_id_column, id_count, outsample, size(data, 1))
    check_observations(count(in_sample_mask), length(vars) - 1, intercept, something(id_count, 0), outsample, criteria)
    scales = [norm(@view data[in_sample_mask, i]) for i in axes(data, 2)]
    if panel_id !== nothing
        tests = something(paneltests, false) || something(residualtests, false)
        if tests && !allunique(zip(panel_id_column, time_column))
            error(REPEATED_TIME_IN_PANEL)
        end
        if something(paneltests, false)
            data_pooled = [data ones(size(data, 1))]
        end
        if something(residualtests, false)
            datadiff, panel_id_columndiff, has_lag = firstdiff_transformation(
                data[in_sample_mask, :], panel_id_column[in_sample_mask], time_column[in_sample_mask], step)
        end
        data = within_transformation(data, panel_id_column, unique_ids, in_sample_mask, intercept)
    end
    check_variation(data[in_sample_mask, :], scales, vars, intercept, method)
    fixedvars_colnum=nothing
    if fixedvars !== nothing
        fixedvars_colnum = Int[]
        lfixedvars = length(fixedvars)
        lexpvars = length(expvars)
        for i in (lexpvars+2):(lexpvars+lfixedvars+1) # +2 because of the dependent variable and the additional step for the first fixed variable
            push!(fixedvars_colnum, i)
        end
    end
    return data, datadiff, panel_id_column, panel_id_columndiff , id_count, data_pooled, in_sample_mask, has_lag, unique_ids, unique_times, time_column, fixedvars_colnum
end

"""
Checks that the model with every covariate leaves degrees of freedom for the residuals, and that a
holdout leaves `INSAMPLE_MIN_SIZE` observations plus one per covariate.
"""
function check_observations(nobs, covariates, intercept, id_count, outsample, criteria)
    if outsample != OUTSAMPLE_DEFAULT && nobs < INSAMPLE_MIN_SIZE + covariates
        error(OUTSAMPLE_HIGHER_VALUE)
    end
    means = id_count > 0 ? id_count : Int(intercept)
    # the correction of aicc divides by nobs - ncoef - 1
    needed = :aicc in criteria ? max(covariates + means + 1, covariates + intercept + 2) : covariates + means + 1
    nobs < needed && error(NO_ENOUGH_OBSERVATIONS)
end

"""
The smallest distance from a covariate to the space of the others, as a share of its length, that the
precision of the method can tell from zero. The Cholesky factorization of X'X squares the error.
"""
function independence_tolerance(method)
    precision = eps(select_datatype(method))
    tolerance = startswith(method, "cho") ? sqrt(100 * precision) : 100 * precision
    return clamp(tolerance, sqrt(eps(Float64)), 1e-2)
end

"""
Checks that the dependent variable varies and that the covariates, with the constant, are linearly
independent. `data` is the in-sample data that the models use, with the dependent variable first, and
`scales` the length of each column before the within transformation.
"""
function check_variation(data, scales, vars, intercept, method)
    depvar = data[:, 1]
    if norm(intercept ? depvar .- mean(depvar) : depvar) <= 10 * eps(Float64) * scales[1]
        error(string(CONSTANT_DEPENDENT_VARIABLE, ": ", vars[1]))
    end
    X = data[:, 2:end] ./ max.(scales[2:end], floatmin(Float64))'
    names = vars[2:end]
    if intercept
        X = [fill(1 / sqrt(size(X, 1)), size(X, 1)) X]
        names = [:_cons; names]
    end
    factorization = pivoted_qr(X)
    dependent = findall(<=(independence_tolerance(method)), abs.(diag(factorization.R)))
    if !isempty(dependent)
        error(string(NON_LINEARLY_INDEPENDENT_EXPVARS, ": ", join(names[factorization.p[dependent]], ", ")))
    end
end

function select_criteria(criteria, outsample)
    if criteria === nothing
        return copy(outsample != OUTSAMPLE_DEFAULT ? CRITERIA_DEFAULT_OUTSAMPLE : CRITERIA_DEFAULT_INSAMPLE)
    end
    return copy(criteria)
end

"""
# function select_datatype(method::String)::DataType
"""
function select_datatype(method::String)::DataType
    if method == SVD_64 || method == QR_64 || method == CHO_64
        return Float64
    elseif method == SVD_32 || method == QR_32 || method == CHO_32
        return Float32
    elseif method == SVD_16 || method == QR_16 || method == CHO_16
        return Float16
    else
        error(METHOD_INVALID)
    end
end
