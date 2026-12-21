function gsreg(
    depvar::Symbol,
    expvars::Vector{Symbol},
    data::Union{Matrix{Float64},Matrix{Float32},Matrix{Float16}};
    intercept = nothing,
    outsample = nothing,
    criteria = nothing,
    ttest = nothing,
    method = nothing,
    estimator = nothing,
    modelavg = nothing,
    residualtests = nothing,
    time = nothing,
    panel_id = nothing,
    summary = nothing,
    datanames = nothing,
    datatype = nothing,
    orderresults = nothing,
    onmessage = nothing,
    parallel = nothing,
    paneltests = nothing,
    id_count =nothing,
    data_pooled = nothing,
    bestmodelindex=nothing,
    panel_id_column = nothing,
    datadiff = nothing,
    panel_id_columndiff = nothing,
    in_sample_mask=nothing,
    has_lag=nothing,
    unique_ids=nothing,
    unique_times=nothing,
    time_column=nothing,
    fixedvars = nothing,
    fixedvars_colnum = nothing,
    vce = nothing,
)

    result = GSRegResult(
        depvar,
        expvars,
        data,
        intercept,
        outsample,
        criteria,
        ttest,
        method,
        estimator,
        modelavg,
        residualtests,
        time,
        panel_id,
        datanames,
        datatype,
        orderresults,
        onmessage,
        parallel,
        paneltests,
        id_count,
        data_pooled,
        bestmodelindex,
        panel_id_column,
        datadiff,
        panel_id_columndiff,
        in_sample_mask,
        has_lag,
        unique_ids,
        unique_times,
        time_column,
        fixedvars,
        fixedvars_colnum,
        vce,
    )
    proc!(result)
    if summary !== nothing
        f = open(summary, "w")
        write(f, to_string(result))
        close(f)
    end
    return result
end

# MAIN CORE FUNCTION TO PERFORM REGRESSIONS (USING MULTIPLE DISPATCH)
# (V1) RESIDUALTESTS AND PANELTESTS !== NOTHING
@inline function gsreg_single_proc_result!(
    order,
    data,
    results,
    expvars,
    intercept,
    outsample,
    criteria,
    ttest,
    #method,
    residualtests::Bool,
    time,
    panel_id,
    datatype,
    header,
    paneltests::Bool,
    id_count,
    data_pooled,
    panel_id_column,
    datadiff,
    panel_id_columndiff,
    in_sample_mask,
    has_lag,
    unique_ids,
    unique_times,
    time_column,
    fixedvars,
    fixedvars_colnum,
    vce,
    met,
    )

    depvar_data, expvars_data, nobs,
    ncoef, panel_id_column,
    depvar_out, expvars_out, cols, df_e = GSPR_data_preparation(
                                        order, data, fixedvars, fixedvars_colnum,
                                        intercept, in_sample_mask, panel_id, panel_id_column,
                                        outsample, id_count
                                        )

    b, er, er2, sse, var_er, rmse,
    r2, F, bstd, rmseout            =   GSPR_main_estimation_block(
                                        depvar_data, expvars_data, depvar_out, expvars_out,
                                        nobs, ncoef, met, ttest, outsample, vce, panel_id_column, df_e,
                                        intercept
                                        )

    jbtest, wtest, panelwtest,
    bgtest, wootest                 =   GSPR_residual_tests(
                                        residualtests, panel_id, cols, intercept, has_lag,
                                        datadiff, panel_id_columndiff, er, expvars_data, b, er2, met, nobs, id_count,
                                        panel_id_column,var_er, time
                                        )

    anovastatistic, bplm            =   GSPR_panel_tests(
                                        paneltests, data_pooled, id_count, sse, nobs, df_e, cols, intercept,
                                        in_sample_mask, unique_times, unique_ids, er, time_column, panel_id_column
                                        )


GSPR_store_results!(results, outsample, ttest, residualtests, panel_id, time, paneltests,
                            criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs,
                            ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest,
                            anovastatistic, bplm, header, datatype, df_e, intercept
                            )

end

