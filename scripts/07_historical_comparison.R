# Historical comparison using complete centred 11-year windows.
script <- sub("^--file=", "", grep("^--file=", commandArgs(), value=TRUE))
root <- dirname(dirname(normalizePath(script)))
source(file.path(root,"scripts/hcsi.R"))
h <- read_hcsi(root)
m <- subset(read.csv(file.path(root,"data/processed/cmip6_trajectories.csv")),region=="Pyrenees")
t <- 1950:2014
slopes <- coef(lm(cbind(h$HCSI[match(t,h$Year)],m$annual[match(t,m$year)])~t))[2,]*10
a <- subset(m,year<=2014 & is.finite(analogue_sd))
x <- cbind(a$analogue_sd,as.numeric(filter(h$HCSI,rep(1/11,11)))[match(a$year,h$Year)])
n <- nrow(x)
set.seed(20260824)
samples <- replicate(20000,as.vector(outer(0:14,sample.int(n,ceiling(n/15),TRUE)-1,"+"))[1:n]%%n+1)
summarise <- function(z){
  b <- apply(samples,2,function(i) cor(z[i,1],z[i,2]))
  c(r=cor(z[,1],z[,2]),quantile(b,c(.025,.975)))
}
out <- rbind(original=summarise(x),detrended=summarise(resid(lm(x~a$year))))
print(out)
print(slopes)
write.csv(data.frame(series=rownames(out),out,check.names=FALSE),file.path(root,"results/cmip6_historical.csv"),row.names=FALSE)
