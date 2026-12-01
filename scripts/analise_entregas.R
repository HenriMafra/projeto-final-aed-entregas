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
  apos_0h  = entrega > prometida,
  ano      = format(compra, "%Y"),
  mes      = format(compra, "%Y-%m"),
  num_mes  = format(compra, "%m")
)[which(validos), ]

stopifnot(nrow(dados) > 0)

# Os pedidos de 2018 vão só até agosto. Para não misturar sazonalidade,
# a comparação principal usa janeiro a agosto nos dois anos.
anos <- subset(dados, ano %in% c("2017", "2018"))
anos$ano <- factor(anos$ano)
dados2 <- subset(anos, num_mes <= "08")

# Shapiro-Wilk aceita no máximo 5000 observações
set.seed(2026)
amostra <- sample(dados$tempo, min(5000, nrow(dados)))

# ---- 2. Funções ----
resumo <- function(x) {
  c(n = length(x), media = mean(x), mediana = median(x), desvio = sd(x),
    minimo = min(x), q1 = unname(quantile(x, 0.25)),
    q3 = unname(quantile(x, 0.75)), maximo = max(x),
    assimetria = mean((x - mean(x))^3) / sd(x)^3)
}

# Escore médio usado pelo Fligner-Killeen: quanto maior, mais disperso
dispersao <- function(x) {
  desvio <- abs(x$tempo - ave(x$tempo, x$ano, FUN = median))
  escore <- qnorm((1 + rank(desvio) / (nrow(x) + 1)) / 2)
  tapply(escore, x$ano, mean)
}

comparar <- function(x) {
  print(round(sapply(split(x$tempo, x$ano), resumo), 2))
  cat("\nPrazo prometido médio (dias):\n")
  print(round(tapply(x$prazo, x$ano, mean), 2))
  cat("\nTaxa de atraso:\n")
  print(round(tapply(x$atrasado, x$ano, mean), 4))
  cat("\n-- Variâncias: teste F (supõe normalidade) --\n")
  print(var.test(tempo ~ ano, data = x))
  cat("-- Variâncias: Fligner-Killeen (robusto) --\n")
  print(fligner.test(tempo ~ ano, data = x))
  cat("Escore médio de dispersão (Fligner):\n")
  print(round(dispersao(x), 3))
  cat("\n-- Tempo médio: t de Welch --\n")
  print(t.test(tempo ~ ano, data = x))
  cat("-- Posição: Wilcoxon-Mann-Whitney --\n")
  print(wilcox.test(tempo ~ ano, data = x))
  cat("-- Proporção de atrasos --\n")
  print(prop.test(table(x$ano, factor(x$atrasado, levels = c(TRUE, FALSE)))))
}

# ---- 3. Estatísticas e testes ----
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

cat("\n== Sensibilidade: outra referência (7%) ==\n")
print(binom.test(sum(dados$atrasado), nrow(dados), p = 0.07,
                 alternative = "greater"))

cat("\n== Sensibilidade: atraso contado a partir da 0h do dia previsto ==\n")
print(round(mean(dados$apos_0h), 4))

cat("\n== Normalidade: tempo de entrega ==\n")
print(shapiro.test(amostra))

cat("\n== Normalidade: logaritmo do tempo ==\n")
print(shapiro.test(log(amostra)))

cat("\n######## 2017 x 2018, JANEIRO A AGOSTO ########\n")
comparar(dados2)

cat("\n######## VERIFICAÇÃO: ANOS COMO ESTÃO NA BASE ########\n")
comparar(anos)

cat("\n######## VERIFICAÇÃO: JAN-AGO SEM O 1% MAIS DEMORADO ########\n")
comparar(subset(dados2, tempo <= quantile(dados$tempo, 0.99)))

sink()

# ---- 4. Gráficos ----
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
        main = "Tempo de entrega, janeiro a agosto (sem outliers)",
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