# (V2) RESIDUALTESTS === NOTHING AND PANELTESTS:: BOOL
@inline function gsreg_single_proc_result!(
    order,
    data,
    results,
    expvars,
    intercept,
    outsample,
    criteria,
    ttest,
    #method,
    residualtests::Nothing,
    time,
    panel_id,
    datatype,
    header,
    paneltests::Bool,
    id_count,
    data_pooled,
    panel_id_column,
    datadiff,
    panel_id_columndiff,
    in_sample_mask,
    has_lag,
    unique_ids,
    unique_times,
    time_column,
    fixedvars,
    fixedvars_colnum,
    vce,
    met,
    )

    depvar_data, expvars_data, nobs,
    ncoef, panel_id_column,
    depvar_out, expvars_out, cols, df_e = GSPR_data_preparation(
                                        order, data, fixedvars, fixedvars_colnum,
                                        intercept, in_sample_mask, panel_id, panel_id_column,
                                        outsample, id_count
                                        )

    b, er, er2, sse, var_er, rmse,
    r2, F, bstd, rmseout            =   GSPR_main_estimation_block(
                                        depvar_data, expvars_data, depvar_out, expvars_out,
                                        nobs, ncoef, met, ttest, outsample, vce, panel_id_column, df_e,
                                        intercept
                                        )

    jbtest, wtest, panelwtest,
    bgtest, wootest                 =   nothing, nothing, nothing, nothing, nothing

    anovastatistic, bplm            =   GSPR_panel_tests(
                                        paneltests, data_pooled, id_count, sse, nobs, df_e, cols, intercept,
                                        in_sample_mask, unique_times, unique_ids, er, time_column, panel_id_column
                                        )


GSPR_store_results!(results, outsample, ttest, residualtests, panel_id, time, paneltests,
                            criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs,
                            ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest,
                            anovastatistic, bplm, header, datatype, df_e, intercept
                            )

end

# (V3) RESIDUALTESTS::BOOL && NOTHING AND PANELTESTS === NOTHING
@inline function gsreg_single_proc_result!(
    order,
    data,
    results,
    expvars,
    intercept,
    outsample,
    criteria,
    ttest,
    #method,
    residualtests::Bool,
    time,
    panel_id,
    datatype,
    header,
    paneltests::Nothing,
    id_count,
    data_pooled,
    panel_id_column,
    datadiff,
    panel_id_columndiff,
    in_sample_mask,
    has_lag,
    unique_ids,
    unique_times,
    time_column,
    fixedvars,
    fixedvars_colnum,
    vce,
    met,
    )

    depvar_data, expvars_data, nobs,
    ncoef, panel_id_column,
    depvar_out, expvars_out, cols, df_e = GSPR_data_preparation(
                                        order, data, fixedvars, fixedvars_colnum,
                                        intercept, in_sample_mask, panel_id, panel_id_column,
                                        outsample, id_count
                                        )

    b, er, er2, sse, var_er, rmse,
    r2, F, bstd, rmseout            =   GSPR_main_estimation_block(
                                        depvar_data, expvars_data, depvar_out, expvars_out,
                                        nobs, ncoef, met, ttest, outsample, vce, panel_id_column, df_e,
                                        intercept
                                        )

    jbtest, wtest, panelwtest,
    bgtest, wootest                 =   GSPR_residual_tests(
                                        residualtests, panel_id, cols, intercept, has_lag,
                                        datadiff, panel_id_columndiff, er, expvars_data, b, er2, met, nobs, id_count,
                                        panel_id_column,var_er, time
                                        )

    anovastatistic, bplm            =   nothing, nothing


GSPR_store_results!(results, outsample, ttest, residualtests, panel_id, time, paneltests,
                            criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs,
                            ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest,
                            anovastatistic, bplm, header, datatype, df_e, intercept
                            )

end

