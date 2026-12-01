# O prazo prometido se cumpre?

**Tempo de entrega e atrasos analisados em R**

Projeto final da disciplina Análise Estatística de Dados, 2/2026.

## Objetivo

Analisar dados reais de entregas para medir o tempo de entrega e a taxa de atraso, verificar se o prazo informado ao cliente se cumpre e comparar os pressupostos dos testes clássicos (normalidade e igualdade de variâncias) com o comportamento observado nos dados.

## Estrutura do repositório

| Caminho | Conteúdo |
|---|---|
| [`docs/`](docs) | [Documento do projeto](docs/Projeto_Final_AED.pdf) e [apresentação](docs/Apresentacao.pdf) |
| [`scripts/`](scripts) | Código em R |
| [`medalhao/`](medalhao) | Ampliação exploratória: camadas bronze, prata e ouro, com Olist completa e Meituan |
| [`resultados/`](resultados) | Saída dos testes e gráficos gerados pelo script |
| [`dados/`](dados) | Instruções para obter a base (o CSV não é versionado) |

## Dados

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), arquivo `olist_orders_dataset.csv`, com pedidos feitos no Brasil entre 2016 e 2018. São entregas de compras pela internet, e não de refeições. A análise usou uma [cópia pública no Hugging Face](https://huggingface.co/datasets/bulutttt/olist-raw-data). Veja [como obter o arquivo](dados/README.md).

## Como reproduzir

É preciso ter o R instalado (a análise foi feita na versão 4.6.2). Nenhum pacote adicional é necessário.

Com o CSV na pasta `dados/`, execute na raiz do repositório:

```bash
Rscript scripts/analise_entregas.R dados/olist_orders_dataset.csv resultados
```

No RStudio, também é possível abrir o script, clicar em **Source** e selecionar o CSV. Nesse caso, a pasta `resultados` é criada ao lado do arquivo escolhido.

## Construção do projeto

1. **Escolha da base.** Era necessário ter, para cada pedido, a data prometida e a data real de entrega.
2. **Seleção dos pedidos.** Entram os pedidos com situação `delivered`, as três datas preenchidas e entrega posterior à compra: 96.470 de 99.441.
3. **Variáveis criadas.** Tempo de entrega (dias entre compra e entrega), prazo prometido (dias entre compra e data prevista) e atraso (entrega em dia posterior ao previsto).
4. **Descrição.** Média, mediana, desvio-padrão, quartis, assimetria e quatro gráficos.
5. **Testes de hipótese**, com α = 0,05:
   - taxa de atraso contra 5% (binomial exato), referência adotada no projeto e não uma meta da empresa;
   - normalidade do tempo e do seu logaritmo (Shapiro-Wilk, amostra de 5.000 pedidos, semente 2026);
   - 2017 contra 2018: variâncias (F e Fligner-Killeen), tempo de entrega (t de Welch e Mann-Whitney) e proporção de atrasos. Como 2018 vai só até agosto, a comparação usa janeiro a agosto nos dois anos.
6. **Verificação.** As comparações foram repetidas com os anos como estão na base e sem o 1% de entregas mais demoradas, além de outra referência de atraso (7%).

## Resultados

| Medida (dias) | Tempo de entrega | Prazo prometido |
|---|---|---|
| Média | 12,56 | 23,74 |
| Mediana | 10,22 | 23,23 |
| Desvio-padrão | 9,55 | 8,76 |

| Teste | Resultado | Decisão |
|---|---|---|
| Binomial (atraso ≤ 5%) | 6,77% (IC de 95%: 6,62% a 6,93%) | Rejeita H0 |
| Shapiro-Wilk, tempo | W = 0,788 | Rejeita a normalidade |
| Shapiro-Wilk, logaritmo | W = 0,995 | Rejeita a normalidade |
| F (variâncias), jan a ago | razão de 1,021; p = 0,064 | Não rejeita H0 |
| Fligner-Killeen, jan a ago | χ² = 336,82; p &lt; 0,001 | Dispersão maior em 2018 |
| t de Welch, jan a ago | 12,18 e 12,14 dias; p = 0,55 | Não rejeita H0 |
| Mann-Whitney, jan a ago | W = 6,13×10⁸; p &lt; 0,001 | Há deslocamento |
| Proporção de atrasos, jan a ago | 3,50% (2017) e 7,73% (2018); p &lt; 0,001 | Proporções diferentes |

Nos três primeiros testes da tabela (binomial e Shapiro-Wilk), p &lt; 0,001. A saída completa está em [`resultados/resultados.txt`](resultados/resultados.txt).

### Principais leituras

- De janeiro a agosto, o tempo médio de entrega não mostrou mudança, mas a mediana caiu de 10,44 para 9,48 dias.
- A taxa de atraso mais que dobrou, enquanto o prazo prometido médio caiu de 25,38 para 22,80 dias. Isso não demonstra causa.
- Com todos os pedidos, o teste F não detecta diferença de dispersão, e o Fligner-Killeen detecta. Sem o 1% mais demorado, o F passa a apontar a mesma direção (razão de 0,71): poucos extremos escondiam a diferença.
- Comparar 2017 inteiro com 2018 até agosto indicaria queda no tempo médio, efeito que desaparece quando se usam os mesmos meses.
- A conclusão sobre atraso depende da referência: contra 7%, a hipótese nula não seria rejeitada.
- Contando atraso a partir da 0h do dia previsto, a taxa seria de 8,11%.

![Histograma do tempo de entrega](resultados/1_histograma.png)

![Q-Q plot do tempo de entrega](resultados/2_qqplot.png)

![Tempo de entrega, janeiro a agosto](resultados/3_boxplot_ano.png)

![Taxa de atraso por mês](resultados/4_atraso_mensal.png)

## Limitações

- Os resultados valem para uma única empresa e para o período da base.
- Pedidos cancelados ou não entregues ficam de fora.
- Os pedidos de 2018 vão só até agosto, por isso a comparação anual usa os mesmos meses.
- Os testes supõem observações independentes, o que é discutível em entregas feitas na mesma época.
- Há poucas inconsistências de datas na base: 23 pedidos entregues antes da postagem e 166 postados antes da compra (a data de postagem não é usada).
- Com tantas observações, diferenças pequenas já são estatisticamente significativas.

## Referências

- BOX, G. E. P. Non-normality and tests on variances. *Biometrika*, v. 40, p. 318-335, 1953.
- BUSSAB, W. O.; MORETTIN, P. A. *Estatística básica*. 9. ed. São Paulo: Saraiva, 2017.
- CONOVER, W. J.; JOHNSON, M. E.; JOHNSON, M. M. A comparative study of tests for homogeneity of variances, with applications to the outer continental shelf bidding data. *Technometrics*, v. 23, p. 351-361, 1981.
- MANN, H. B.; WHITNEY, D. R. On a test of whether one of two random variables is stochastically larger than the other. *The Annals of Mathematical Statistics*, v. 18, n. 1, p. 50-60, 1947.
- OLIST. *Brazilian E-Commerce Public Dataset by Olist*. Kaggle.
- R CORE TEAM. *R: a language and environment for statistical computing*. Versão 4.6.2. Vienna: R Foundation for Statistical Computing, 2026.
- SHAPIRO, S. S.; WILK, M. B. An analysis of variance test for normality (complete samples). *Biometrika*, v. 52, n. 3-4, p. 591-611, 1965.
- WELCH, B. L. The generalization of "Student's" problem when several different population variances are involved. *Biometrika*, v. 34, n. 1-2, p. 28-35, 1947.

## Ampliação exploratória

Além da análise principal, a pasta [`medalhao/`](medalhao) organiza todos os arquivos da Olist e os dados de entrega de refeições da Meituan em camadas bronze, prata e ouro, com catálogo de anomalias e análises adicionais. Ela não substitui o projeto principal.

*This research was supported by data provided by Meituan.*

## Uso de IA e ferramentas

O Claude (Anthropic) foi utilizado para pesquisar as referências, escrever e executar o código em R, redigir as definições, a descrição dos dados, o plano de análise, a leitura dos resultados e este README, além de montar a apresentação, formatar o documento e organizar o repositório.

Ferramentas: R 4.6.2, Git, GitHub, Hugging Face (cópia da base) e Desktop Commander (geração do PDF).
