#!/usr/bin/env Rscript
# Paired attribution of severe HCSI years, 1980-2022.
suppressPackageStartupMessages(library(gbm))
script <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
root <- dirname(dirname(normalizePath(script)))
DRIVERS <- file.path(root, "data/input/climate_drivers.csv")
TARGET <- file.path(root, "data/input/proxy_components.csv")
N_MEMBERS <- 4000L
N_BOOT <- 4000L
EVAL_START <- 1980L
EVAL_END <- 2022L
INTERVENTION_START <- 1900L
THRESHOLD <- 1.5
FOLD_SEED <- 42L
CV_BLOCK <- 5L
CV_BUFFER <- 5L
ENSEMBLE_SEED <- 20260815L
FORCING_BLOCK <- 5L
PRIMARY_RESIDUAL_BLOCK <- 5L

FEATURES <- c(
  "NAO", "AMO_scale", "ENSO", "Solar", "GHG", "Aerosols",
  "Volcanic_normalized"
)

circular_indices <- function(pool_n, out_n, block_length) {
  n_blocks <- ceiling(out_n / block_length)
  starts <- sample.int(pool_n, n_blocks, replace = TRUE)
  idx <- unlist(lapply(starts, function(s) {
    ((s - 1L + seq.int(0L, block_length - 1L)) %% pool_n) + 1L
  }), use.names = FALSE)
  idx[seq_len(out_n)]
}

r2 <- function(obs, pred) {
  1 - sum((obs - pred)^2) / sum((obs - mean(obs))^2)
}

read_inputs <- function() {
  drivers <- read.csv(DRIVERS, sep = ";", check.names = FALSE)
  target <- read.csv(TARGET, check.names = FALSE)
  dat <- merge(
    drivers,
    target[, c("Year", "Composite_z_clipped")],
    by = "Year",
    all = FALSE,
    sort = TRUE
  )

  # Eight initial solar entries are coded as zero although all physical TSI
  # values are around 1361 W m-2. Treat those sentinels as missing and use the
  # pre-1900 median rather than exposing the model to an artificial step.
  solar_sentinel <- dat$Solar < 1000
  solar_fill <- median(dat$Solar[dat$Year < INTERVENTION_START & !solar_sentinel])
  dat$Solar[solar_sentinel] <- solar_fill

  volcanic_log <- log1p(dat$Volcanic)
  dat$Volcanic_normalized <- 2 * (
    volcanic_log - min(volcanic_log)
  ) / (max(volcanic_log) - min(volcanic_log)) - 1

  stopifnot(!anyNA(dat[, c(FEATURES, "Composite_z_clipped")]))
  list(data = dat, n_solar_sentinels = sum(solar_sentinel), solar_fill = solar_fill)
}

make_buffered_block_folds <- function(
  n, k = 20L, block_length = CV_BLOCK, seed = FOLD_SEED
) {
  set.seed(seed)
  block_id <- ceiling(seq_len(n) / block_length)
  unique_blocks <- unique(block_id)
  shuffled_blocks <- sample(unique_blocks)
  block_fold <- setNames(rep(seq_len(k), length.out = length(unique_blocks)), shuffled_blocks)
  as.integer(block_fold[as.character(block_id)])
}


fit_oof_models <- function(dat, folds, buffer_years = CV_BUFFER) {
  formula <- reformulate(FEATURES, response = "Composite_z_clipped")
  models <- vector("list", max(folds))
  prediction <- rep(NA_real_, nrow(dat))

  for (fold in seq_len(max(folds))) {
    test <- folds == fold
    test_rows <- which(test)
    excluded <- vapply(seq_len(nrow(dat)), function(row) {
      any(abs(row - test_rows) <= buffer_years)
    }, logical(1))
    train <- !excluded
    model <- gbm(
      formula = formula,
      data = dat[train, ],
      distribution = "gaussian",
      n.trees = 100,
      interaction.depth = 3,
      shrinkage = 0.1,
      bag.fraction = 1,
      n.minobsinnode = 1,
      train.fraction = 1,
      verbose = FALSE
    )
    models[[fold]] <- model
    prediction[test] <- predict(model, dat[test, ], n.trees = 100)
  }
  list(models = models, prediction = prediction)
}

