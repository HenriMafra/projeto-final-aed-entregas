# ============================================================
# O prazo prometido se cumpre?
# Tempo de entrega e atrasos analisados em R
# Análise Estatística de Dados - Projeto Final
#
# Cada bloco abaixo corresponde a um slide da apresentação
# (o slide 1 é a capa e o slide 6 mostra linhas deste arquivo).
# Base: olist_orders_dataset.csv (Olist, Kaggle)
#
# Como rodar: no console do R, digite
#     source(file.choose(), encoding = "UTF-8")
# e escolha este arquivo. Se o CSV não estiver na pasta de
# trabalho, uma segunda janela pede para escolhê-lo.
# No terminal: Rscript analise_entregas.R caminho/do/csv pasta_de_saida
# ============================================================

args <- commandArgs(trailingOnly = TRUE)
arquivo <- if (length(args) >= 1) args[1] else "olist_orders_dataset.csv"
if (!file.exists(arquivo)) arquivo <- file.choose()
pasta <- if (length(args) >= 2) args[2] else file.path(dirname(arquivo), "resultados")
dir.create(pasta, showWarnings = FALSE)

# Mostra o resultado na tela e salva uma cópia em resultados.txt
while (sink.number() > 0) sink()
sink(file.path(pasta, "resultados.txt"), split = TRUE)

# ---- Funções de apoio ----

# Escreve os números como nos slides (vírgula decimal)
num <- function(x, casas = 2) {
  formatC(x, format = "f", digits = casas, decimal.mark = ",", big.mark = ".")
}
pct <- function(p, casas = 2) paste0(num(100 * p, casas), "%")
titulo <- function(x) cat("\n==========", x, "==========\n")

# SLIDE 4 - Como um teste de hipótese decide: se p <= 0,05, rejeita H0
conclusao <- function(v) {
  paste(if (v < 0.001) "p < 0,001" else paste("p =", num(v, 3)),
        "|", if (v <= 0.05) "rejeita H0" else "não rejeita H0")
}

# Mostra o gráfico na tela e salva uma cópia em PNG
grafico <- function(nome, desenhar) {
  if (interactive()) {
    if (.Platform$GUI == "Rgui") dev.new()  # uma janela para cada gráfico
    try(desenhar(), silent = TRUE)
  }
  png(file.path(pasta, nome), width = 1600, height = 1000, res = 200)
  desenhar()
  invisible(dev.off())
}

# ---- SLIDE 2 - O que o projeto investiga ----
# 1) Quanto leva para um pedido chegar ao cliente?
# 2) Com que frequência o prazo informado é descumprido?
# 3) Os dados seguem a normal, como supõem alguns testes?


# ---- SLIDE 3 - Base de pedidos da Olist ----

pedidos <- read.csv(arquivo, stringsAsFactors = FALSE, na.strings = c("", "NA"))