# (V4) RESIDUALTESTS AND PANELTESTS === NOTHING
@inline function gsreg_single_proc_result!(
    order,
    data,
    results,
    expvars,
    intercept,
    outsample,
    criteria,
    ttest,
    #method,
    residualtests::Nothing,
    time,
    panel_id,
    datatype,
    header,
    paneltests::Nothing,
    id_count,
    data_pooled,
    panel_id_column,
    datadiff,
    panel_id_columndiff,
    in_sample_mask,
    has_lag,
    unique_ids,
    unique_times,
    time_column,
    fixedvars,
    fixedvars_colnum,
    vce,
    met,
    )

    depvar_data, expvars_data, nobs,
    ncoef, panel_id_column,
    depvar_out, expvars_out, cols, df_e = GSPR_data_preparation(
                                        order, data, fixedvars, fixedvars_colnum,
                                        intercept, in_sample_mask, panel_id, panel_id_column,
                                        outsample, id_count
                                        )

    b, er, er2, sse, var_er, rmse,
    r2, F, bstd, rmseout            =   GSPR_main_estimation_block(
                                        depvar_data, expvars_data, depvar_out, expvars_out,
                                        nobs, ncoef, met, ttest, outsample, vce, panel_id_column, df_e,
                                        intercept
                                        )

    jbtest, wtest, panelwtest,
    bgtest, wootest                 =   nothing, nothing, nothing, nothing, nothing

    anovastatistic, bplm            =   nothing, nothing


GSPR_store_results!(results, outsample, ttest, residualtests, panel_id, time, paneltests,
                            criteria, order, rmseout, expvars, fixedvars, cols, b, bstd, nobs,
                            ncoef, sse, r2, F, rmse, jbtest, wtest, panelwtest, bgtest, wootest,
                            anovastatistic, bplm, header, datatype, df_e, intercept
                            )

end

@inline function gsreg_proc_result!(
    num_job,
    num_jobs,
    ops_by_worker,
    opts...)
    @inbounds @simd for j in 1:ops_by_worker
        order = (j - 1) * num_jobs + num_job
        gsreg_single_proc_result!(order, opts...)
    end
end

