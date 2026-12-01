# Camada ouro: tabelas analíticas, testes e gráficos
# Uso: Rscript 02_gold.R <pasta_dados> <pasta_relatorios>
# Dados da Meituan: This research was supported by data provided by Meituan.
args <- commandArgs(TRUE)
raiz <- args[1]; rel <- args[2]
prata <- function(n) readRDS(file.path(raiz, "silver", paste0(n, ".rds")))
ouro <- file.path(raiz, "gold"); dir.create(ouro, showWarnings = FALSE)
tab <- function(x, n) write.csv(x, file.path(rel, paste0("gold_", n, ".csv")), row.names = FALSE, fileEncoding = "UTF-8")
png_ <- function(n) png(file.path(rel, paste0(n, ".png")), width = 1600, height = 1000, res = 200)
titulo <- function(t) cat("\n\n######## ", t, " ########\n", sep = "")
v_cramer <- function(t) { q <- suppressWarnings(chisq.test(t)); unname(sqrt(q$statistic / (sum(t) * (min(dim(t)) - 1)))) }
prob_sup <- function(a, b) unname(suppressWarnings(wilcox.test(a, b))$statistic) / (as.numeric(length(a)) * length(b))
rad <- pi / 180
hav <- function(la1, lo1, la2, lo2) {
  a <- sin((la2 - la1) * rad / 2)^2 + cos(la1 * rad) * cos(la2 * rad) * sin((lo2 - lo1) * rad / 2)^2
  2 * 6371 * asin(pmin(1, sqrt(a)))
}
sink(file.path(rel, "gold_testes.txt"))

# ==================== OLIST ====================
o <- prata("olist_pedidos"); it <- prata("olist_itens"); rv <- prata("olist_avaliacoes")
cl <- prata("olist_clientes"); vd <- prata("olist_vendedores"); pr <- prata("olist_produtos")
geo <- prata("olist_cep_centro")
f <- o[which(o$status == "delivered" & !is.na(o$entrega) & o$entrega > o$compra), ]
dias <- function(a, b) as.numeric(difftime(a, b, units = "days"))
f$tempo <- dias(f$entrega, f$compra)
f$prazo <- dias(f$previsao, f$compra)
f$dias_atraso <- as.numeric(as.Date(f$entrega, tz = "UTC") - as.Date(f$previsao, tz = "UTC"))
f$atrasado <- f$dias_atraso > 0
f$ate_postagem <- ifelse(f$postagem >= f$compra, dias(f$postagem, f$compra), NA)
f$transporte <- ifelse(f$entrega >= f$postagem, dias(f$entrega, f$postagem), NA)
p1 <- it[it$order_item_id == 1, ]
i1 <- match(f$order_id, p1$order_id)
f$preco <- as.vector(tapply(it$price, it$order_id, sum)[f$order_id])
f$frete <- as.vector(tapply(it$freight_value, it$order_id, sum)[f$order_id])
f$categoria <- pr$product_category_name[match(p1$product_id[i1], pr$product_id)]
ic <- match(f$customer_id, cl$customer_id); iv <- match(p1$seller_id[i1], vd$seller_id)
f$uf <- cl$customer_state[ic]; f$uf_vendedor <- vd$seller_state[iv]
gc <- match(cl$cep[ic], geo$cep); gv <- match(vd$cep[iv], geo$cep)
f$dist_km <- hav(geo$lat[gv], geo$lng[gv], geo$lat[gc], geo$lng[gc])
f$nota <- rv$review_score[match(f$order_id, rv$order_id)]
saveRDS(f, file.path(ouro, "olist_fato_entregas.rds"))
cat("Olist: pedidos no ouro", nrow(f), "| atraso", round(mean(f$atrasado), 4), "\n")

