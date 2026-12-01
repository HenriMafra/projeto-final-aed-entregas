# Camadas bronze e prata (Olist e Meituan)
# Uso: Rscript 01_bronze_silver.R <pasta_dados> <pasta_relatorios>
# <pasta_dados>/bronze/{olist,meituan} deve conter os arquivos originais.
# Regra: o bronze não é alterado; a prata converte tipos e MARCA problemas
# (colunas flag_*). Linhas só saem quando são cópias exatas.
args <- commandArgs(TRUE)
raiz <- args[1]; rel <- args[2]
prata <- file.path(raiz, "silver")
dir.create(prata, showWarnings = FALSE); dir.create(rel, showWarnings = FALSE)

ler <- function(base, arq) {
  read.csv(file.path(raiz, "bronze", base, arq), stringsAsFactors = FALSE,
           na.strings = c("", "NA"), encoding = "UTF-8", check.names = FALSE,
           fileEncoding = "")
}
anomalias <- data.frame()
anota <- function(base, tabela, regra, n, total, tratamento) {
  anomalias <<- rbind(anomalias, data.frame(base, tabela, regra,
    ocorrencias = as.integer(n), total = as.integer(total),
    pct = round(100 * n / total, 3), tratamento))
}
guardar <- function(x, nome) saveRDS(x, file.path(prata, paste0(nome, ".rds")))

# ---- BRONZE: manifesto ----
arqs <- list.files(file.path(raiz, "bronze"), recursive = TRUE, full.names = TRUE)
manifesto <- data.frame(
  arquivo = sub(paste0(".*bronze[/\\\\]"), "", arqs),
  bytes = file.size(arqs),
  md5 = unname(tools::md5sum(arqs)),
  linhas = vapply(arqs, function(a) if (grepl("\\.csv$", a))
    nrow(read.csv(a, check.names = FALSE)) else NA_integer_, 1L))
write.csv(manifesto, file.path(rel, "bronze_manifesto.csv"), row.names = FALSE)

