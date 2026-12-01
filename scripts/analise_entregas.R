# Projeto Final - Análise Estatística de Dados
# Tema: tempo de entrega, taxa de atraso e pressupostos clássicos
# Base: Brazilian E-Commerce Public Dataset by Olist (olist_orders_dataset.csv)

# No RStudio abre a janela de seleção; no terminal aceita:
# Rscript analise_entregas.R caminho/olist_orders_dataset.csv pasta_de_saida
args <- commandArgs(trailingOnly = TRUE)
arquivo <- if (length(args) >= 1) args[1] else file.choose()
pasta <- if (length(args) >= 2) args[2] else file.path(dirname(arquivo), "resultados")
dir.create(pasta, showWarnings = FALSE)

# ---- 1. Leitura e preparação ----
pedidos <- read.csv(arquivo, stringsAsFactors = FALSE, na.strings = c("", "NA"))

converter <- function(x) as.POSIXct(x, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
compra    <- converter(pedidos$order_purchase_timestamp)
entrega   <- converter(pedidos$order_delivered_customer_date)
prometida <- converter(pedidos$order_estimated_delivery_date)

validos <- pedidos$order_status == "delivered" &
  !is.na(compra) & !is.na(entrega) & !is.na(prometida) &
  entrega > compra

dados <- data.frame(
  tempo    = as.numeric(difftime(entrega, compra, units = "days")),
  prazo    = as.numeric(difftime(prometida, compra, units = "days")),
  atrasado = as.Date(entrega, tz = "UTC") > as.Date(prometida, tz = "UTC"),
  ano      = format(compra, "%Y"),
  mes      = format(compra, "%Y-%m")
)[which(validos), ]

stopifnot(nrow(dados) > 0)

dados2 <- subset(dados, ano %in% c("2017", "2018"))
dados2$ano <- factor(dados2$ano)

# Shapiro-Wilk aceita no máximo 5000 observações
set.seed(2026)
amostra <- sample(dados$tempo, min(5000, nrow(dados)))

# ---- 2. Estatísticas e testes ----
resumo <- function(x) {
  c(n = length(x), media = mean(x), mediana = median(x), desvio = sd(x),
    minimo = min(x), q1 = unname(quantile(x, 0.25)),
    q3 = unname(quantile(x, 0.75)), maximo = max(x),
    assimetria = mean((x - mean(x))^3) / sd(x)^3)
}

sink(file.path(pasta, "resultados.txt"))

cat("Pedidos na base:", nrow(pedidos), "| usados na análise:", nrow(dados), "\n")

cat("\n== Tempo de entrega (dias) ==\n")
print(round(resumo(dados$tempo), 2))

cat("\n== Prazo prometido (dias) ==\n")
print(round(resumo(dados$prazo), 2))

cat("\n== Taxa de atraso, com IC de 95% ==\n")
print(binom.test(sum(dados$atrasado), nrow(dados)))

cat("\n== H0: taxa de atraso <= 5% (referência adotada no projeto) ==\n")
print(binom.test(sum(dados$atrasado), nrow(dados), p = 0.05,
                 alternative = "greater"))

cat("\n== Normalidade: tempo de entrega ==\n")
print(shapiro.test(amostra))

cat("\n== Normalidade: logaritmo do tempo ==\n")
print(shapiro.test(log(amostra)))

cat("\n== Resumo por ano (2017 e 2018) ==\n")
print(round(sapply(split(dados2$tempo, dados2$ano), resumo), 2))

cat("\n== Prazo prometido médio por ano (dias) ==\n")
print(round(tapply(dados2$prazo, dados2$ano, mean), 2))

cat("\n== Variâncias: teste F (supõe normalidade) ==\n")
print(var.test(tempo ~ ano, data = dados2))

cat("\n== Variâncias: Fligner-Killeen (robusto) ==\n")
print(fligner.test(tempo ~ ano, data = dados2))

cat("\n== Tempo médio entre anos: t de Welch ==\n")
print(t.test(tempo ~ ano, data = dados2))

cat("\n== Tempo entre anos: Wilcoxon-Mann-Whitney ==\n")
print(wilcox.test(tempo ~ ano, data = dados2))

cat("\n== Proporção de atrasos entre anos ==\n")
print(prop.test(table(dados2$ano,
                      factor(dados2$atrasado, levels = c(TRUE, FALSE)))))

sink()

# ---- 3. Gráficos ----
salvar <- function(nome) {
  png(file.path(pasta, nome), width = 1600, height = 1000, res = 200)
}

salvar("1_histograma.png")
hist(dados$tempo, breaks = seq(0, ceiling(max(dados$tempo)), 1),
     xlim = c(0, quantile(dados$tempo, 0.99)), col = "grey80", border = "white",
     main = "Distribuição do tempo de entrega", xlab = "Dias",
     ylab = "Pedidos")
abline(v = mean(dados$tempo), col = "firebrick", lwd = 2)
abline(v = median(dados$tempo), col = "navy", lwd = 2, lty = 2)
legend("topright", c("Média", "Mediana"), col = c("firebrick", "navy"),
       lwd = 2, lty = c(1, 2), bty = "n")
dev.off()

salvar("2_qqplot.png")
qqnorm(amostra, main = "Q-Q plot do tempo de entrega",
       xlab = "Quantis teóricos", ylab = "Quantis observados", pch = 20)
qqline(amostra, col = "firebrick", lwd = 2)
dev.off()

salvar("3_boxplot_ano.png")
boxplot(tempo ~ ano, data = dados2, outline = FALSE, col = "grey85",
        main = "Tempo de entrega por ano (sem outliers)",
        xlab = "Ano da compra", ylab = "Dias")
dev.off()

taxa <- tapply(dados$atrasado, dados$mes, mean)
n_mes <- table(dados$mes)
taxa <- taxa[as.vector(n_mes[names(taxa)]) >= 100]

salvar("4_atraso_mensal.png")
par(mar = c(6, 4, 3, 1))
barplot(100 * taxa, las = 2, col = "grey70", border = NA,
        main = "Taxa de atraso por mês da compra", ylab = "% de pedidos",
        cex.names = 0.7, ylim = c(0, 5 * ceiling(max(100 * taxa) / 5)))
dev.off()

cat("Pronto. Arquivos salvos em:", pasta, "\n")