titulo("O1. Atraso e nota do cliente")
a <- f[!is.na(f$nota), ]
a$faixa <- cut(a$dias_atraso, c(-Inf, 0, 3, 7, Inf), c("no prazo", "1 a 3 dias", "4 a 7 dias", "8 ou mais"))
o1 <- data.frame(faixa = levels(a$faixa), pedidos = as.vector(table(a$faixa)),
  nota_media = round(as.vector(tapply(a$nota, a$faixa, mean)), 2),
  pct_nota_1_ou_2 = round(100 * as.vector(tapply(a$nota <= 2, a$faixa, mean)), 1),
  pct_nota_5 = round(100 * as.vector(tapply(a$nota == 5, a$faixa, mean)), 1))
tab(o1, "olist_nota_por_atraso"); print(o1)
print(wilcox.test(nota ~ atrasado, data = a))
cat("Probabilidade de um pedido no prazo ter nota maior que um atrasado (empates contam metade):",
    round(prob_sup(a$nota[!a$atrasado], a$nota[a$atrasado]), 3), "\n")
print(prop.test(table(factor(a$atrasado, c(TRUE, FALSE)), factor(a$nota <= 2, c(TRUE, FALSE)))))
cat("Spearman nota x dias de atraso:", round(cor(a$nota, a$dias_atraso, method = "spearman"), 3), "\n")

cat("\n-- Verificação: a pesquisa pode ser enviada antes da entrega --\n")
a$antes <- rv$flag_avaliada_antes_da_entrega[match(a$order_id, rv$order_id)]
cat("Parte das avaliações criadas antes da entrega (no prazo / atrasado):\n")
print(round(tapply(a$antes, a$atrasado, mean), 3))
s <- a[!a$antes, ]
o1b <- data.frame(faixa = levels(a$faixa), pedidos = as.vector(table(s$faixa)),
  nota_media = round(as.vector(tapply(s$nota, s$faixa, mean)), 2),
  pct_nota_1_ou_2 = round(100 * as.vector(tapply(s$nota <= 2, s$faixa, mean)), 1))
tab(o1b, "olist_nota_somente_apos_entrega"); print(o1b)

titulo("O2. Atraso por estado")
uf <- names(which(table(f$uf) >= 300))
o2 <- do.call(rbind, lapply(uf, function(u) { s <- f$atrasado[f$uf == u]
  ic <- prop.test(sum(s), length(s))$conf.int
  data.frame(uf = u, pedidos = length(s), atraso_pct = round(100 * mean(s), 2),
             ic_inf = round(100 * ic[1], 2), ic_sup = round(100 * ic[2], 2),
             mediana_dias = round(median(f$tempo[f$uf == u]), 1)) }))
o2 <- o2[order(-o2$atraso_pct), ]; tab(o2, "olist_atraso_por_uf"); print(o2, row.names = FALSE)
t_uf <- table(f$uf[f$uf %in% uf], f$atrasado[f$uf %in% uf])
print(chisq.test(t_uf)); cat("V de Cramér:", round(v_cramer(t_uf), 3), "\n")

titulo("O3. Distância, tempo e frete")
d <- f[!is.na(f$dist_km), ]
cat("Spearman distância x tempo:", round(cor(d$dist_km, d$tempo, method = "spearman"), 3), "\n")
cat("Spearman distância x prazo prometido:", round(cor(d$dist_km, d$prazo, method = "spearman"), 3), "\n")
cat("Spearman distância x frete:", round(cor(d$dist_km, d$frete, method = "spearman", use = "complete.obs"), 3), "\n")
m <- lm(tempo ~ I(dist_km / 100), data = d); print(summary(m)$coefficients); cat("R2:", round(summary(m)$r.squared, 3), "\n")
d$faixa <- cut(d$dist_km, c(-Inf, 100, 500, 1000, 2000, Inf), c("até 100", "100-500", "500-1000", "1000-2000", "2000+"))
o3 <- data.frame(distancia_km = levels(d$faixa), pedidos = as.vector(table(d$faixa)),
  mediana_dias = round(as.vector(tapply(d$tempo, d$faixa, median)), 1),
  mediana_prazo = round(as.vector(tapply(d$prazo, d$faixa, median)), 1),
  atraso_pct = round(100 * as.vector(tapply(d$atrasado, d$faixa, mean)), 2))
