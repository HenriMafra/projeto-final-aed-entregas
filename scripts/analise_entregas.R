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
# a comparação usa janeiro a agosto nos dois anos.
jan_ago <- subset(dados, ano %in% c("2017", "2018") & num_mes <= "08")

# ---- 2. Funções (fórmulas vistas em aula) ----
resumo <- function(x) {
  c(n = length(x), media = mean(x), mediana = median(x), variancia = var(x),
    desvio = sd(x), minimo = min(x), maximo = max(x))
}

formatar_p <- function(v) if (v < 0.001) "< 0,001" else sprintf("= %.3f", v)

# Intervalo de confiança de 95%: proporção e média (amostra grande)
ic_proporcao <- function(p, n) p + c(-1, 1) * qnorm(0.975) * sqrt(p * (1 - p) / n)
ic_media <- function(x) mean(x) + c(-1, 1) * qnorm(0.975) * sd(x) / sqrt(length(x))

# Teste z para uma proporção (amostra grande)
teste_proporcao <- function(p, p0, n, alternativa = "bilateral") {
  z <- (p - p0) / sqrt(p0 * (1 - p0) / n)
  valor_p <- if (alternativa == "maior") pnorm(z, lower.tail = FALSE) else 2 * pnorm(-abs(z))
  cat(sprintf("p amostral = %.4f | p0 = %.4f | n = %d | z = %.2f | valor p %s\n",
              p, p0, n, z, formatar_p(valor_p)))
}

# Teste t para uma média, variância desconhecida
teste_media <- function(x, mu0) {
  n <- length(x)
  t0 <- (mean(x) - mu0) / (sd(x) / sqrt(n))
  cat(sprintf("média = %.4f | mu0 = %.4f | n = %d | t = %.2f | t crítico = %.2f | valor p %s\n",
              mean(x), mu0, n, t0, qt(0.975, n - 1), formatar_p(2 * pt(-abs(t0), n - 1))))
}

# Teste qui-quadrado para uma variância (supõe população normal)
teste_variancia <- function(x, sigma2_0) {
  n <- length(x)
  q <- (n - 1) * var(x) / sigma2_0
  valor_p <- 2 * min(pchisq(q, n - 1), pchisq(q, n - 1, lower.tail = FALSE))
  cat(sprintf("s2 = %.2f | sigma2_0 = %.2f | n = %d | X2 = %.0f | região crítica: X2 < %.0f ou X2 > %.0f | valor p %s\n",
              var(x), sigma2_0, n, q, qchisq(0.025, n - 1), qchisq(0.975, n - 1), formatar_p(valor_p)))
}

# Proporção observada a até k desvios-padrão da média, contra o modelo normal
comparar_normal <- function(x) {
  z <- abs(x - mean(x)) / sd(x)
  tabela <- data.frame(
    intervalo = c("média ± 1 desvio", "média ± 2 desvios", "média ± 3 desvios"),
    observado = round(100 * c(mean(z <= 1), mean(z <= 2), mean(z <= 3)), 2),
    modelo_normal = c(68.26, 95.46, 99.73))
  print(tabela, row.names = FALSE)
}

# 2017 é tratado como valor de referência (como em um "antes e depois")
comparar <- function(x) {
  a <- x[x$ano == "2017", ]
  b <- x[x$ano == "2018", ]
  print(round(cbind("2017" = resumo(a$tempo), "2018" = resumo(b$tempo)), 2))
  cat("\nPrazo prometido médio (dias):", round(mean(a$prazo), 2), "(2017) e",
      round(mean(b$prazo), 2), "(2018)\n")
  cat("\n-- Média de 2018 igual à de 2017? (teste t) --\n")
  teste_media(b$tempo, mean(a$tempo))
  cat("-- Variância de 2018 igual à de 2017? (qui-quadrado) --\n")
  teste_variancia(b$tempo, var(a$tempo))
  cat("-- Proporção de atrasos de 2018 igual à de 2017? (teste z) --\n")
  teste_proporcao(mean(b$atrasado), mean(a$atrasado), nrow(b))
}