converter <- function(x) as.POSIXct(x, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
compra    <- converter(pedidos$order_purchase_timestamp)
entrega   <- converter(pedidos$order_delivered_customer_date)
prometida <- converter(pedidos$order_estimated_delivery_date)

# Atrasado: entrega em dia posterior ao previsto
atrasado <- as.Date(entrega, tz = "UTC") > as.Date(prometida, tz = "UTC")

# Ficam os pedidos entregues, com as datas completas
validos <- pedidos$order_status == "delivered" &
  !is.na(compra) & !is.na(entrega) & !is.na(prometida) &
  entrega > compra

dados <- data.frame(
  tempo    = as.numeric(difftime(entrega, compra, units = "days")),
  prazo    = as.numeric(difftime(prometida, compra, units = "days")),
  atrasado = atrasado,
  ano      = format(compra, "%Y"),
  mes      = format(compra, "%Y-%m"),
  num_mes  = format(compra, "%m")
)[which(validos), ]

n <- nrow(dados)

titulo("SLIDE 3 - Base de pedidos")
cat("Pedidos na base:", num(nrow(pedidos), 0), "\n")
cat("Pedidos usados na análise:", num(n, 0), "\n")


# ---- SLIDE 5 - Modelos e testes usados (todos para uma amostra) ----

# Teste z para uma proporção (amostra grande)
teste_proporcao <- function(p, p0, n, unilateral = FALSE) {
  z <- (p - p0) / sqrt(p0 * (1 - p0) / n)
  v <- if (unilateral) pnorm(z, lower.tail = FALSE) else 2 * pnorm(-abs(z))
  cat("  z =", num(z), "|", conclusao(v), "\n")
}

# Teste t para uma média (variância desconhecida)
teste_media <- function(x, mu0) {
  n <- length(x)
  t0 <- (mean(x) - mu0) / (sd(x) / sqrt(n))
  v <- 2 * pt(-abs(t0), n - 1)
  cat("  t =", num(t0), "|", conclusao(v), "\n")
}

# Teste qui-quadrado para uma variância (supõe população normal)
teste_variancia <- function(x, sigma2_0) {
  n <- length(x)
  q <- (n - 1) * var(x) / sigma2_0
  v <- 2 * min(pchisq(q, n - 1), pchisq(q, n - 1, lower.tail = FALSE))
  limites <- qchisq(c(0.025, 0.975), n - 1)
  cat("  qui-quadrado =", num(q, 0), "| rejeita abaixo de", num(limites[1], 0),
      "ou acima de", num(limites[2], 0), "|", conclusao(v), "\n")
}


# ---- SLIDE 7 - Estatísticas descritivas ----

medidas <- function(x) {
  c("Média (dias)" = mean(x), "Mediana (dias)" = median(x),
    "Desvio-padrão (dias)" = sd(x), "Variância (dias²)" = var(x),
    "Mínimo (dias)" = min(x), "Máximo (dias)" = max(x))
}

titulo("SLIDE 7 - Estatísticas descritivas")
tabela <- cbind("Tempo de entrega" = medidas(dados$tempo),
                "Prazo prometido" = medidas(dados$prazo))
print(noquote(apply(tabela, 2, num)))


# ---- SLIDE 8 - Distribuição do tempo de entrega ----

classes <- seq(0, ceiling(max(dados$tempo)), 1)  # classes de 1 dia
corte <- 50  # eixo limitado a 50 dias para facilitar a leitura

grafico("1_histograma.png", function() {
  hist(dados$tempo, breaks = classes, xlim = c(0, corte), col = "grey80",
       border = "white", main = "Distribuição do tempo de entrega",
       xlab = "Dias", ylab = "Pedidos")
  abline(v = mean(dados$tempo), col = "firebrick", lwd = 2)
  abline(v = median(dados$tempo), col = "navy", lwd = 2, lty = 2)
  legend("topright", c("Média", "Mediana"), col = c("firebrick", "navy"),
         lwd = 2, lty = c(1, 2), bty = "n")
})


# ---- SLIDE 9 - O tempo de entrega segue a normal? ----

# Distância de cada pedido à média, em desvios-padrão
z <- abs(dados$tempo - mean(dados$tempo)) / sd(dados$tempo)

titulo("SLIDE 9 - Dados e modelo normal")
print(data.frame(
  Intervalo = c("± 1 desvio", "± 2 desvios", "± 3 desvios"),
  Dados     = pct(c(mean(z <= 1), mean(z <= 2), mean(z <= 3)), 1),
  Normal    = pct(c(0.6826, 0.9546, 0.9973), 1)   # valores da normal
), row.names = FALSE)
cat("Chance de tempo negativo na normal:",
    pct(pnorm(0, mean(dados$tempo), sd(dados$tempo)), 1), "\n")

grafico("2_histograma_normal.png", function() {
  hist(dados$tempo, breaks = classes, freq = FALSE, xlim = c(-15, corte),
       col = "grey80", border = "white", main = "Dados e modelo normal",
       xlab = "Dias", ylab = "Densidade")
  curve(dnorm(x, mean(dados$tempo), sd(dados$tempo)), add = TRUE,
        col = "firebrick", lwd = 2, n = 500)
  legend("topright", "Normal com a mesma média e desvio", col = "firebrick",
         lwd = 2, bty = "n")
})


# ---- SLIDE 10 - Taxa de atraso ----

p <- mean(dados$atrasado)
margem <- qnorm(0.975) * sqrt(p * (1 - p) / n)  # intervalo de 95%

titulo("SLIDE 10 - Taxa de atraso")
cat("Pedidos atrasados:", num(sum(dados$atrasado), 0), "\n")
cat("Taxa de atraso:", pct(p), "| IC de 95%:", pct(p - margem), "a",
    pct(p + margem), "\n")
cat("H0: p = 5%  contra  H1: p > 5% (referência adotada no projeto)\n")
teste_proporcao(p, 0.05, n, unilateral = TRUE)
cat("H0: p = 7%  contra  H1: p > 7% (outra referência)\n")
teste_proporcao(p, 0.07, n, unilateral = TRUE)

taxa <- tapply(dados$atrasado, dados$mes, mean)
n_mes <- table(dados$mes)
taxa <- taxa[as.vector(n_mes[names(taxa)]) >= 100]  # meses com 100 pedidos ou mais

grafico("3_atraso_mensal.png", function() {
  antes <- par(mar = c(6, 4, 3, 1))
  barplot(100 * taxa, las = 2, col = "grey70", border = NA,
          main = "Taxa de atraso por mês da compra", ylab = "% de pedidos",
          cex.names = 0.7, ylim = c(0, 5 * ceiling(max(100 * taxa) / 5)))
  par(antes)
})


# ---- SLIDE 11 - 2017 x 2018, janeiro a agosto ----

# 2018 vai só até agosto, por isso usamos os mesmos meses nos dois anos.
# Os valores de 2017 servem de referência (como em um "antes e depois").
jan_ago <- subset(dados, ano %in% c("2017", "2018") & num_mes <= "08")
a <- subset(jan_ago, ano == "2017")
b <- subset(jan_ago, ano == "2018")

titulo("SLIDE 11 - 2017 x 2018")
print(data.frame(
  Medida = c("Tempo médio (dias)", "Taxa de atraso",
             "Tempo mediano (dias)", "Prazo médio (dias)"),
  "2017" = c(num(mean(a$tempo)), pct(mean(a$atrasado)),
             num(median(a$tempo)), num(mean(a$prazo))),
  "2018" = c(num(mean(b$tempo)), pct(mean(b$atrasado)),
             num(median(b$tempo)), num(mean(b$prazo))),
  check.names = FALSE
), row.names = FALSE)
cat("Média de 2018 igual à de 2017?\n")
teste_media(b$tempo, mean(a$tempo))
cat("Taxa de atraso de 2018 igual à de 2017?\n")
teste_proporcao(mean(b$atrasado), mean(a$atrasado), nrow(b))


# ---- SLIDE 12 - Variância: o efeito dos valores extremos ----

titulo("SLIDE 12 - Variância de 2018 igual à de 2017?")
cat("Todos os pedidos: variância de", num(var(a$tempo)), "em 2017 e",
    num(var(b$tempo)), "em 2018\n")
teste_variancia(b$tempo, var(a$tempo))

# Mesmo teste sem o 1% de pedidos mais demorados da base
limite <- sort(dados$tempo)[floor(0.99 * n)]
a2 <- subset(a, tempo <= limite)
b2 <- subset(b, tempo <= limite)
cat("Sem o 1% mais demorado: variância de", num(var(a2$tempo)), "em 2017 e",
    num(var(b2$tempo)), "em 2018\n")
teste_variancia(b2$tempo, var(a2$tempo))


# ---- SLIDE 13 - Conclusões ----

titulo("SLIDE 13 - Conclusões")
cat("Pedidos dentro do prazo:", pct(1 - p), "\n")
cat("Taxa de atraso:", pct(p), "(acima da referência de 5%)\n")
cat("O tempo de entrega não segue a normal.\n")
cat("De 2017 para 2018 o atraso mais que dobrou, sem mudança detectada na média.\n")
cat("Os valores extremos invertem o resultado do teste de variância.\n")

sink()
cat("\nPronto. Gráficos e resultados salvos em:", pasta, "\n")