tab(o3, "olist_distancia"); print(o3)
d$mesma_uf <- factor(ifelse(d$uf == d$uf_vendedor, "mesmo estado", "outro estado"))
print(tapply(d$tempo, d$mesma_uf, median)); print(tapply(d$atrasado, d$mesma_uf, mean))
print(t.test(tempo ~ mesma_uf, data = d)); print(wilcox.test(tempo ~ mesma_uf, data = d))

titulo("O4. Em que etapa o tempo se acumula")
e <- f[!is.na(f$ate_postagem) & !is.na(f$transporte), ]
o4 <- data.frame(situacao = c("no prazo", "atrasado"), pedidos = as.vector(table(e$atrasado)),
  mediana_ate_postagem = round(as.vector(tapply(e$ate_postagem, e$atrasado, median)), 2),
  mediana_transporte = round(as.vector(tapply(e$transporte, e$atrasado, median)), 2))
tab(o4, "olist_etapas"); print(o4)
cat("Parte do tempo total que é transporte (mediana):", round(median(e$transporte / (e$transporte + e$ate_postagem)), 3), "\n")
print(wilcox.test(ate_postagem ~ atrasado, data = e)); print(wilcox.test(transporte ~ atrasado, data = e))

titulo("O5. Atraso por categoria (1000 pedidos ou mais)")
cats <- names(which(table(f$categoria) >= 1000))
k <- f[f$categoria %in% cats, ]
o5 <- data.frame(categoria = cats, pedidos = as.vector(table(k$categoria)[cats]),
  atraso_pct = round(100 * as.vector(tapply(k$atrasado, k$categoria, mean)[cats]), 2))
o5 <- o5[order(-o5$atraso_pct), ]; tab(o5, "olist_categoria"); print(o5, row.names = FALSE)
tk <- table(k$categoria, k$atrasado); print(chisq.test(tk)); cat("V de Cramér:", round(v_cramer(tk), 3), "\n")

# ==================== MEITUAN ====================
w <- prata("meituan_despachos"); po <- prata("meituan_pedido_onda")
red <- table(w$order_id)
x <- w[w$is_courier_grabbed == 1 & !is.na(w$arrive_time) & w$is_prebook == 0 & !w$flag_fora_do_periodo, ]
min_ <- function(a, b) (a - b) / 60
g <- data.frame(order_id = x$order_id, data = x$data, fds = x$fim_de_semana,
  hora = as.integer(format(as.POSIXct(x$platform_order_time + 8 * 3600, origin = "1970-01-01", tz = "UTC"), "%H")),
  tempo = min_(x$arrive_time, x$platform_order_time),
  prazo = min_(x$estimate_arrived_time, x$platform_order_time),
  atraso_min = min_(x$arrive_time, x$estimate_arrived_time),
  atrasado = x$arrive_time > x$estimate_arrived_time,
  dist_km = x$dist_km,
  ate_aceite = pmax(min_(x$grab_time, x$platform_order_time), 0),
  ate_coleta = min_(x$fetch_time, x$grab_time),
  trajeto = min_(x$arrive_time, x$fetch_time),
  preparo_previsto = min_(x$estimate_meal_prepare_time, x$platform_order_time),
  redistribuido = as.vector(red[as.character(x$order_id)]) > 1,
  pedidos_na_onda = po$n_pedidos[match(x$order_id, po$order_id)])
stopifnot(!anyDuplicated(g$order_id))
saveRDS(g, file.path(ouro, "meituan_fato_entregas.rds"))
cat("\nMeituan: pedidos no ouro", nrow(g), "| atraso", round(mean(g$atrasado), 4), "\n")

