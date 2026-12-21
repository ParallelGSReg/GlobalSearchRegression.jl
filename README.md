# GlobalSearchRegression [![Tests](https://github.com/ParallelGSReg/GlobalSearchRegression.jl/actions/workflows/tests.yaml/badge.svg?branch=main)](https://github.com/ParallelGSReg/GlobalSearchRegression.jl/actions/workflows/tests.yaml) [![codecov](https://codecov.io/gh/ParallelGSReg/GlobalSearchRegression.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/ParallelGSReg/GlobalSearchRegression.jl) [![Docs](https://img.shields.io/badge/docs-latest-blue.svg)](https://parallelgsreg.github.io/GlobalSearchRegression.jl/) [![DOI](https://zenodo.org/badge/127349945.svg)](https://doi.org/10.5281/zenodo.3962666)

## Abstract

GlobalSearchRegression is both the world-fastest all-subset-regression command (a widespread tool for automatic model/feature selection) and a first-step to develop a coherent framework to [merge](http://web.stanford.edu/class/ee380/Abstracts/140129-slides-Machine-Learning-and-Econometrics.pdf) Machine Learning and Econometric algorithms.

Written in Julia, it is a High Performance Computing version of the [Stata-gsreg](https://www.researchgate.net/profile/Pablo_Gluzmann/publication/264782750_Global_Search_Regression_A_New_Automatic_Model-selection_Technique_for_Cross-section_Time-series_and_Panel-data_Regressions/links/53eed18a0cf23733e812c10d/Global-Search-Regression-A-New-Automatic-Model-selection-Technique-for-Cross-section-Time-series-and-Panel-data-Regressions.pdf?origin=publication_detail) command (get the [original Stata code](https://ideas.repec.org/c/boc/bocode/s457737.html)). In a multicore personal computer (we use a Threadripper 1950x build for benchmarks), it runs up-to 3165 times faster than the original Stata-code and up-to 197 times faster than well-known R-alternatives ([pdredge](https://www.rdocumentation.org/packages/MuMIn/versions/1.42.1/topics/pdredge)).

Notwithstanding, GlobalSearchRegression main focus is not only on execution-times but also on progressively combining Machine Learning  algorithms with Econometric diagnosis tools to simplify embarrassingly parallel quantitative-research. An experimental Graphical User Interface ([GUI](https://github.com/ParallelGSReg/GlobalSearchRegressionGUI.jl)) was developed for an earlier version and is now archived.

In a Machine Learning environment (e.g. problems focusing on predictive analysis / forecasting accuracy) there is an increasing universe of “training/test” algorithms (many of them showing very interesting performance in Julia) to compare alternative results and find-out a suitable model.

However, problems focusing on causal inference require five important econometric features: 1) Parsimony (to avoid very large atheoretical models); 2) Interpretability (for causal inference, rejecting “intuition-loss” transformation and/or complex combinations); 3) Across-models sensitivity analysis (uncertainty is the only certainty; parameter distributions are preferred against “best-model” unique results); 4) Robustness to time series and panel data information (preventing the use of raw bootstrapping or random subsample selection for training and test sets); and 5) advanced residual properties (e.g. going beyond the i.i.d assumption and looking for additional panel structure properties -for each model being evaluated-, which force a departure from many traditional machine learning algorithms).

For all these reasons, researchers increasingly prefer advanced all-subset-regression approaches, choosing among alternative models by means of in-sample and/or out-of-sample criteria, model averaging results, bayesian priors for theoretical bounds on covariates coefficients and different residual constraints. While still unfeasible for large problems (choosing among hundreds of covariates), hardware and software innovations allow researchers to implement this approach in many different scientific projects, choosing among one billion models in a few hours using standard personal computers.

## Installation

