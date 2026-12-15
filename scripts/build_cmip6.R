# Optional: rebuild the ensemble from annual regional model components.
args <- commandArgs(TRUE)
stopifnot(length(args)==1)
source("scripts/hcsi.R")
years <- 1850:2100
standardize <- function(x) {
  ref <- x[years<=2000]
  (x-mean(ref,na.rm=TRUE))/sd(ref,na.rm=TRUE)
}
index <- function(path) {
  a <- read.csv(path)
  stopifnot(identical(a$year,years))
  parts <- a[,c("pr_mjj","tasmax_mjjas_c","vpd_jfmam_kpa","vpd_5yr_kpa")]
  standardize(drop(sapply(parts,standardize) %*% coefficients_hcsi))
}
regions <- c(pyrenees="Pyrenees",alps="European Alps",rockies="Rocky Mountains",tibetan_plateau="Tibetan Plateau")
ensemble <- lapply(names(regions),function(region){
  files <- list.files(args[1],pattern=paste0("^hcsi_",region,"_.*_historical_ssp245[.]csv$"),full.names=TRUE)
  stopifnot(length(files)==10)
  models <- sapply(files,index)
  colnames(models) <- sub("_historical_ssp245.csv$","",basename(files))
  print(c(region,mean(colMeans(models[years>=2081,],na.rm=TRUE)),sum(colMeans(models[years>=2081,],na.rm=TRUE)>mean(tail(read_hcsi(".")$HCSI,23)))))
  data.frame(region=unname(regions[region]),year=years,annual=rowMeans(models),
             analogue_sd=as.numeric(filter(rowMeans(models),rep(1/11,11))))
})
write.csv(do.call(rbind,ensemble)[,1:4],"data/processed/cmip6_trajectories.csv",row.names=FALSE)