function proc!(result::GSRegResult)
    expvars_num = size(result.expvars, 1)
    num_operations = 2^expvars_num - 1
    result.onmessage("Creating environment")
    pdata = convert(SharedArray, result.data)
    # Float16 cannot hold counts above 2048 exactly, nor sums of squares above 65504
    presults = fill!(SharedArray{promote_type(result.datatype, Float32)}(num_operations, length(keys(result.header))), NaN)
    met = result.method[1]
    result.onmessage("Doing $num_operations regressions")
    if nprocs() == nworkers()
        @inbounds @simd for order in 1:num_operations
            gsreg_single_proc_result!(
                order,
                pdata,
                presults,
                result.expvars,
                result.intercept,
                result.outsample,
                result.criteria,
                result.ttest,
                #result.method,
                result.residualtests,
                result.time,
                result.panel_id,
                result.datatype,
                result.header,
                result.paneltests,
                result.id_count,
                result.data_pooled,
                result.panel_id_column,
                result.datadiff,
                result.panel_id_columndiff,
                result.in_sample_mask,
                result.has_lag,
                result.unique_ids,
                result.unique_times,
                result.time_column,
                result.fixedvars,
                result.fixedvars_colnum,
                result.vce,
                met,
            )
        end
    else
        num_workers = (result.parallel !== nothing) ? result.parallel : nworkers()
        ops_by_worker = div(num_operations, num_workers)
        num_jobs = (num_workers > num_operations) ? num_operations : num_workers
        remainder = num_operations - ops_by_worker * num_jobs
        worker_ids = workers()  # not always 2, 3, ...: rmprocs leaves gaps
        jobs = []
        @inbounds @simd for num_job in 1:num_jobs
            push!(
                jobs,
                @spawnat worker_ids[num_job] gsreg_proc_result!(
                    num_job,
                    num_jobs,
                    ops_by_worker,
                    pdata,
                    presults,
                    result.expvars,
                    result.intercept,
                    result.outsample,
                    result.criteria,
                    result.ttest,
                    #result.method,
                    result.residualtests,
                    result.time,
                    result.panel_id,
                    result.datatype,
                    result.header,
                    result.paneltests,
                    result.id_count,
                    result.data_pooled,
                    result.panel_id_column,
                    result.datadiff,
                    result.panel_id_columndiff,
                    result.in_sample_mask,
                    result.has_lag,
                    result.unique_ids,
                    result.unique_times,
                    result.time_column,
                    result.fixedvars,
                    result.fixedvars_colnum,
                    result.vce,
                    met,
                )
            )
        end
        @inbounds @simd for job in jobs
            fetch(job)
        end
        if (remainder > 0)
            @inbounds @simd for j in 1:remainder
                order = j + ops_by_worker * num_jobs
                gsreg_single_proc_result!(
                    order,
                    pdata,
                    presults,
                    result.expvars,
                    result.intercept,
                    result.outsample,
                    result.criteria,
                    result.ttest,
                    #result.method,
                    result.residualtests,
                    result.time,
                    result.panel_id,
                    result.datatype,
                    result.header,
                    result.paneltests,
                    result.id_count,
                    result.data_pooled,
                    result.panel_id_column,
                    result.datadiff,
                    result.panel_id_columndiff,
                    result.in_sample_mask,
                    result.has_lag,
                    result.unique_ids,
                    result.unique_times,
                    result.time_column,
                    result.fixedvars,
                    result.fixedvars_colnum,
                    result.vce,
                    met,
                )
            end
        end
    end
    result.results = Array(presults)
    # Release the shared memory now, in every process. SharedArrays names it with the global random
    # number generator: after Random.seed!, or in a new @testset, the next search draws the same name,
    # and on Windows a segment that the garbage collector has not freed yet is still there.
    finalize(presults)
    finalize(pdata)
    if :cp in result.criteria
        store_mallows_cp!(result.results, result.header, result.panel_id === nothing ? 0 : result.id_count - result.intercept)
    end
    store_composite_order!(result.results, result.header, result.criteria)
    if result.modelavg
        result.onmessage("Generating model averaging results")
        delta = maximum(result.results[:, result.header[:order]]) .- result.results[:, result.header[:order]]
        w1 = exp.(-delta / 2)
        result.results[:, result.header[:weight]] = w1 ./ sum(w1)
        result.average = fill(NaN, 1, length(keys(result.header)))
        weight_pos = (result.ttest) ? 4 : 2

        all_vars = all_variables(result.expvars, result.fixedvars)
        @inbounds @simd for var in all_vars
            obs = result.results[:, result.header[Symbol(string(var, "_b"))]]
            if result.ttest
                obs = hcat(obs, result.results[:, result.header[Symbol(string(var, "_bstd"))]])
                obs = hcat(obs, result.results[:, result.header[Symbol(string(var, "_t"))]])
            end
            obs = hcat(obs, result.results[:, result.header[:weight]])
            obs = obs[findall(x -> !isnan(obs[x, 1]), 1:size(obs, 1)), :]
            obs[:, weight_pos] /= sum(obs[:, weight_pos])
            result.average[result.header[Symbol(string(var, "_b"))]] = sum(obs[:, 1] .* obs[:, weight_pos])
            if result.ttest
                result.average[result.header[Symbol(string(var, "_bstd"))]] = sum(obs[:, 2] .* obs[:, weight_pos])
                result.average[result.header[Symbol(string(var, "_t"))]] = sum(obs[:, 3] .* obs[:, weight_pos])
            end
        end
        if result.paneltests !== nothing && result.paneltests
            statistics = [:nobs, :F, :order, :anovaftest, :bplmtest]
        else
            statistics = [:nobs, :F, :order]
        end
        @inbounds @simd for statistic in statistics
            result.average[result.header[statistic]] = sum(result.results[:, result.header[statistic]] .* result.results[:, result.header[:weight]])
        end
    end
    if result.orderresults
        result.onmessage("Sorting results")
        result.results = gsregsortrows(result.results, [result.header[:order]]; rev = true)
        result.bestresult = result.results[1, :]
        result.bestmodelindex = 1
    else
        result.onmessage("Looking for the best result")
        max_order = result.results[1, result.header[:order]]
        best_result_index = 1
        @inbounds @simd for i in 1:num_operations
            if result.results[i, result.header[:order]] > max_order
                max_order = result.results[i, result.header[:order]]
                best_result_index = i
            end
        end
        result.bestresult = result.results[best_result_index, :]
        result.bestmodelindex = best_result_index
    end
end

