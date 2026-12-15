# Mountain hydroclimatic stress analysis

Code and processed data used to analyse the Hydroclimatic Stress Index (HCSI) reconstruction and its instrumental and CMIP6 comparisons.

## Reproduce the analysis

The paired risk ratios are calculated in R (4.3.3, gbm 2.2.2). Run `Rscript scripts/06_paired_attribution.R` from the repository root to reproduce [the estimates and intervals](results/paired_attribution.csv). The separate Python comparison uses the versions in `requirements.txt`.

```r
install.packages(c("ggplot2", "jsonlite", "zoo", "gbm"))
```

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
Rscript scripts/run_all.R
```

The scripts write summary tables to `results/` and figures to `figures/`.

The four edited manuscript figures are stored as vector PDFs in `figures/final/`. These are archived submission figures, not regenerated outputs. In particular, use the recalculated tables below for model comparisons.

## Repository contents

- `data/input/proxy_components.csv`: standardized proxy components used to calculate the HCSI.
- `data/input/hcsi.csv`: historical Composite_A and its uncertainty interval, preserved for provenance only. No script uses this file.
- `data/input/instrumental_pyrenees.csv`: annual Pyrenean precipitation, temperature and vapour-pressure deficit.
- `data/input/spei12.csv`: annual 12-month SPEI series used for the independent validation.
- `data/input/climate_drivers.csv`: annual natural and external drivers used in the attribution models.
- `data/processed/cmip6_trajectories.csv`: regional ten-model means and centred 11-year means, recalculated with the same coefficients as the proxies.
- `scripts/01_hcsi_decomposition.R`: fixed-weight supply and demand decomposition, instrumental comparison, uncertainty estimates and sensitivity tests.
- `scripts/02_extreme_events.R`: dry-warm and cool-wet years based on the ±1.5 standard-deviation threshold.
- `scripts/03_cmip6_baseline.R`: common-baseline sensitivity test for the reconstruction and CMIP6 analogue.
- `scripts/04_make_figures.R`: figures based on the calculated results.
- `scripts/05_attribution_models.py`: linear and gradient-boosting models for the factual and resampled-forcing experiments.
- `scripts/README_attribution.md`: inputs, model settings, counterfactual experiments and outputs for the attribution analysis.
- `scripts/06_paired_attribution.R`: buffered cross-validation, paired counterfactual, risk ratios and sensitivity to proxy weights and exclusions.
- `scripts/07_historical_comparison.R`: historical correlations and paired block-bootstrap intervals.
- `scripts/run_all.R`: runs the R analyses and the Python model comparison.
- `figures/final/`: edited vector PDFs of the four manuscript figures.

## HCSI definition

The original coefficients in `scripts/hcsi.R` are fixed. They reproduce the archived weighted sum and are not the normalized squares of the reported calibration correlations.

```text
supply = -0.24 × Z(TRW)
demand = 0.38 × Z(MXD) + 0.12 × Z(lake calcite) + 0.24 × Z(cave oxygen isotopes)
HCSI = standardize(supply + demand, 1602–2022)
```

Component contributions are centred separately and divided by the standard deviation of their sum. The scripts verify the result against `Composite_z_clipped` before using that archived series for attribution. The proxy comparison uses 1900–1979 and 1980–2022; instrumental data start in 1901.

CMIP6 uses the same coefficients for May–July precipitation, May–September maximum temperature, January–May VPD and the centred five-year mean of annual VPD. Each component and the final analogue are standardized within model and region over 1850–2000. Script 03 reports the first crossing of each benchmark from 2015 and the first five-year run above the common benchmark. To rebuild the processed ensemble from external annual component files, run `Rscript scripts/build_cmip6.R DIRECTORY` from the repository root. The script specifies the required filenames and columns.

## Attribution analysis

For 1980–2022, the estimated risk ratio for HCSI ≥ 1.5 SD is 10.6 (95% CI 7.3–13.4) for the original reconstruction. See [Attribution methods](scripts/README_attribution.md).

The Python script adapted from Ivan Alfaro’s `Script_ML_Python.py` compares linear regression and gradient boosting with shuffled years and refitted counterfactual models. Its predictions are not inputs to the paired risk ratios.

## Data provenance

The files in `data/input/` are processed inputs from the manuscript analysis. The source publications and data products are cited in the manuscript.
