# TRW, MXD, lake calcite, cave oxygen isotopes, before standardisation.
coefficients_hcsi <- c(-0.24, 0.38, 0.12, 0.24)
read_hcsi <- function(root) {
  z <- read.csv(file.path(root,"data/input/proxy_components.csv"))
  stopifnot(identical(z$Year,1602:2022))
  x <- as.matrix(z[,c("PCP_z","Temp_MXDproxy_z","Lake_VPD_thickness_z","Speleothem_VPD_z")])
  a <- sweep(x, 2, coefficients_hcsi, "*")
  stopifnot(max(abs(rowSums(a)-z$Composite_weighted)) < 1e-7)
  a <- scale(a, scale=FALSE) / sd(rowSums(a))
  stopifnot(max(abs(rowSums(a)-z$Composite_z_clipped)) < 1e-7)
  z$supply <- a[,1]
  z$tmax <- a[,2]
  z$vpd_jfmam <- a[,3]
  z$vpd_5yr <- a[,4]
  z$demand <- rowSums(a[,2:4])
  z$HCSI <- z$Composite_z_clipped
  z
}