titulo("M1. Atraso por hora do pedido")
horas <- as.integer(names(which(table(g$hora) >= 1000)))
h <- g[g$hora %in% horas, ]
m1 <- data.frame(hora = sort(horas), pedidos = as.vector(table(h$hora)),
  atraso_pct = round(100 * as.vector(tapply(h$atrasado, h$hora, mean)), 2),
  mediana_min = round(as.vector(tapply(h$tempo, h$hora, median)), 1),
  mediana_prazo = round(as.vector(tapply(h$prazo, h$hora, median)), 1))
tab(m1, "meituan_hora"); print(m1, row.names = FALSE)
th <- table(h$hora, h$atrasado); print(chisq.test(th)); cat("V de Cramér:", round(v_cramer(th), 3), "\n")

titulo("M2. Distância")
cat("Spearman distância x tempo:", round(cor(g$dist_km, g$tempo, method = "spearman"), 3), "\n")
cat("Spearman distância x prazo prometido:", round(cor(g$dist_km, g$prazo, method = "spearman"), 3), "\n")
g$faixa <- cut(g$dist_km, c(-Inf, 1, 2, 3, 4, Inf), c("até 1", "1-2", "2-3", "3-4", "4+"))
m2 <- data.frame(distancia_km = levels(g$faixa), pedidos = as.vector(table(g$faixa)),
  mediana_min = round(as.vector(tapply(g$tempo, g$faixa, median)), 1),
  mediana_prazo = round(as.vector(tapply(g$prazo, g$faixa, median)), 1),
  atraso_pct = round(100 * as.vector(tapply(g$atrasado, g$faixa, mean)), 2))
tab(m2, "meituan_distancia"); print(m2)

titulo("M3. Etapas: atrasados x no prazo (medianas, em minutos)")
m3 <- data.frame(situacao = c("no prazo", "atrasado"), pedidos = as.vector(table(g$atrasado)),
  ate_aceite = round(as.vector(tapply(g$ate_aceite, g$atrasado, median, na.rm = TRUE)), 2),
  ate_coleta = round(as.vector(tapply(g$ate_coleta, g$atrasado, median, na.rm = TRUE)), 2),
  trajeto = round(as.vector(tapply(g$trajeto, g$atrasado, median, na.rm = TRUE)), 2),
  prazo = round(as.vector(tapply(g$prazo, g$atrasado, median)), 2),
  preparo_previsto = round(as.vector(tapply(g$preparo_previsto, g$atrasado, median, na.rm = TRUE)), 2))
tab(m3, "meituan_etapas"); print(m3)

titulo("M4. Redistribuição (recusa anterior)")
print(tapply(g$atrasado, g$redistribuido, mean)); print(table(g$redistribuido))
print(prop.test(table(factor(g$redistribuido, c(TRUE, FALSE)), factor(g$atrasado, c(TRUE, FALSE)))))

titulo("M5. Regressão logística: chance de atraso")
g$pico <- g$hora %in% c(11, 12, 17, 18)
# O tamanho da onda fica de fora: só é conhecido depois da entrega e pode ser
# consequência do próprio atraso.
mod <- glm(atrasado ~ dist_km + pico + redistribuido + fds, family = binomial, data = g)
print(round(summary(mod)$coefficients, 4))
or <- data.frame(variavel = names(coef(mod))[-1], razao_de_chances = round(exp(coef(mod))[-1], 3),
                 ic_inf = round(exp(confint.default(mod))[-1, 1], 3), ic_sup = round(exp(confint.default(mod))[-1, 2], 3))
tab(or, "meituan_regressao"); print(or, row.names = FALSE)
cat("Pseudo R2 de McFadden:", round(1 - mod$deviance / mod$null.deviance, 4), "\n")
sink()