build_counterfactual_base <- function(dat, folds, models, eval_rows, pre_rows, replace_ghg=TRUE, replace_aerosols=TRUE) {
  n_eval <- length(eval_rows)
  pre_index <- matrix(NA_integer_, nrow = n_eval, ncol = N_MEMBERS)
  for (member in seq_len(N_MEMBERS)) {
    pre_index[, member] <- pre_rows[circular_indices(
      length(pre_rows), n_eval, FORCING_BLOCK
    )]
  }

  counter <- matrix(NA_real_, nrow = n_eval, ncol = N_MEMBERS)
  for (fold in seq_along(models)) {
    slots <- which(folds[eval_rows] == fold)
    if (!length(slots)) next
    stacked <- dat[rep(eval_rows[slots], times = N_MEMBERS), ]
    replacement <- as.vector(pre_index[slots, , drop = FALSE])
    if (replace_ghg) stacked$GHG <- dat$GHG[replacement]
    if (replace_aerosols) stacked$Aerosols <- dat$Aerosols[replacement]
    counter[slots, ] <- matrix(
      predict(models[[fold]], stacked, n.trees = 100),
      nrow = length(slots),
      ncol = N_MEMBERS
    )
  }
  counter
}

residual_matrix <- function(residual_pool, n_eval, block_length) {
  out <- matrix(NA_real_, nrow = n_eval, ncol = N_MEMBERS)
  for (member in seq_len(N_MEMBERS)) {
    out[, member] <- residual_pool[circular_indices(
      length(residual_pool), n_eval, block_length
    )]
  }
  out
}

rr_from_ensembles <- function(factual, counter, threshold, year_block, seed) {
  factual_event <- factual >= threshold
  counter_event <- counter >= threshold
  p_f_year <- rowMeans(factual_event)
  p_c_year <- rowMeans(counter_event)
  p_f <- mean(p_f_year)
  p_c <- mean(p_c_year)
  point_rr <- if (p_c == 0) Inf else p_f / p_c
  point_far <- if (is.finite(point_rr)) 1 - 1 / point_rr else 1

  set.seed(seed)
  rr_boot <- rep(NA_real_, N_BOOT)
  far_boot <- rep(NA_real_, N_BOOT)
  for (b in seq_len(N_BOOT)) {
    idx <- circular_indices(nrow(factual), nrow(factual), year_block)
    pf <- mean(p_f_year[idx])
    pc <- mean(p_c_year[idx])
    rr_boot[b] <- if (pc == 0) Inf else pf / pc
    far_boot[b] <- if (is.finite(rr_boot[b])) 1 - 1 / rr_boot[b] else 1
  }

  rr_quantile <- function(prob) {
    if (mean(is.infinite(rr_boot)) >= (1 - prob)) return(Inf)
    as.numeric(quantile(rr_boot, prob, type = 8, na.rm = TRUE))
  }

  member_pf <- colMeans(factual_event)
  member_pc <- colMeans(counter_event)
  member_rr <- ifelse(member_pc == 0, Inf, member_pf / member_pc)
  finite_member_rr <- member_rr[is.finite(member_rr)]

  list(
    summary = data.frame(
      p_factual = p_f,
      p_counterfactual = p_c,
      RR = point_rr,
      RR_95lo = rr_quantile(0.025),
      RR_95hi = rr_quantile(0.975),
      FAR = point_far,
      FAR_95lo = as.numeric(quantile(far_boot, 0.025, type = 8, na.rm = TRUE)),
      FAR_95hi = as.numeric(quantile(far_boot, 0.975, type = 8, na.rm = TRUE)),
      bootstrap_infinite_fraction = mean(is.infinite(rr_boot)),
      member_zero_counter_fraction = mean(member_pc == 0),
      member_RR_median_finite = if (length(finite_member_rr)) {
        median(finite_member_rr)
      } else {
        Inf
      }
    ),
    p_f_year = p_f_year,
    p_c_year = p_c_year,
    member = data.frame(
      member = seq_len(N_MEMBERS),
      p_factual = member_pf,
      p_counterfactual = member_pc,
      RR = member_rr
    )
  )
}

