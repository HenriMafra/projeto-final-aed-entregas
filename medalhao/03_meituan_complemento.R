# Complemento exploratório: entrega de refeições (Meituan, China, out/2022)
# This research was supported by data provided by Meituan.
# Dados: https://github.com/meituan/Meituan-INFORMS-TSL-Research-Challenge
# Licença CC BY-NC 4.0; o arquivo não é redistribuído neste projeto.
#
# Rscript medalhao/03_meituan_complemento.R caminho/all_waybill_info_meituan_0322.csv pasta_de_saida
args <- commandArgs(trailingOnly = TRUE)
arquivo <- if (length(args) >= 1) args[1] else file.choose()
pasta <- if (length(args) >= 2) args[2] else file.path(dirname(arquivo), "resultados_meituan")
dir.create(pasta, showWarnings = FALSE)

# ---- 1. Leitura e preparação ----
m <- read.csv(arquivo, stringsAsFactors = FALSE)
dia <- function(t) as.Date(as.POSIXct(t, origin = "1970-01-01", tz = "UTC") + 8 * 3600,
                           tz = "UTC")  # horário da China (UTC+8)
m$data <- dia(m$platform_order_time)

# Cada linha é um despacho; ficam os aceitos e entregues (um por pedido)
entregue <- m$is_courier_grabbed == 1 & m$arrive_time > 0
no_periodo <- m$data >= as.Date("2022-10-17") & m$data <= as.Date("2022-10-24")
usar <- entregue & m$is_prebook == 0 & no_periodo
x <- m[usar, ]
stopifnot(nrow(x) > 0, !anyDuplicated(x$order_id))

d <- data.frame(
  tempo    = (x$arrive_time - x$platform_order_time) / 60,
  prazo    = (x$estimate_arrived_time - x$platform_order_time) / 60,
  atraso   = (x$arrive_time - x$estimate_arrived_time) / 60,
  atrasado = x$arrive_time > x$estimate_arrived_time,
  data     = x$data,
  grupo    = factor(ifelse(format(x$data, "%u") %in% c("6", "7"),
                           "fim de semana", "dia util"),
                    levels = c("dia util", "fim de semana"))
)

resumo <- function(v) {
  c(n = length(v), media = mean(v), mediana = median(v), desvio = sd(v),
    minimo = min(v), q1 = unname(quantile(v, 0.25)),
    q3 = unname(quantile(v, 0.75)), maximo = max(v),
    assimetria = mean((v - mean(v))^3) / sd(v)^3)
}

dispersao <- function(z) {
  desvio <- abs(z$tempo - ave(z$tempo, z$grupo, FUN = median))
  escore <- qnorm((1 + rank(desvio) / (nrow(z) + 1)) / 2)
  tapply(escore, z$grupo, mean)
}

comparar <- function(z) {
  print(round(sapply(split(z$tempo, z$grupo), resumo), 2))
  cat("\nTaxa de atraso:\n")
  print(round(tapply(z$atrasado, z$grupo, mean), 4))
  cat("\n-- Teste F --\n")
  print(var.test(tempo ~ grupo, data = z))
  cat("-- Fligner-Killeen --\n")
  print(fligner.test(tempo ~ grupo, data = z))
  cat("Escore médio de dispersão:\n")
  print(round(dispersao(z), 3))
  cat("\n-- t de Welch --\n")
  print(t.test(tempo ~ grupo, data = z))
  cat("-- Mann-Whitney --\n")
  print(wilcox.test(tempo ~ grupo, data = z))
  cat("-- Proporção de atrasos --\n")
  print(prop.test(table(z$grupo, factor(z$atrasado, levels = c(TRUE, FALSE)))))
}

set.seed(2026)
amostra <- sample(d$tempo, 5000)

