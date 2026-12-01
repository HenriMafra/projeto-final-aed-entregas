# Ampliação: arquitetura medalhão com Olist e Meituan

Complemento exploratório ao projeto principal. Usa todos os arquivos da base da Olist e os dados de entrega de refeições da Meituan (China).

*This research was supported by data provided by Meituan.*

## Camadas

| Camada | Conteúdo | Onde fica |
|---|---|---|
| Bronze | Arquivos originais, sem alteração | `dados/bronze/` (não versionado) |
| Prata | Tipos corrigidos, datas convertidas e problemas marcados | `dados/silver/` (não versionado) |
| Ouro | Uma linha por entrega (não versionado) e tabelas-resumo, testes e gráficos | `dados/gold/` e [`relatorios/`](relatorios) |

Na prata, só são removidas cópias exatas e coordenadas fora do Brasil. As avaliações repetidas de um mesmo pedido são reduzidas à mais recente. Os demais problemas são marcados.

## Como obter os dados

| Pasta | Arquivos | Origem |
|---|---|---|
| `dados/bronze/olist/` | Os 9 arquivos CSV | [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (CC BY-NC-SA 4.0) ou a [cópia usada](https://huggingface.co/datasets/bulutttt/olist-raw-data) |
| `dados/bronze/meituan/` | `all_waybill_info_meituan_0322.csv` (descompactado), `courier_wave_info_meituan.csv`, `dispatch_rider_meituan.csv`, `dispatch_waybill_meituan.csv` | [Repositório oficial](https://github.com/meituan/Meituan-INFORMS-TSL-Research-Challenge) (CC BY-NC 4.0) |

A licença da Meituan não permite redistribuir os dados sem autorização, por isso eles não estão neste repositório.

## Como executar

Na raiz do repositório, com o R instalado (sem pacotes adicionais):

```bash
Rscript medalhao/01_bronze_silver.R dados medalhao/relatorios
Rscript medalhao/02_gold.R dados medalhao/relatorios
Rscript medalhao/03_meituan_complemento.R dados/bronze/meituan/all_waybill_info_meituan_0322.csv medalhao/relatorios/meituan_complemento
```

## Qualidade dos dados

O catálogo completo está em [`relatorios/silver_anomalias.csv`](relatorios/silver_anomalias.csv). Destaques:

- Olist: 261.831 linhas repetidas na geolocalização; 1.359 pedidos postados antes da aprovação; 23 entregas antes da postagem; 610 produtos sem categoria.
- Meituan: 85.797 despachos recusados; 9.907 sem previsão de preparo (gravada como zero); 65.904 ondas de entrega com início divergente, problema citado na documentação.

## Principais resultados

Saída completa em [`relatorios/gold_testes.txt`](relatorios/gold_testes.txt).

| Pergunta | Resultado | Técnica |
|---|---|---|
| Atraso vem com nota pior? | Nota 1 ou 2: 9,3% no prazo e 62,4% com atraso | Proporções e Mann-Whitney |
| O estado importa? | Atraso de 21,4% (AL) a 4,0% (PR); V de Cramér 0,14 | Qui-quadrado |
| Onde o tempo se acumula? | Transporte: mediana de 7,0 dias no prazo e 26,2 com atraso | Medianas e Mann-Whitney |
| A distância pesa? | Spearman 0,54; atraso de 4,5% até 100 km e 12,0% acima de 2.000 km | Spearman e regressão linear |
| A categoria importa? | Quase nada: V de Cramér 0,03 | Qui-quadrado |
| Meituan: a hora importa? | Atraso de 19,3% às 17h e 9,2% às 9h | Qui-quadrado |
| Meituan: o que aumenta a chance de atraso? | Razão de chances: recusa anterior 1,80; pico 1,42; cada km 1,36 | Regressão logística |

![Notas baixas por faixa de atraso](relatorios/g1_olist_nota.png)

![Atraso por estado](relatorios/g2_olist_uf.png)

![Etapas na Olist](relatorios/g4_olist_etapas.png)

![Atraso por hora na Meituan](relatorios/g5_meituan_hora.png)

![Etapas na Meituan](relatorios/g7_meituan_etapas.png)

## Cuidados na leitura

- **A nota é afetada pelo momento da pesquisa.** Em 74,5% dos pedidos atrasados, a pesquisa foi criada antes da entrega. Considerando só as criadas depois, nota 1 ou 2 aparece em 24,8% dos atrasos de 1 a 3 dias, contra 9,2% no prazo.
- **Nada aqui prova causa.** Os dados são observacionais.
- **A regressão logística explica pouco** (pseudo R² de McFadden de 0,03).
- **Pedidos não são independentes.** Na Meituan, a diferença de atraso entre dia útil e fim de semana não se sustenta quando o dia é a unidade (p = 0,29, 8 dias).
- **As duas bases não são comparáveis diretamente:** a Olist mede atraso em dias, no Brasil; a Meituan, pelo horário prometido, na China.
- A Meituan cobre apenas 8 dias de outubro de 2022.

## Uso de IA

O Claude (Anthropic) foi utilizado para escrever e executar os scripts desta ampliação, interpretar os resultados e redigir este texto.
