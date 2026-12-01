# Ampliação: arquitetura medalhão com Olist e Meituan

Complemento exploratório ao projeto principal. Usa todos os arquivos da base da Olist e os dados de entrega de refeições da Meituan (China). A estatística se limita ao conteúdo dos materiais da disciplina; a organização em camadas é uma prática de engenharia de dados.

*This research was supported by data provided by Meituan.*

## Camadas

| Camada | Conteúdo | Onde fica |
|---|---|---|
| Bronze | Arquivos originais, sem alteração | `dados/bronze/` (não versionado) |
| Prata | Tipos corrigidos, datas convertidas e problemas marcados | `dados/silver/` (não versionado) |
| Ouro | Uma linha por entrega (não versionado) e tabelas de resumo, intervalos e gráficos | `dados/gold/` e [`relatorios/`](relatorios) |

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

## Meituan em resumo

546.350 pedidos de 17 a 24 de outubro de 2022. Saída em [`relatorios/meituan_complemento/resultados_meituan.txt`](relatorios/meituan_complemento/resultados_meituan.txt).

| Medida | Resultado |
|---|---|
| Tempo de entrega | Média de 29,65 minutos (IC de 95%: 29,61 a 29,68); mediana de 27,90 |
| Prazo prometido | Mediana de 35,08 minutos |
| Taxa de atraso | 14,78% (IC de 95%: 14,68% a 14,87%) |
| Teste z, atraso maior que 5% | z = 331,59; p &lt; 0,001 |
| Até 1, 2 e 3 desvios da média | 70,41%, 96,39% e 99,29% (normal: 68,26%, 95,46% e 99,73%) |

O tempo da Meituan fica bem mais perto da normal que o da Olist nesses intervalos, mas a média ainda difere da mediana e o histograma é assimétrico.

![Meituan: dados e modelo normal](relatorios/meituan_complemento/m2_histograma_normal.png)

## Outros resumos

Tabelas completas em [`relatorios/gold_resumo.txt`](relatorios/gold_resumo.txt). São descrições: não houve teste de hipótese para estas comparações.

| Pergunta | O que se observa |
|---|---|
| Atraso vem com nota pior? | Nota 1 ou 2: 9,3% no prazo e 62,4% com atraso |
| O estado importa? | Atraso de 21,4% (AL) a 4,0% (PR) |
| Onde o tempo se acumula? | Transporte: mediana de 7,0 dias no prazo e 26,2 com atraso |
| A distância pesa? | Atraso de 4,5% até 100 km e 12,0% acima de 2.000 km |
| Meituan: a hora importa? | Atraso de 19,3% às 17h e 9,2% às 9h |
| Meituan: e a recusa anterior? | Atraso de 13,8% sem recusa e 23,3% com recusa |

![Notas baixas por faixa de atraso](relatorios/g1_olist_nota.png)

![Atraso por estado](relatorios/g2_olist_uf.png)

![Etapas na Olist](relatorios/g4_olist_etapas.png)

![Atraso por hora na Meituan](relatorios/g5_meituan_hora.png)

![Etapas na Meituan](relatorios/g7_meituan_etapas.png)

## Cuidados na leitura

- **A nota é afetada pelo momento da pesquisa.** Em 74,5% dos pedidos atrasados, a pesquisa foi criada antes da entrega. Considerando só as criadas depois, nota 1 ou 2 aparece em 24,8% dos atrasos de 1 a 3 dias, contra 9,2% no prazo.
- **Nada aqui prova causa.** Os dados são observacionais.
- **Pedidos não são independentes**, sobretudo os do mesmo dia; os intervalos podem ser mais estreitos do que deveriam.
- **As duas bases não são comparáveis diretamente:** a Olist mede atraso em dias, no Brasil; a Meituan, pelo horário prometido, na China.
- A Meituan cobre apenas 8 dias de outubro de 2022.

## Uso de IA

O Claude (Anthropic) foi utilizado para escrever e executar os scripts desta ampliação, interpretar os resultados e redigir este texto.