# ---- 3. Estatísticas e testes ----
sink(file.path(pasta, "resultados.txt"))

cat("Pedidos na base:", nrow(pedidos), "| usados na análise:", nrow(dados), "\n")

cat("\n== Tempo de entrega (dias) ==\n")
print(round(resumo(dados$tempo), 2))
cat("IC 95% da média:", round(ic_media(dados$tempo), 2), "\n")

cat("\n== Prazo prometido (dias) ==\n")
print(round(resumo(dados$prazo), 2))

n <- nrow(dados)
p_atraso <- mean(dados$atrasado)
cat("\n== Taxa de atraso ==\n")
cat("Atrasados:", sum(dados$atrasado), "| proporção:", round(p_atraso, 4),
    "| IC 95%:", round(ic_proporcao(p_atraso, n), 4), "\n")

cat("\n== H0: p = 5% contra H1: p > 5% (referência adotada no projeto) ==\n")
teste_proporcao(p_atraso, 0.05, n, "maior")

cat("\n== Sensibilidade: outra referência (7%) ==\n")
teste_proporcao(p_atraso, 0.07, n, "maior")

cat("\n== Sensibilidade: atraso contado a partir da 0h do dia previsto ==\n")
print(round(mean(dados$apos_0h), 4))

cat("\n== O tempo de entrega se comporta como uma normal? ==\n")
comparar_normal(dados$tempo)
cat("Probabilidade de tempo negativo no modelo normal:",
    round(pnorm(0, mean(dados$tempo), sd(dados$tempo)), 4), "\n")

cat("\n######## 2017 x 2018, JANEIRO A AGOSTO ########\n")
comparar(jan_ago)

limite <- sort(dados$tempo)[floor(0.99 * n)]
cat("\n######## VERIFICAÇÃO: SEM O 1% MAIS DEMORADO (acima de",
    round(limite, 1), "dias) ########\n")
comparar(subset(jan_ago, tempo <= limite))

cat("\n######## VERIFICAÇÃO: ANOS COMO ESTÃO NA BASE ########\n")
comparar(subset(dados, ano %in% c("2017", "2018")))

sink()

# ---- 4. Gráficos ----
salvar <- function(nome) {
  png(file.path(pasta, nome), width = 1600, height = 1000, res = 200)
}
corte <- 50  # eixo limitado a 50 dias para facilitar a leitura
classes <- seq(0, ceiling(max(dados$tempo)), 1)

salvar("1_histograma.png")
hist(dados$tempo, breaks = classes, xlim = c(0, corte), col = "grey80",
     border = "white", main = "Distribuição do tempo de entrega",
     xlab = "Dias", ylab = "Pedidos")
abline(v = mean(dados$tempo), col = "firebrick", lwd = 2)
abline(v = median(dados$tempo), col = "navy", lwd = 2, lty = 2)
legend("topright", c("Média", "Mediana"), col = c("firebrick", "navy"),
       lwd = 2, lty = c(1, 2), bty = "n")
dev.off()

salvar("2_histograma_normal.png")
hist(dados$tempo, breaks = classes, freq = FALSE, xlim = c(-15, corte),
     col = "grey80", border = "white", main = "Dados e modelo normal",
     xlab = "Dias", ylab = "Densidade")
curve(dnorm(x, mean(dados$tempo), sd(dados$tempo)), add = TRUE,
      col = "firebrick", lwd = 2, n = 500)
legend("topright", "Normal com a mesma média e desvio", col = "firebrick",
       lwd = 2, bty = "n")
dev.off()

salvar("3_histograma_ano.png")
par(mfrow = c(2, 1), mar = c(4, 4, 2, 1))
for (a in c("2017", "2018")) {
  hist(jan_ago$tempo[jan_ago$ano == a], breaks = classes, freq = FALSE,
       xlim = c(0, corte), ylim = c(0, 0.08), col = "grey75", border = "white",
       main = paste("Janeiro a agosto de", a), xlab = "Dias", ylab = "Densidade")
}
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