function to_string(result::GSRegResult)
    out = ""
    out *= @sprintf("\n")
    out *= @sprintf("══════════════════════════════════════════════════════════════════════════════\n")
    out *= @sprintf("                              Best model results                              \n")
    out *= @sprintf("══════════════════════════════════════════════════════════════════════════════\n")
    out *= @sprintf("                                                                              \n")
    out *= @sprintf("                                     Dependent variable: %s                   \n", result.depvar)
    out *= @sprintf("                                     ─────────────────────────────────────────\n")
    out *= @sprintf("                                                                              \n")
    out *= @sprintf(" Selected covariates                 Coef.")
    if result.ttest
        out *= @sprintf("        Std.         t-test")
    end
    out *= @sprintf("\n")
    out *= @sprintf("──────────────────────────────────────────────────────────────────────────────\n")
    all_vars = all_variables(result.expvars, result.fixedvars)
    for varname in all_vars
        # a covariate that the model leaves out has no coefficient
        isnan(result.bestresult[result.header[Symbol(string(varname, "_b"))]]) && continue
        out *= @sprintf(" %-35s", varname)
        out *= @sprintf(" %-10f", result.bestresult[result.header[Symbol(string(varname, "_b"))]])
        if result.ttest
            out *= @sprintf("   %-10f", result.bestresult[result.header[Symbol(string(varname, "_bstd"))]])
            out *= @sprintf("   %-10f", result.bestresult[result.header[Symbol(string(varname, "_t"))]])
        end
        out *= @sprintf("\n")
    end
    out *= @sprintf("──────────────────────────────────────────────────────────────────────────────\n")
    out *= @sprintf(" Estimator                           %-10s\n", result.estimator)
    out *= @sprintf(" Method                              %-10s\n", result.method)
    out *= @sprintf(" Observations                        %-10d\n", result.bestresult[result.header[:nobs]])
    out *= @sprintf(" F-statistic                         %-10f\n", result.bestresult[result.header[:F]])
    if result.paneltests !== nothing && result.paneltests
        out *= @sprintf(" ANOVA F-test                        %-10f\n", result.bestresult[result.header[:anovaftest]])
    end
    shown_criteria = result.outsample > 0 ? union(result.criteria, [:rmseout]) : result.criteria
    @inbounds @simd for criteria in shown_criteria
        if AVAILABLE_CRITERIA[criteria]["verbose_show"]
            out *= @sprintf(" %-30s      %-10f\n", AVAILABLE_CRITERIA[criteria]["verbose_title"], result.bestresult[result.header[criteria]])
        end
    end
    if !result.modelavg
        out *= @sprintf("──────────────────────────────────────────────────────────────────────────────\n")
    end
    if result.modelavg
        out *= @sprintf("\n")
        out *= @sprintf("\n")
        out *= @sprintf("══════════════════════════════════════════════════════════════════════════════\n")
        out *= @sprintf("                            Model averaging results                           \n")
        out *= @sprintf("══════════════════════════════════════════════════════════════════════════════\n")
        out *= @sprintf("                                                                              \n")
        out *= @sprintf("                                     Dependent variable: %s                   \n", result.depvar)
        out *= @sprintf("                                     ─────────────────────────────────────────\n")
        out *= @sprintf("                                                                              \n")
        out *= @sprintf(" Covariates                          Coef.")
        if result.ttest
            out *= @sprintf("        Std.         t-test")
        end
        out *= @sprintf("\n")
        out *= @sprintf("──────────────────────────────────────────────────────────────────────────────\n")
        @inbounds @simd for varname in all_vars
            out *= @sprintf(" %-35s", varname)
            out *= @sprintf(" %-10f", result.average[result.header[Symbol(string(varname, "_b"))]])
            if result.ttest
                out *= @sprintf("   %-10f", result.average[result.header[Symbol(string(varname, "_bstd"))]])
                out *= @sprintf("   %-10f", result.average[result.header[Symbol(string(varname, "_t"))]])
            end
            out *= @sprintf("\n")
        end
        out *= @sprintf("──────────────────────────────────────────────────────────────────────────────\n")
        out *= @sprintf(" Estimator                           %-10s\n", result.estimator)
        out *= @sprintf(" Method                              %-10s\n", result.method)
        out *= @sprintf(" Observations                        %-10d\n", result.average[result.header[:nobs]])
        out *= @sprintf(" F-statistic                         %-10f\n", result.average[result.header[:F]])
        if result.paneltests !== nothing && result.paneltests
            out *= @sprintf(" ANOVA F-test                        %-10f\n", result.average[result.header[:anovaftest]])
        end
        out *= @sprintf(" Combined criteria                   %-10f\n", result.average[result.header[:order]])
        out *= @sprintf("──────────────────────────────────────────────────────────────────────────────\n")
    end
    return out
end
Base.show(io::IO, result::GSRegResult) = print(io, to_string(result))