GlobalSearchRegression is tested on [Julia](https://julialang.org/downloads/) 1.10 (the long-term support release) and on the latest release; we recommend installing Julia with [juliaup](https://github.com/JuliaLang/juliaup). Then, start Julia and type "]" (without double quotes) to open the package manager.

```julia
julia> ]
pkg>
```

After that, just install GlobalSearchRegression by typing "add GlobalSearchRegression"

```julia
pkg> add GlobalSearchRegression
```

Optionally, some users could also find interesting to install CSV and DataFrames packages to allow for additional I/O functionalities.

```julia
pkg> add CSV DataFrames
```

## Basic Usage

To run the simplest analysis just type:

```julia
julia> using GlobalSearchRegression, DelimitedFiles
julia> data = readdlm("path_to_your_data/your_data.csv", ',', header=true)
```

and

```julia
julia> gsreg("your_dependent_variable your_explanatory_variable_1 your_explanatory_variable_2 your_explanatory_variable_3 your_explanatory_variable_4", data)
```

or

```julia
julia> gsreg("your_dependent_variable *", data)
```

It performs an Ordinary Least Squares - all subset regression (OLS-ASR) approach to choose the best model among 2<sup>n</sup>-1 alternatives (in terms of in-sample accuracy, using the Akaike information criterion, AIC), where:

* DelimitedFiles is the Julia built-in package we use to read data from csv files (through its readdlm function). With header=true, readdlm returns the data and the first row (the variable names) together, and gsreg takes that result as it is;
* "path_to_your_data/your_data.csv" is a string that identifies your comma-separated database. It's assumed that your database first row is used to identify variable names;
* gsreg is the GlobalSearchRegression function that estimates all-subset-regressions (e.g. all-possible covariate combinations). In its simplest form, it has two arguments separated by a comma;
* The first gsreg argument is the general unrestricted model (GUM). It must be typed between double quotes. Its first string is the dependent variable name (csv-file names must be respected, remember that Julia is case sensitive). After that, you can include as many explanatory variables as you want. Alternative, you can replace covariates by wildcars as in the example above (e.g. *for all other variables in the csv-files, or qwert* for all other variables in the csv-file with names starting by "qwert"); and
* The second gsreg argument is the object containing your database: a DataFrame, or a matrix with its variable names in the datanames option, as in the example above. Only the variables the model uses are kept, and every row with a missing value in any of them is dropped before the estimation.

## Advanced usage

### Alternative data input

Databases can also be handled with the CSV and DataFrames packages, installed with `add CSV DataFrames` in the package manager. With a DataFrame, the variable names come from its columns and the datanames option is not needed:

```julia
julia> using GlobalSearchRegression, CSV, DataFrames
julia> data = CSV.read("path_to_your_data/your_data.csv", DataFrame)
julia> gsreg("y *", data)
```

### Alternative GUM syntax

The general unrestricted model (GUM; the gsreg function first argument) can be written in many different ways, looking for a smooth transition for R and Stata users.

```julia
# Stata like
julia> gsreg("y x1 x2 x3", data)

# R like
julia> gsreg("y ~ x1 + x2 + x3", data)

# Strings separated with comma
julia> gsreg("y,x1,x2,x3", data)

# Array of strings
julia> gsreg(["y", "x1", "x2", "x3"], data)

# Using wildcards
julia> gsreg("y *", data)
julia> gsreg("y x*", data)
julia> gsreg("y x1 z*", data)
julia> gsreg("y ~ x*", data)
julia> gsreg("y ~ .", data)
```

A wildcard selects every variable whose name starts with the text before it, except the panel_id variable; "." works as "*". A term that is exactly the name of a variable is that variable, even if it ends with a dot. Spaces around the commas and the signs do not matter.

### Additional options

GlobalSearchRegression advanced properties include almost all Stata-GSREG options but also additional features. Overall, our Julia's version has the following options:

* intercept::Union{Nothing, Bool}: by default the GUM includes an intercept as a fixed covariate (e.g. it's included in every model). Alternatively, users can erase it by selecting the intercept=false boolean option.
* estimator::Union{Nothing, String}: can be either "ols" (the default) or "ols_fe". The latter performs the OLS estimator on the modified panel dataset obtained from applying the "within transformation" to the original data. panel_id and time options must be identified to use estimator="ols_fe", and estimator="ols_fe" is required whenever panel_id is identified.
* fixedvars::Union{Nothing, Symbol, Vector{Symbol}}: if you have some interest variables that should remain ubiquitous, use this gsreg option to identify variables that will be used in all regressions (i.e. fixedvars = [:x1, :x2]). fixedvars cannot be also included in the equation.
* outsample::Union{Nothing, Int}: it identifies how many observations will be left for forecasting purposes (e.g. outsample = 10 indicates that the last 10 observations will not be used in the OLS estimation, remaining available for out-of-sample accuracy calculations). In a panel data context, outsample observations will be identified on a panel_id basis (i.e. the last 10 observations of each panel group), and every group needs at least outsample + 2 observations. The in-sample must keep at least 20 observations plus one per covariate, after dropping the rows with missing values. The fixed effects are estimated without the held-out observations, which are then predicted with them.
* criteria::Union{Nothing, Symbol, Vector{Symbol}}: there are 8 different criteria (which must be included as symbols) to evaluate alternative models. For in-sample adjustment, user can choose one or many among the following: Adjusted R<sup>2</sup> (:r2adj), Bayesian information criteria (:bic), Akaike and Corrected Akaike information criteria (:aic and :aicc), Mallows's Cp statistic (:cp), Sum of squared errors (also known as Residual sum of squares, :sse) and the Root mean square error (:rmse). For out-of-sample accuracy, there is available the out-of-sample root mean square error (:rmseout), which requires the outsample option. With outsample, rmseout is always reported, but it only ranks the models if it is among the criteria. The default is :aic, or :rmseout when outsample is set. Users are free to combine in-sample and out-of-sample information criteria, as well as many different in-sample criteria. For each alternative model, GlobalSearchRegression will calculate a composite ordering variable (the order column of the results) defined as the equally-weighted average of normalized (to guarantee equal weights) and harmonized (to ensure that higher values always identify better models) user's specified criteria. The best model is the one with the highest ordering variable. A criterion on which every model ties does not rank. As in Stata's estat ic, the Akaike and Bayesian criteria are -2 times the log-likelihood plus 2 times ncoef and plus ncoef times log(nobs), and the corrected Akaike criterion adds 2 ncoef (ncoef + 1) / (nobs - ncoef - 1) to the first. The root mean square error divides sse by the residual degrees of freedom, as the Root MSE of Stata's regress and the sigma_e of xtreg, fe; the out-of-sample one divides by the number of held-out observations. Mallows's Cp is the model's sse divided by the residual variance of the model with every covariate, minus nobs, plus 2 times ncoef; it is computed once all models are estimated.
* ttest::Union{Nothing, Bool}: by default there is no t-test (to resemble similar R packages), but users can activate it by using the boolean option ttest=true. Each model then also stores the standard error and the t statistic of every coefficient.
* vce::Union{Nothing, String}: if ttest=true, you can also use available covariance corrections to improve ttest calculations. For cross-section and time series data, you can set vce="robust" to use the White correction with Stata's small-sample adjustment, N/(N-K) (HC1). For panel data, vce="cluster" adjusts for correlated errors within clusters (panel_id units); as in Stata's xtreg, fe, vce="robust" gives the same result there. With vce, the F column holds the Wald F of that covariance for the coefficients other than the constant, as regress and xtreg, fe print it; it is NaN when there are no more clusters than those coefficients.
* method::Union{Nothing, String}: this option has 9 valid entries ("qr_64", "cho_64", "svd_64", "qr_32", "cho_32", "svd_32", "qr_16", "cho_16", "svd_16") that can be used to alternatively run estimations with three different matrix factorization alternatives (QR, Cholesky and Singular Value Decomposition) and three different datatypes alternatives (Float16, Float32 or Float64). The default is method="qr_32". The data is converted once to the selected datatype, so every reported number has that precision. It must be noticed that Float16 only improves performance in those architectures where FPU allows Float16 arithmetic operations without conversions to Float32 (like Aarch64).
* modelavg::Union{Nothing, Bool}: by default, GlobalSearchRegression identifies the best model in terms of user' specified criteria. Complementarily, by setting the boolean modelavg option to true (modelavg=true), users will be able to obtain across-models' average coefficients, t-tests and additional statistics (using exponential weights based on the -potentially composite- ordering variable defined in the criteria option). Each alternative model has a weight given by w1/sum(w1), where w1 is defined as exp(-delta/2) and delta is equal to max(ordering variable)-(ordering variable). The average of each covariate renormalizes the weights over the models that include it.
* time::Union{Nothing, Symbol, String}: this option determines which variable will be used to date (and pre-sort) observations. Time variable must be included as a Symbol or String (e.g. time=:x1 or time="x1"). Differences and lags are only taken between consecutive periods, as in Stata: a row whose previous period is missing from the data, or was dropped for a missing value, has no lag, and the serial correlation test leaves it out. The length of a period is the shortest step between the times of the data, so yearly data every second year has a lag in each row. Whole-number times (a year, or a count of months or quarters) show every gap; other times, such as dates or text, are numbered in order, so a period that no row has is not seen: in panel data the serial correlation test needs whole numbers and stops with an error otherwise. A row without a time value counts for the estimates, but outsample does not hold it out and the serial correlation test leaves it out; in panel data it is dropped. By using this option, additional residuals tests are enabled.
* panel_id::Union{Nothing, Symbol, String}: this option identifies the name of the variable containing panel groups identifiers (receives the argument both as a String or a Symbol). Its values can be of any type, with the same -and unique- identifier for each element of the same group.
* residualtests::Union{Nothing, Bool}: normality, heteroskedasticity and serial correlation tests will be performed when this boolean option is set to true (default is residualtests = nothing). Jarque-Bera statistic will be used to test for gaussian residuals. If panel_id is not defined, data will be treated as cross-section or time-series (depending on time option values) and the White test will be used to check for heteroskedasticity. Otherwise, the modified Wald statistic will be computed to test for heteroskedasticity in a panel data context (as in the xttest3 Stata package). If time variable is defined (in the time option), serial correlation test will also be estimated: the Breusch-Godfrey test (one lag) for time series and the Wooldridge test for panel data (as in the xtserial Stata package). For each model, residual tests p-values will be saved into the normtest, hettest and corrtest columns of the model results, that can be exported to a csv file using the resultscsv option.
* paneltests::Union{Nothing, Bool}: if panel_id is identified, fixed-effects estimations can include additional tests. When paneltests=true, the F-test that all u_i = 0 (the fixed-effects model against pooled OLS, as xtreg, fe reports it) and the Breusch-Pagan Lagrange Multiplier test (to check for cross-sectional independence, as in the xttest2 Stata package; with unbalanced panels, it uses the periods that each pair of panels shares, because xttest2 rejects too often there) will be computed and stored in model results: anovaftest holds the F statistic (not a p-value) and bplmtest holds the p-value.
* resultscsv::Union{Nothing, String}: the string used in this option will define the name of the CSV file to be created into the working directory with output results, one row per model. A second file, with `_OBM` before the extension (results.csv and results_OBM.csv), holds the best model's row. By default, no CSV file is created (only main results are displayed in the REPL).
* summary::Union{Nothing, String}: the name of a text file where the printed summary of the best model (and of the model averages, when modelavg=true) will be written. By default, no file is created.
* orderresults::Union{Nothing, Bool}: a boolean option to determine whether models should be sorted (by the composite ordering variable, best first) or not. By default there is no sorting performed (orderresults=false). It must be noticed that setting orderresults=true and method="svd_64" will significantly increase execution times.
* parallel::Union{Nothing, Int}: the most important option. It defines how many workers will be assigned to GlobalSearchRegression in order to parallelize calculations; it cannot exceed the number of available workers (nworkers()), and by default all of them are used. Using physical cores, speed-up is impressive. It is even superlinear with small databases (exploiting LLC multiplication). Notwithstanding, speed-up efficiency decreases with logical cores (e.g. enabling hyperthreading). In order to use this option, julia must be initialized with the -p auto option or additional processors must be enabled (with the addprocs(#) option, see the example below). Otherwise, Julia will only use one core and the parallel option of GlobalSearchRegression will not be available.
* datanames::Union{Nothing, Vector{String}, Vector{Symbol}}: the variable names, required when the data is a matrix instead of a DataFrame (see the basic usage above).
* onmessage::Union{Nothing, Function}: a function that receives the progress messages (e.g. "Doing 32767 regressions"). By default they are not shown.

### Results

gsreg returns a GSRegResult object; printing it (println(result)) shows the best model and, with modelavg=true, the model averages. Its main fields are:

* results: a matrix with one row per model. Its columns are the model index (which encodes the covariates the model includes), the coefficient of each covariate (named like x1_b) and, with ttest=true, its standard error (x1_bstd) and t statistic (x1_t), then nobs, ncoef, sse, r2, F, rmse, the selected criteria, the composite ordering variable (order), the residual and panel tests and, with modelavg=true, the weight of each model. A covariate that a model leaves out is NaN in that row.
* header: a dictionary from each column name to its position in results (e.g. result.results[:, result.header[:x1_b]]).
* bestmodelindex and bestresult: the position and the row of the best model.
* average: the model-averaging results, when modelavg=true.

The export_csv(filename, result) function writes the same CSV files as the resultscsv option, and to_string(result) returns the printed summary as a string.

## Full-syntax example

This is a full-syntax example, assuming GlobalSearchRegression and DataFrames are already installed in a quad-core personal computer.
To enable parallelism, the Distributed package (including its addprocs command) must be activated before GlobalSearchRegression (in three different lines, one for Distributed, one for addprocs() and the other for GlobalSearchRegreesion, see the example below).

* For simulated time series data

```julia
# The first four lines are used to simulate data with random variables
julia> using DataFrames

julia> data = DataFrame([Vector{Union{Float64, Missing}}(rand(100)) for _ in 1:16], :auto)
julia> headers = [ :y ; [ Symbol("x$i") for i = 1:size(data, 2) - 1 ] ]
julia> rename!(data, headers)

# The following two lines enable multicore calculations
julia> using Distributed
julia> addprocs(4)
# Next line defines the working directory (where output results will be saved), for example:
julia> cd("c:\\")  # in Windows, or
julia> cd("/home/")  # in Linux
# Final two lines are used to perform all-subset-regression
julia> using GlobalSearchRegression
julia> gsreg(
       "y x2 x3 x4 x5 x6 x7 x8 x9 x10 x11 x12 x13 x14 x15", data,
       intercept=true,
       outsample=10,
       criteria=[:r2adj, :bic, :aic, :aicc, :cp, :rmse, :rmseout, :sse],
       ttest=true,
       method="svd_64",
       modelavg=true,
       residualtests=true,
       time=:x1,
       resultscsv="output.csv",
       parallel=4,
       orderresults=false
       )
```

* For panel data

```julia
julia> using DataFrames, Distributions, LinearAlgebra

# Artificial panel database creation
julia> N, T, K= 20, 500, 4
julia> correlation_matrix = [
       1.0  0.8  0.3  0.2
       0.8  1.0  0.4  0.3
       0.3  0.4  1.0  0.2
       0.2  0.3  0.2  1.0
       ]
julia> L = cholesky(correlation_matrix).L
julia> X = [L * rand(Normal(), K) for _ in 1:(N * T)]
julia> X = reduce(hcat, X)'
julia> panel_data = DataFrame(X, [:x1, :x2, :x3, :x4])
julia> panel_data[!, :id] = repeat(1:N, inner = T)
julia> panel_data[!, :time] = repeat(1:T, outer = N)
julia> alpha = rand(Normal(), N) .* 10  
julia> beta = [1.0, 0.6, 0.3, 0.15]  
julia> constant  = 2
julia> panel_data[!, :y] = [constant + alpha[panel_data[i, :id]] + dot(beta, panel_data[i, [:x1, :x2, :x3, :x4]]) + rand(Normal()) for i in 1:(N * T)]

# Parallel execution settings
julia> using Distributed
julia> addprocs()
julia> n = nworkers()

# GlobalSearchRegression implementation
julia> using GlobalSearchRegression
julia> model=gsreg(
                   "y x1 x3",
                   panel_data;
                   fixedvars = [:x2, :x4],
                   time = :time,
                   panel_id = :id,
                   estimator = "ols_fe",
                   method="cho_32",
                   ttest=true,
                   residualtests = true,
                   paneltests = true,
                   criteria=[:r2adj, :bic, :aic],
                   modelavg=true,
                   resultscsv="panel_data4.csv",
                   parallel=2
                   )
julia> println(model)
```

## Limitations

GlobalSearchRegression.jl is not able to handle databases with perfectly-collinear covariates. An error message will name the variables that are a linear combination of the others (with the constant or, in panel data, the fixed effects), and users will have to leave them out. How close to collinear the covariates can be depends on the method: the `_64` ones tolerate much more than the `_32` ones, and svd and qr more than cho. Similarly, it is not possible yet to include categorical variables as potential covariates. They should be transformed into dummmy variables before using GlobalSearchRegression.jl. Finally, string variables are not allowed, and neither are NaN or infinite values: use missing for the values to leave out.

## Credits

The GSReg module, which perform regression analysis, was written primarily by [Demian Panigo](https://github.com/dpanigo/), [Pablo Gluzmann](https://github.com/PabloGluzmann), [Valentín Mari](https://github.com/vmari/), [Adán Mauri Ungaro](https://github.com/adanmauri/) and [Nicolas Monzon](https://github.com/nicomzn) with the collaboration of [Esteban Mocskos](https://github.com/emocskos). The GlobalSearchRegression.jl module was inpired by GSReg for Stata, written by [Pablo Gluzmann](https://github.com/PabloGluzmann) and [Demian Panigo](https://github.com/dpanigo/).