# ==================== GRÁFICOS ====================
png_("g1_olist_nota"); par(mar = c(4, 4.5, 3, 1))
# Faixas com menos de 30 avaliações ficam sem barra
val <- rbind(o1$pct_nota_1_ou_2, ifelse(o1b$pedidos >= 30, o1b$pct_nota_1_ou_2, NA))
b <- barplot(val, beside = TRUE, names.arg = o1$faixa, col = c("#9e3522", "grey75"), border = NA,
  ylim = c(0, 100), main = "Olist: clientes que deram nota 1 ou 2", ylab = "% das avaliações",
  legend.text = c("todas as avaliações", "só pesquisas criadas após a entrega"), args.legend = list(x = "topleft", bty = "n"))
text(b, val, ifelse(is.na(val), "", paste0(val, "%")), pos = 3, cex = 0.75); dev.off()

png_("g2_olist_uf"); par(mar = c(4, 4.5, 3, 1))
s <- o2[order(-o2$atraso_pct), ]
b <- barplot(s$atraso_pct, names.arg = s$uf, col = "grey70", border = NA, las = 2, cex.names = 0.8,
  ylim = c(0, 5 * ceiling(max(s$ic_sup) / 5)), main = "Olist: atraso por estado do cliente (IC 95%)", ylab = "% de pedidos")
arrows(b, s$ic_inf, b, s$ic_sup, angle = 90, code = 3, length = 0.02); abline(h = 100 * mean(f$atrasado), lty = 2, col = "firebrick"); dev.off()

png_("g3_olist_distancia"); par(mar = c(4, 4.5, 3, 1))
barplot(rbind(o3$mediana_dias, o3$mediana_prazo), beside = TRUE, names.arg = o3$distancia_km, col = c("#14365c", "grey75"),
  border = NA, main = "Olist: tempo real e prometido por distância", xlab = "Distância (km)", ylab = "Dias (mediana)",
  legend.text = c("entrega", "prazo"), args.legend = list(x = "topleft", bty = "n")); dev.off()

png_("g4_olist_etapas"); par(mar = c(4, 6, 3, 1))
barplot(t(as.matrix(o4[, c("mediana_ate_postagem", "mediana_transporte")])), names.arg = o4$situacao, horiz = TRUE, las = 1,
  col = c("grey75", "#14365c"), border = NA, main = "Olist: onde está o tempo (soma das medianas)", xlab = "Dias",
  xlim = c(0, 45), legend.text = c("até a postagem", "transporte"), args.legend = list(x = "bottomright", bty = "n")); dev.off()

png_("g5_meituan_hora"); par(mar = c(4, 4.5, 3, 1))
barplot(m1$atraso_pct, names.arg = m1$hora, col = "grey70", border = NA, cex.names = 0.7,
  ylim = c(0, 5 * ceiling(max(m1$atraso_pct) / 5)), main = "Meituan: atraso por hora do pedido", xlab = "Hora (China)", ylab = "% de pedidos")
abline(h = 100 * mean(g$atrasado), lty = 2, col = "firebrick"); dev.off()

png_("g6_meituan_distancia"); par(mar = c(4, 4.5, 3, 1))
barplot(m2$atraso_pct, names.arg = m2$distancia_km, col = "#14365c", border = NA,
  ylim = c(0, 5 * ceiling(max(m2$atraso_pct) / 5)), main = "Meituan: atraso por distância em linha reta",
  xlab = "Distância (km)", ylab = "% de pedidos"); dev.off()

png_("g7_meituan_etapas"); par(mar = c(4, 4.5, 3, 1))
barplot(as.matrix(m3[, c("ate_aceite", "ate_coleta", "trajeto")]), beside = TRUE, col = c("grey75", "#9e3522"), border = NA,
  names.arg = c("até o aceite", "até a coleta", "trajeto"), main = "Meituan: etapas, no prazo x atrasado",
  ylab = "Minutos (mediana)", ylim = c(0, 28), legend.text = m3$situacao, args.legend = list(x = "topleft", bty = "n")); dev.off()
cat("Ouro pronto:", rel, "\n")
