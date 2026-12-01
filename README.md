# O prazo prometido se cumpre?

**Tempo de entrega e atrasos analisados em R**

Projeto final da disciplina Análise Estatística de Dados, 2/2026.

## Objetivo

Analisar dados reais de entregas para medir o tempo de entrega e a taxa de atraso, verificar se o prazo informado ao cliente se cumpre e comparar os pressupostos dos testes clássicos (sobretudo a normalidade) com o comportamento observado nos dados.

## Estrutura do repositório

| Caminho | Conteúdo |
|---|---|
| [`docs/`](docs) | [Documento do projeto](docs/Projeto_Final_AED.pdf) e [apresentação](docs/Apresentacao.pdf) |
| [`scripts/`](scripts) | Código em R |
| [`resultados/`](resultados) | Saída dos testes e gráficos gerados pelo script |
| [`dados/`](dados) | Instruções para obter a base (o CSV não é versionado) |
| [`medalhao/`](medalhao) | Ampliação exploratória: camadas bronze, prata e ouro, com Olist completa e Meituan |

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
4. **Descrição.** Média, mediana, variância, desvio-padrão, mínimo, máximo, intervalos de confiança e quatro gráficos.
5. **Comparação com o modelo normal.** Proporção de valores a até 1, 2 e 3 desvios-padrão da média.
6. **Testes de hipótese**, com α = 0,05, todos para uma amostra:
   - z para uma proporção: taxa de atraso contra 5%, referência adotada no projeto e não uma meta da empresa;
   - t para uma média, qui-quadrado para uma variância e z para uma proporção: 2018 contra os valores de 2017, tratados como referência. Como 2018 vai só até agosto, a comparação usa janeiro a agosto nos dois anos.
7. **Verificação.** As comparações foram repetidas com os anos como estão na base e sem o 1% de entregas mais demoradas, além de outra referência de atraso (7%).

A análise se limita ao conteúdo dos materiais da disciplina.

## Resultados

| Medida | Tempo de entrega | Prazo prometido |
|---|---|---|
| Média (dias) | 12,56 | 23,74 |
| Mediana (dias) | 10,22 | 23,23 |
| Variância (dias²) | 91,13 | 76,76 |
| Desvio-padrão (dias) | 9,55 | 8,76 |

| Intervalo em torno da média | Dados | Modelo normal |
|---|---|---|
| Até 1 desvio-padrão | 83,79% | 68,26% |
| Até 2 desvios-padrão | 95,98% | 95,46% |
| Até 3 desvios-padrão | 98,37% | 99,73% |

| Teste | Resultado | Decisão |
|---|---|---|
| z: atraso maior que 5% | 6,77% (IC de 95%: 6,61% a 6,93%); z = 25,27 | Rejeita H0 |
| t: média de 2018 | 12,14 contra 12,18 dias; t = −1,12; p = 0,263 | Não rejeita H0 |
| Qui-quadrado: variância de 2018 | 88,91 contra 90,80; χ² = 51.679; p &lt; 0,001 | Rejeita H0 (menor) |
| z: atrasos de 2018 | 7,73% contra 3,50%; z = 52,92; p &lt; 0,001 | Rejeita H0 (maior) |

A saída completa está em [`resultados/resultados.txt`](resultados/resultados.txt).

### Principais leituras

- O tempo de entrega não segue a normal: uma normal com a mesma média e desvio daria 9,4% de chance de um tempo negativo.
- De janeiro a agosto, não se detectou mudança no tempo médio, mas a mediana caiu de 10,44 para 9,48 dias.
- A taxa de atraso mais que dobrou, enquanto o prazo prometido médio caiu de 25,38 para 22,80 dias. Isso não demonstra causa.
- **O teste de variância muda de direção por causa dos extremos.** Com todos os pedidos, 2018 variou menos (90,80 para 88,91). Sem o 1% mais demorado, variou mais (44,87 para 63,20). Como o teste supõe normalidade, o valor p pequeno não garante a conclusão.
- Comparar 2017 inteiro com 2018 até agosto indicaria queda no tempo médio, efeito que desaparece quando se usam os mesmos meses.
- A conclusão sobre atraso depende da referência: contra 7%, a hipótese nula não seria rejeitada.
- Contando atraso a partir da 0h do dia previsto, a taxa seria de 8,11%.

![Histograma do tempo de entrega](resultados/1_histograma.png)

![Dados e modelo normal](resultados/2_histograma_normal.png)

![Tempo de entrega, janeiro a agosto de cada ano](resultados/3_histograma_ano.png)

![Taxa de atraso por mês](resultados/4_atraso_mensal.png)

## Limitações

- Os resultados valem para uma única empresa e para o período da base.
- Pedidos cancelados ou não entregues ficam de fora.
- Os pedidos de 2018 vão só até agosto, por isso a comparação anual usa os mesmos meses.
- Os testes supõem observações independentes, o que é discutível em entregas feitas na mesma época.
- Na comparação entre anos, o valor de 2017 é tratado como conhecido, sem considerar a variação dele.
- Há poucas inconsistências de datas na base: 23 pedidos entregues antes da postagem e 166 postados antes da compra (a data de postagem não é usada).
- Com tantas observações, diferenças pequenas já são estatisticamente significativas.

## Referências

- BUSSAB, W. O.; MORETTIN, P. A. *Estatística básica*. 9. ed. São Paulo: Saraiva, 2017.
- FARIAS, Ana Maria Lima de. *Inferência estatística*. Niterói: Universidade Federal Fluminense, Departamento de Estatística, 2008. Apostila.
- *Modelos discretos*: capítulo 3. Material de aula.
- OLIST. *Brazilian E-Commerce Public Dataset by Olist*. Kaggle.
- *Principais modelos contínuos*. Material de aula.
- R CORE TEAM. *R: a language and environment for statistical computing*. Versão 4.6.2. Vienna: R Foundation for Statistical Computing, 2026.

## Ampliação exploratória

Além da análise principal, a pasta [`medalhao/`](medalhao) organiza todos os arquivos da Olist e os dados de entrega de refeições da Meituan em camadas bronze, prata e ouro, com catálogo de anomalias e resumos adicionais. Ela não substitui o projeto principal.

*This research was supported by data provided by Meituan.*

## Uso de IA e ferramentas

O Claude (Anthropic) foi utilizado para pesquisar as referências, escrever e executar o código em R, redigir as definições, a descrição dos dados, o plano de análise, a leitura dos resultados e este README, adaptar a análise ao conteúdo dos materiais da disciplina, além de montar a apresentação, formatar o documento e organizar o repositório.

Ferramentas: R 4.6.2, Git, GitHub, Hugging Face (cópia da base) e Microsoft Edge (geração dos PDFs).