# ---- OLIST: pedidos ----
o <- ler("olist", "olist_orders_dataset.csv")
dt <- function(v) as.POSIXct(v, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
for (c in grep("timestamp|date|_at$", names(o), value = TRUE)) o[[c]] <- dt(o[[c]])
names(o) <- c("order_id", "customer_id", "status", "compra", "aprovacao",
              "postagem", "entrega", "previsao")
sim <- function(v) !is.na(v) & v
o$flag_entregue_sem_data <- o$status == "delivered" & is.na(o$entrega)
o$flag_nao_entregue_com_data <- o$status != "delivered" & !is.na(o$entrega)
o$flag_aprovacao_antes_compra <- sim(o$aprovacao < o$compra)
o$flag_postagem_antes_compra <- sim(o$postagem < o$compra)
o$flag_postagem_antes_aprovacao <- sim(o$postagem < o$aprovacao)
o$flag_entrega_antes_postagem <- sim(o$entrega < o$postagem)
o$flag_tempo_acima_60d <- sim(difftime(o$entrega, o$compra, units = "days") > 60)
n <- nrow(o)
regras <- c(flag_entregue_sem_data = "entregue sem data de entrega",
  flag_nao_entregue_com_data = "não entregue, mas com data de entrega",
  flag_aprovacao_antes_compra = "aprovação antes da compra",
  flag_postagem_antes_compra = "postagem antes da compra",
  flag_postagem_antes_aprovacao = "postagem antes da aprovação",
  flag_entrega_antes_postagem = "entrega antes da postagem",
  flag_tempo_acima_60d = "entrega demorou mais de 60 dias")
for (f in names(regras)) anota("Olist", "pedidos", regras[[f]], sum(o[[f]]), n,
  if (f == "flag_entregue_sem_data") "fora da análise de tempo" else "mantido e marcado")
guardar(o, "olist_pedidos")

# ---- OLIST: itens ----
it <- ler("olist", "olist_order_items_dataset.csv")
it$shipping_limit_date <- dt(it$shipping_limit_date)
lim <- quantile(it$price, 0.75) + 3 * IQR(it$price)
it$flag_frete_zero <- it$freight_value == 0
it$flag_preco_extremo <- it$price > lim
it$flag_limite_envio_apos_2018 <- sim(it$shipping_limit_date > dt("2018-12-31 23:59:59"))
anota("Olist", "itens", "frete igual a zero", sum(it$flag_frete_zero), nrow(it), "mantido (pode ser frete grátis)")
anota("Olist", "itens", "preço extremo (acima de Q3 + 3 IQR)", sum(it$flag_preco_extremo), nrow(it), "mantido; usar mediana")
anota("Olist", "itens", "limite de envio depois de 2018", sum(it$flag_limite_envio_apos_2018), nrow(it), "mantido e marcado")
anota("Olist", "pedidos", "pedido sem nenhum item", sum(!o$order_id %in% it$order_id), n, "sem preço/frete no ouro")
guardar(it, "olist_itens")

# ---- OLIST: pagamentos ----
pg <- ler("olist", "olist_order_payments_dataset.csv")
anota("Olist", "pagamentos", "tipo de pagamento não definido", sum(pg$payment_type == "not_defined"), nrow(pg), "mantido e marcado")
anota("Olist", "pagamentos", "zero parcelas", sum(pg$payment_installments == 0), nrow(pg), "mantido e marcado")
anota("Olist", "pagamentos", "valor pago igual a zero", sum(pg$payment_value == 0), nrow(pg), "mantido (vale/voucher)")
anota("Olist", "pedidos", "pedido sem pagamento", sum(!o$order_id %in% pg$order_id), n, "mantido")
vi <- tapply(it$price + it$freight_value, it$order_id, sum)
vp <- tapply(pg$payment_value, pg$order_id, sum)
ids <- intersect(names(vi), names(vp))
anota("Olist", "pagamentos", "total pago difere de itens + frete em mais de R$ 1", sum(abs(vp[ids] - vi[ids]) > 1), length(ids), "mantido (juros ou descontos possíveis)")
guardar(pg, "olist_pagamentos")

# ---- OLIST: avaliações ----
rv <- ler("olist", "olist_order_reviews_dataset.csv")
rv$review_creation_date <- dt(rv$review_creation_date)
rv$review_answer_timestamp <- dt(rv$review_answer_timestamp)
anota("Olist", "avaliações", "review_id repetido em mais de um pedido", sum(duplicated(rv$review_id)), nrow(rv), "mantido")
anota("Olist", "avaliações", "avaliação extra do mesmo pedido", sum(duplicated(rv$order_id)), nrow(rv), "fica a resposta mais recente")
anota("Olist", "avaliações", "sem comentário escrito", sum(is.na(rv$review_comment_message)), nrow(rv), "nota é usada mesmo assim")
rv <- rv[order(rv$order_id, rv$review_answer_timestamp, decreasing = TRUE), ]
rv <- rv[!duplicated(rv$order_id), ]
anota("Olist", "pedidos", "pedido sem avaliação", sum(!o$order_id %in% rv$order_id), n, "fora da análise de nota")
ent <- o$entrega[match(rv$order_id, o$order_id)]
rv$flag_avaliada_antes_da_entrega <- sim(as.Date(rv$review_creation_date) < as.Date(ent))
anota("Olist", "avaliações", "pesquisa criada antes da entrega", sum(rv$flag_avaliada_antes_da_entrega), nrow(rv), "marcado (nota pode refletir a espera)")
guardar(rv, "olist_avaliacoes")

# ---- OLIST: produtos, clientes, vendedores ----
pr <- ler("olist", "olist_products_dataset.csv")
tr <- ler("olist", "product_category_name_translation.csv")
names(tr)[1] <- "product_category_name"
anota("Olist", "produtos", "sem categoria", sum(is.na(pr$product_category_name)), nrow(pr), "vira 'sem_categoria'")
anota("Olist", "produtos", "peso zero", sum(pr$product_weight_g == 0, na.rm = TRUE), nrow(pr), "peso vira ausente")
anota("Olist", "produtos", "sem dimensões", sum(is.na(pr$product_length_cm)), nrow(pr), "mantido")
semtrad <- setdiff(na.omit(unique(pr$product_category_name)), tr$product_category_name)
anota("Olist", "produtos", "categoria sem tradução na tabela auxiliar", length(semtrad), length(unique(na.omit(pr$product_category_name))), "usa o nome em português")
pr$product_weight_g[which(pr$product_weight_g == 0)] <- NA
pr$product_category_name[is.na(pr$product_category_name)] <- "sem_categoria"
names(pr) <- sub("lenght", "length", names(pr))
anota("Olist", "produtos", "nome de coluna com erro de grafia (lenght)", 2, ncol(pr), "renomeado para length")
guardar(pr, "olist_produtos")

cep <- function(v) sprintf("%05d", v)
cl <- ler("olist", "olist_customers_dataset.csv")
cl$cep <- cep(cl$customer_zip_code_prefix)
anota("Olist", "clientes", "CEP perde o zero à esquerda se lido como número", sum(cl$customer_zip_code_prefix < 10000), nrow(cl), "convertido em texto de 5 dígitos")
guardar(cl, "olist_clientes")
vd <- ler("olist", "olist_sellers_dataset.csv")
vd$cep <- cep(vd$seller_zip_code_prefix)
anota("Olist", "vendedores", "cidade com número ou separador estranho", sum(grepl("[0-9/\\\\@]|,", vd$seller_city)), nrow(vd), "usa-se o CEP e o estado")
guardar(vd, "olist_vendedores")

# ---- OLIST: geolocalização ----
g <- ler("olist", "olist_geolocation_dataset.csv")
ng <- nrow(g)
anota("Olist", "geolocalização", "linhas exatamente repetidas", sum(duplicated(g)), ng, "removidas")
g <- g[!duplicated(g), ]
fora <- g$geolocation_lat > 5.3 | g$geolocation_lat < -33.8 |
        g$geolocation_lng > -34.7 | g$geolocation_lng < -74
anota("Olist", "geolocalização", "coordenada fora do Brasil", sum(fora), nrow(g), "removida do centro por CEP")
sem_acento <- tolower(iconv(g$geolocation_city, "UTF-8", "ASCII//TRANSLIT"))
anota("Olist", "geolocalização", "grafias diferentes da mesma cidade (acentos)",
      length(unique(g$geolocation_city)) - length(unique(sem_acento)), length(unique(g$geolocation_city)), "padronizar sem acento")
g <- g[!fora, ]
g$cep <- cep(g$geolocation_zip_code_prefix)
centro <- aggregate(cbind(lat = geolocation_lat, lng = geolocation_lng) ~ cep, data = g, FUN = median)
anota("Olist", "clientes", "CEP sem coordenada", sum(!cl$cep %in% centro$cep), nrow(cl), "distância fica ausente")
guardar(centro, "olist_cep_centro")

# ---- MEITUAN: despachos ----
w <- read.csv(file.path(raiz, "bronze", "meituan", "all_waybill_info_meituan_0322.csv"))
w <- w[, !names(w) %in% c("X", "")]
nw <- nrow(w)
anota("Meituan", "despachos", "despacho recusado pelo entregador", sum(w$is_courier_grabbed == 0), nw, "fora da análise de tempo")
anota("Meituan", "despachos", "pedido redistribuído (linha extra do mesmo pedido)", sum(duplicated(w$order_id)), nw, "conta-se o despacho aceito")
anota("Meituan", "despachos", "aceito, mas sem horário de chegada", sum(w$is_courier_grabbed == 1 & w$arrive_time == 0), nw, "fora da análise de tempo")
anota("Meituan", "despachos", "sem previsão de preparo (zero)", sum(w$estimate_meal_prepare_time == 0), nw, "vira ausente")
anota("Meituan", "despachos", "horário de distribuição zerado", sum(w$dispatch_time == 0), nw, "vira ausente")
zeros <- c("dispatch_time", "grab_time", "fetch_time", "arrive_time",
           "estimate_meal_prepare_time", "grab_lat", "grab_lng")
for (c in zeros) w[[c]][w[[c]] == 0] <- NA
w$flag_coleta_antes_aceite <- sim(w$fetch_time < w$grab_time)
w$flag_chegada_antes_coleta <- sim(w$arrive_time < w$fetch_time)
w$flag_coleta_antes_preparo <- sim(w$fetch_time < w$estimate_meal_prepare_time)
w$data <- as.Date(as.POSIXct(w$platform_order_time + 8 * 3600, origin = "1970-01-01", tz = "UTC"))
w$flag_fora_do_periodo <- w$data < as.Date("2022-10-17") | w$data > as.Date("2022-10-24")
w$fim_de_semana <- format(w$data, "%u") %in% c("6", "7")
w$flag_marcador_fds_divergente <- w$fim_de_semana != (w$is_weekend == 1)
rad <- pi / 180
hav <- function(la1, lo1, la2, lo2) {
  a <- sin((la2 - la1) * rad / 2)^2 + cos(la1 * rad) * cos(la2 * rad) * sin((lo2 - lo1) * rad / 2)^2
  2 * 6371 * asin(pmin(1, sqrt(a)))
}
# Coordenadas vêm em inteiros (graus x 1e6) e deslocadas por privacidade.
# Só a diferença entre origem e destino é usada; o deslocamento da latitude é
# desprezível segundo a documentação.
w$dist_km <- hav(w$sender_lat / 1e6, w$sender_lng / 1e6, w$recipient_lat / 1e6, w$recipient_lng / 1e6)
w$flag_distancia_acima_15km <- w$dist_km > 15
w$flag_tempo_acima_3h <- sim((w$arrive_time - w$platform_order_time) > 3 * 3600)
anota("Meituan", "despachos", "coleta registrada antes do aceite", sum(w$flag_coleta_antes_aceite), nw, "etapa vira ausente")
anota("Meituan", "despachos", "chegada registrada antes da coleta", sum(w$flag_chegada_antes_coleta), nw, "etapa vira ausente")
anota("Meituan", "despachos", "coleta antes do horário estimado de preparo", sum(w$flag_coleta_antes_preparo), nw, "esperado: preparo é estimativa")
anota("Meituan", "despachos", "pedido feito fora de 17 a 24/10", sum(w$flag_fora_do_periodo), nw, "fora da análise principal")
anota("Meituan", "despachos", "marcador de fim de semana diverge da data", sum(w$flag_marcador_fds_divergente), nw, "usa-se a data do pedido")
anota("Meituan", "despachos", "distância em linha reta acima de 15 km", sum(w$flag_distancia_acima_15km), nw, "mantido e marcado")
anota("Meituan", "despachos", "entrega levou mais de 3 horas", sum(w$flag_tempo_acima_3h), nw, "mantido (maioria é agendado)")
anota("Meituan", "despachos", "pedido agendado", sum(w$is_prebook == 1), nw, "fora da análise principal")
guardar(w, "meituan_despachos")

# ---- MEITUAN: ondas de entrega e entradas do despacho ----
cw <- read.csv(file.path(raiz, "bronze", "meituan", "courier_wave_info_meituan.csv"), stringsAsFactors = FALSE)
lista <- strsplit(gsub("\\[|\\]| ", "", cw$order_ids), ",")
cw$n_pedidos <- lengths(lista)
longo <- data.frame(linha = rep(seq_len(nrow(cw)), cw$n_pedidos), order_id = as.integer(unlist(lista)))
ac <- w[w$is_courier_grabbed == 1, c("order_id", "grab_time")]
longo$grab <- ac$grab_time[match(longo$order_id, ac$order_id)]
primeiro <- tapply(longo$grab, longo$linha, min, na.rm = FALSE)
cw$flag_inicio_divergente <- sim(cw$wave_start_time != as.numeric(primeiro[as.character(seq_len(nrow(cw)))]))
cw$flag_fim_antes_inicio <- cw$wave_end_time < cw$wave_start_time
anota("Meituan", "ondas", "início da onda diferente do primeiro aceite", sum(cw$flag_inicio_divergente), nrow(cw), "erro citado na documentação; não usar o início")
anota("Meituan", "ondas", "fim da onda antes do início", sum(cw$flag_fim_antes_inicio), nrow(cw), "marcado")
anota("Meituan", "ondas", "combinação dia-entregador-onda repetida", sum(duplicated(cw[, c("dt", "courier_id", "wave_id")])), nrow(cw), "marcado")
anota("Meituan", "ondas", "pedido citado que não existe nos despachos aceitos", sum(is.na(longo$grab)), nrow(longo), "marcado")
guardar(cw, "meituan_ondas")
longo$n_pedidos <- cw$n_pedidos[longo$linha]
guardar(longo[, c("order_id", "n_pedidos")], "meituan_pedido_onda")

dw <- read.csv(file.path(raiz, "bronze", "meituan", "dispatch_waybill_meituan.csv"), check.names = FALSE)
dr <- read.csv(file.path(raiz, "bronze", "meituan", "dispatch_rider_meituan.csv"), check.names = FALSE)
anota("Meituan", "entradas de despacho", "pedido repetido", sum(duplicated(dw$order_id)), nrow(dw), "mantido")
anota("Meituan", "entradas de despacho", "pedido ausente na tabela de despachos", sum(!dw$order_id %in% w$order_id), nrow(dw), "marcado")
anota("Meituan", "candidatos", "entregador ausente na tabela de despachos", sum(!dr$courier_id %in% w$courier_id), nrow(dr), "marcado")
guardar(dw, "meituan_despacho_pedidos"); guardar(dr, "meituan_despacho_candidatos")

write.csv(anomalias, file.path(rel, "silver_anomalias.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(manifesto[, c("arquivo", "linhas", "bytes")], row.names = FALSE)
print(anomalias[, 1:6], row.names = FALSE)