# ---- 2. Estatísticas e testes ----
sink(file.path(pasta, "resultados_meituan.txt"))
cat("Despachos na base:", nrow(m), "| entregues:", sum(entregue),
    "| agendados retirados:", sum(entregue & m$is_prebook == 1),
    "| fora do período:", sum(entregue & m$is_prebook == 0 & !no_periodo),
    "| usados:", nrow(d), "\n")
cat("\n== Tempo de entrega (min) ==\n");  print(round(resumo(d$tempo), 2))
cat("\n== Prazo prometido (min) ==\n");   print(round(resumo(d$prazo), 2))
cat("\n== Minutos de atraso, só atrasados ==\n")
print(round(resumo(d$atraso[d$atrasado]), 2))
cat("\n== Folga média quando chega no prazo (min) ==\n")
print(round(mean(-d$atraso[!d$atrasado]), 2))
cat("\n== H0: taxa de atraso <= 5% ==\n")
print(binom.test(sum(d$atrasado), nrow(d), p = 0.05, alternative = "greater"))
cat("\n== Taxa de atraso, IC de 95% ==\n")
print(binom.test(sum(d$atrasado), nrow(d))$conf.int)
cat("\n== Atraso acima de 5 minutos ==\n"); print(round(mean(d$atraso > 5), 4))
cat("\n== Taxa de atraso incluindo agendados ==\n")
t_all <- m[entregue & no_periodo, ]
print(round(mean(t_all$arrive_time > t_all$estimate_arrived_time), 4))
cat("\n== Normalidade ==\n")
print(shapiro.test(amostra)); print(shapiro.test(log(amostra)))
cat("\n== Por dia ==\n")
print(data.frame(pedidos = as.vector(table(d$data)),
                 mediana = round(as.vector(tapply(d$tempo, d$data, median)), 2),
                 atraso = round(as.vector(tapply(d$atrasado, d$data, mean)), 4),
                 row.names = names(table(d$data))))
cat("\n== Fim de semana com o DIA como unidade (8 dias) ==\n")
por_dia <- aggregate(atrasado ~ data + grupo, data = d, FUN = mean)
print(wilcox.test(atrasado ~ grupo, data = por_dia))
cat("\n######## DIA ÚTIL x FIM DE SEMANA ########\n")
comparar(d)
cat("\n######## SEM O 1% MAIS DEMORADO ########\n")
comparar(d[d$tempo <= quantile(d$tempo, 0.99), ])
sink()

# ---- 3. Gráficos ----
salvar <- function(nome) {
  png(file.path(pasta, nome), width = 1600, height = 1000, res = 200)
}

salvar("m1_histograma.png")
hist(d$tempo, breaks = seq(0, ceiling(max(d$tempo)) + 1, 1),
     xlim = c(0, quantile(d$tempo, 0.995)), col = "grey80", border = "white",
     main = "Meituan: tempo de entrega", xlab = "Minutos", ylab = "Pedidos")
abline(v = median(d$tempo), col = "navy", lwd = 2, lty = 2)
abline(v = median(d$prazo), col = "firebrick", lwd = 2)
legend("topright", c("Mediana da entrega", "Mediana do prazo"),
       col = c("navy", "firebrick"), lwd = 2, lty = c(2, 1), bty = "n")
dev.off()

salvar("m2_qqplot.png")
qqnorm(amostra, main = "Meituan: Q-Q plot do tempo de entrega",
       xlab = "Quantis teóricos", ylab = "Quantis observados", pch = 20)
qqline(amostra, col = "firebrick", lwd = 2)
dev.off()

salvar("m3_atraso_diario.png")
taxa <- 100 * tapply(d$atrasado, d$data, mean)
barplot(taxa, names.arg = format(as.Date(names(taxa)), "%d/%m"), col = "grey70",
        border = NA, main = "Meituan: taxa de atraso por dia (out/2022)",
        ylab = "% de pedidos", ylim = c(0, 5 * ceiling(max(taxa) / 5)))
dev.off()

cat("Pronto. Arquivos salvos em:", pasta, "\n")