z <- read.csv(TARGET)
dat <- read_inputs()$data
stopifnot(identical(z$Year, 1602:2022), identical(dat$Year, z$Year))
X <- as.matrix(z[, c("PCP_z", "Temp_MXDproxy_z", "Lake_VPD_thickness_z", "Speleothem_VPD_z")])
X[, 1] <- -X[, 1]
source(file.path(root,"scripts","hcsi.R"))
original <- abs(coefficients_hcsi)
# Use the full calibration correlations before squaring and normalising.
weights <- list(
  Archived = original,
  Equal = rep(1, 4),
  # Hexadecimal literals preserve the exact doubles used in the tree fits.
  # Raw r: 0.595403, 0.721038, 0.466799, 0.782670
  Raw_r2 = c(0x1.30d8b3d403117p-1, 0x1.712be47081e56p-1, 0x1.de00863999639p-2, 0x1.90ba229c6f52dp-1)^2,
  # Detrended r: 0.549607, 0.707643, 0.391647, 0.370603
  Detrended_r2 = c(0x1.19660e04ea91dp-1, 0x1.6a502911b0365p-1, 0x1.910bcef8688cbp-2, 0x1.7b7f735b17ad5p-2)^2,
  No_cave = replace(original, 4, 0),
  No_lake = replace(original, 3, 0),
  No_lake_or_cave = replace(original, 3:4, 0),
  No_TRW = replace(original, 1, 0),
  No_MXD = replace(original, 2, 0)
)
modern <- which(dat$Year >= EVAL_START & dat$Year <= EVAL_END)
pre <- which(dat$Year < INTERVENTION_START)
analyse <- function(name) {
  w <- weights[[name]] / sum(weights[[name]])
  components <- sweep(X, 2, w, "*")
  H <- rowSums(scale(components, scale = FALSE) / sd(rowSums(components)))
  if (name == "Archived") {
    stopifnot(max(abs(H - z$Composite_z_clipped)) < 1e-7)
    H <- z$Composite_z_clipped
  }
  dat$Composite_z_clipped <- H
  folds <- make_buffered_block_folds(nrow(dat))
  fit <- fit_oof_models(dat, folds)
  set.seed(ENSEMBLE_SEED)
  cf <- build_counterfactual_base(dat, folds, fit$models, modern, pre)
  set.seed(ENSEMBLE_SEED + 1L)
  errors <- residual_matrix((H - fit$prediction)[pre], length(modern), PRIMARY_RESIDUAL_BLOCK)
  rr <- rr_from_ensembles(fit$prediction[modern] + errors, cf + errors,
                          THRESHOLD, PRIMARY_RESIDUAL_BLOCK, ENSEMBLE_SEED + 1001L)
  if (name == "Archived") {
    annual <- data.frame(Year=dat$Year[modern], HCSI=H[modern],
                         p_factual_exceedance=rr$p_f_year, p_counterfactual_exceedance=rr$p_c_year)
    write.csv(annual, file.path(root,"results/paired_annual.csv"), row.names=FALSE)
  }
  reported <- if (name == 'Archived' || startsWith(name, 'No_')) weights[[name]] else w
  data.frame(case = name, TRW = -reported[1], MXD = reported[2], lake = reported[3], cave = reported[4],
             modern43 = mean(H[modern]),
             prior43 = max(stats::filter(H[dat$Year < EVAL_START], rep(1/43, 43)), na.rm = TRUE),
             events = sum(H[modern] >= THRESHOLD), R2 = r2(H, fit$prediction),
             rr$summary[, 1:8], row.names = NULL)
}
dir.create(file.path(root,'results'), showWarnings=FALSE)
results <- do.call(rbind, lapply(names(weights), analyse))
dir.create(file.path(root, "results"), showWarnings = FALSE)
write.csv(results, file.path(root, "results/paired_attribution.csv"), row.names = FALSE)
print(results[, c("case", "events", "R2", "RR", "RR_95lo", "RR_95hi")], row.names = FALSE)

# Extension and forcing tests with the original coefficients.
parts <- sweep(X, 2, original / sum(original), "*")
parts <- scale(parts, scale=FALSE) / sd(rowSums(parts))
extended <- outer(z$Year, c(2015,2020,2002,2013), ">")
neutral <- rowSums(parts * !extended)
base_features <- FEATURES
controls <- list()
for (test in c("neutral","truncate","early","noModes","GHGonly","aerosolOnly","noVolcano")) {
  b <- dat
  FEATURES <- base_features
  if (test=="neutral") b$Composite_z_clipped <- neutral
  if (test=="truncate") b <- subset(b,Year<=2002)
  if (test=="noModes") FEATURES <- base_features[-(1:3)]
  if (test=="noVolcano") FEATURES <- base_features[-7]
  ix <- which(b$Year >= 1980 & (test!="early" | b$Year<=2002))
  folds <- make_buffered_block_folds(nrow(b))
  fit <- fit_oof_models(b,folds)
  set.seed(ENSEMBLE_SEED)
  cf <- build_counterfactual_base(b,folds,fit$models,ix,pre,
                                   test!="aerosolOnly",test!="GHGonly")
  set.seed(ENSEMBLE_SEED+1L)
  err <- residual_matrix((b$Composite_z_clipped-fit$prediction)[pre],length(ix),PRIMARY_RESIDUAL_BLOCK)
  rr <- rr_from_ensembles(fit$prediction[ix]+err,cf+err,THRESHOLD,
                          PRIMARY_RESIDUAL_BLOCK,ENSEMBLE_SEED+1001L)
  controls[[test]] <- data.frame(case=test,end_year=max(b$Year[ix]),n=length(ix),
                                  events=sum(b$Composite_z_clipped[ix]>=THRESHOLD),rr$summary[,1:5])
}
FEATURES <- base_features
write.csv(do.call(rbind,controls),file.path(root,"results/paired_controls.csv"),row.names=FALSE)
