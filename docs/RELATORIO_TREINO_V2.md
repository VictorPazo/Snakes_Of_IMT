# Relatorio do treino v2 - Classificacao de serpentes brasileiras

TCC - Instituto Maua de Tecnologia

## 1. Configuracao

| Item | Valor |
|---|---|
| Arquitetura | ConvNeXt-Tiny (pre-treinada ImageNet) |
| Resolucao | 384 px |
| Epocas | 66 (6 + 10 + 50, descongelamento gradual) |
| Otimizador | AdamW + OneCycleLR |
| Loss | CrossEntropy + label smoothing 0.1 |
| Augmentation | RandomResizedCrop, TrivialAugmentWide, RandomErasing, MixUp/CutMix |
| Balanceamento | WeightedRandomSampler |
| Classes | 246 especies (>=30 imagens) |
| Imagens | 78.139 (54.697 treino / 11.721 val / 11.721 teste) |

## 2. Cobertura das especies brasileiras

| | Especies | % do total |
|---|---|---|
| Serpentes descritas no Brasil (SBH) | ~405 | 100% |
| Presentes no dataset bruto | 394 | 97% |
| Com imagens apos a preparacao | 281 | 69% |
| **Classificadas pelo modelo** | **246** | **61%** |

O dataset bruto cobre 97% das serpentes brasileiras. A reducao para as 246 classificadas vem da falta de imagens suficientes (minimo de 30 por especie), nao de recorte de escopo: o gargalo e a disponibilidade de fotos.

> O numero total de serpentes do Brasil cresce a cada atualizacao da Lista de Repteis do Brasil (SBH, revista *Herpetologia Brasileira*): 365 em 2009, 392 em 2014, ~405 nas contagens recentes. Citar a edicao mais recente da lista.

## 3. Resultados no conjunto de teste

| Metrica | v1 (288px, 40 ep) | v2 (384px, 66 ep) | Ganho |
|---|---|---|---|
| **Accuracy** | 70.74% | **76.82%** | +6.08 p.p. |
| **Top-3 accuracy** | 85.83% | **89.95%** | +4.12 p.p. |
| **F1-macro** | 67.68% | **73.25%** | +5.57 p.p. |
| **F1 ponderado** | 70.66% | **76.69%** | +6.03 p.p. |
| **Precision macro** | 70.06% | **77.15%** | +7.09 p.p. |
| **Recall macro** | 67.24% | **71.34%** | +4.10 p.p. |

### Efeito do Test-Time Augmentation

| | Accuracy | Top-3 | F1-macro |
|---|---|---|---|
| Sem TTA | 76.42% | 89.76% | 72.75% |
| Com TTA | 76.82% | 89.95% | 73.25% |
| Ganho | +0.40 p.p. | +0.19 p.p. | +0.50 p.p. |

TTA adotado nos relatorios finais: **True**

## 4. Confianca e calibracao

| Acuracia | Valor |
|---|---|
| Top-1 | 76.82% |
| Top-3 | 89.95% |
| Top-5 | 93.04% |
| Top-10 | 95.95% |

Confianca media quando **acerta**: 74.4% | quando **erra**: 37.0%

A separacao entre esses dois valores mostra que o modelo e bem calibrado: ele expressa duvida justamente nos casos em que erra.

### Acuracia por faixa de confianca

| Confianca | % das fotos | Acuracia |
|---|---|---|
| 0%-20% | 7.4% | 23.6% |
| 20%-40% | 15.8% | 46.8% |
| 40%-60% | 16.3% | 65.6% |
| 60%-80% | 18.5% | 85.3% |
| 80%-90% | 13.4% | 95.9% |
| 90%-101% | 28.6% | 99.1% |

### Se o app so responder acima de um limiar

| Limiar | Responde | Acerta entre as respondidas |
|---|---|---|
| 50% | 68.7% | 91.3% |
| 60% | 60.5% | 94.2% |
| 70% | 51.6% | 96.4% |
| 80% | 42.0% | 98.1% |
| 90% | 28.6% | 99.1% |

**Implicacao para o aplicativo:** acima de 80% de confianca o modelo acerta 98,1% das vezes, cobrindo 42% das fotos — o que sustenta uma interface com resposta unica nesses casos, tres sugestoes na faixa intermediaria e um aviso explicito de baixa confianca no restante, orientando a procurar atendimento medico em vez de confiar na identificacao.

## 5. Distribuicao do desempenho

| Faixa | Especies (v2) | Especies (v1) |
|---|---|---|
| &ge;90% | 19 | 12 |
| 70-90% | 129 | 104 |
| 50-70% | 73 | 99 |
| <50% | 25 | 31 |

Media: 71.3% | Mediana: 74.4%

## 6. Especies peconhentas

48 especies dos generos Bothrops, Bothrocophias, Crotalus, Lachesis, Micrurus, Leptomicrurus.

- Acuracia media: **72.7%**
- Acima de 70%: 28 de 48
- Abaixo de 50%: 5

As 12 de maior relevancia clinica:

| Especie | v1 | v2 | Variacao |
|---|---|---|---|
| *Bothrops jararaca* | 77.0% | **76.3%** | -0.7 |
| *Bothrops jararacussu* | 73.3% | **89.5%** | +16.3 |
| *Bothrops alternatus* | 82.3% | **87.1%** | +4.8 |
| *Bothrops atrox* | 52.8% | **69.7%** | +16.9 |
| *Bothrops moojeni* | 73.5% | **78.4%** | +4.9 |
| *Bothrops leucurus* | 45.7% | **48.6%** | +2.9 |
| *Crotalus durissus* | 77.5% | **83.0%** | +5.4 |
| *Lachesis muta* | 88.2% | **91.4%** | +3.2 |
| *Micrurus corallinus* | 92.4% | **93.5%** | +1.1 |
| *Micrurus frontalis* | 66.7% | **61.1%** | -5.6 |
| *Micrurus ibiboboca* | 33.3% | **50.0%** | +16.7 |
| *Micrurus lemniscatus* | 85.0% | **75.0%** | -10.0 |

## 7. Comparacao v1 -> v2 por especie

- Melhoraram: **168** especies
- Pioraram: 54
- Sem mudanca: 24
- Variacao media: +4.10 p.p.

Maiores ganhos:

| Especie | v1 | v2 | Ganho |
|---|---|---|---|
| *Phalotris matogrossensis* | 14.3% | 42.9% | +28.6 |
| *Dipsas variegata* | 52.9% | 76.5% | +23.5 |
| *Bothrops erythromelas* | 59.1% | 81.8% | +22.7 |
| *Atractus torquatus* | 44.4% | 66.7% | +22.2 |
| *Xenodon merremi* | 50.0% | 71.4% | +21.4 |
| *Atractus snethlageae* | 60.0% | 80.0% | +20.0 |
| *Apostolepis albicollaris* | 80.0% | 100.0% | +20.0 |
| *Xenodon neuwiedi* | 60.8% | 79.7% | +18.9 |

Maiores perdas (todas em especies com poucas imagens de teste):

| Especie | v1 | v2 | Perda | Imagens de teste |
|---|---|---|---|---|
| *Lygophis paucidens* | 83.3% | 66.7% | -16.7 | 6 |
| *Leptodeira pulchriceps* | 58.8% | 41.2% | -17.6 | 17 |
| *Lachesis rhombeata* | 88.9% | 66.7% | -22.2 | 9 |
| *Micrurus paraensis* | 50.0% | 25.0% | -25.0 | 4 |
| *Tantilla boipiranga* | 66.7% | 33.3% | -33.3 | 6 |
| *Siphlophis worontzowi* | 80.0% | 40.0% | -40.0 | 5 |

## 8. Relacao entre quantidade de imagens e acuracia

Coeficiente da tendencia: **+13.7 pontos percentuais** de acuracia a cada multiplicacao por 10 no numero de imagens.

Isso confirma que classes pequenas tem desempenho pior, mas mostra que o efeito e moderado: multiplicar as imagens por 10 rende algo em torno desse ganho, e nao dezenas de pontos. Boa parte da variacao vem de semelhanca visual entre especies proximas, nao de escassez de dados.

## 9. Maiores confusoes do modelo

| Especie real | Classificada como | % da especie |
|---|---|---|
| *Echinanthera melanostigma* | *Echinanthera cephalostriata* | 44.4% |
| *Oxyrhopus formosus* | *Oxyrhopus occipitalis* | 42.9% |
| *Phalotris nasutus* | *Pseudoboa neuwiedi* | 42.9% |
| *Apostolepis flavotorquata* | *Apostolepis assimilis* | 40.0% |
| *Xenodon guentheri* | *Atractus major* | 40.0% |
| *Thamnodynastes strigatus* | *Thamnodynastes nattereri* | 36.4% |
| *Atractus collaris* | *Tantilla melanocephala* | 33.3% |
| *Lachesis rhombeata* | *Lachesis muta* (ambas peconhentas) | 33.3% |
| *Lygophis paucidens* | *Lygophis lineatus* | 33.3% |
| *Micrurus ibiboboca* | *Micrurus bonita* (ambas peconhentas) | 33.3% |
| *Tantilla boipiranga* | *Tantilla melanocephala* | 33.3% |
| *Thamnodynastes pallidus* | *Thamnodynastes lanei* | 30.8% |
| *Boiruna maculata* | *Clelia clelia* | 28.6% |
| *Bothrops insularis* | *Corallus hortulana* | 28.6% |
| *Erythrolamprus aenigma* | *Philodryas nattereri* | 28.6% |

### Confusoes de risco: peconhenta classificada como nao peconhenta

| Especie real (peconhenta) | Classificada como | % |
|---|---|---|
| *Bothrops insularis* | *Corallus hortulana* | 28.6% |
| *Micrurus langsdorffi* | *Drymoluber dichrous* | 25.0% |
| *Micrurus paraensis* | *Atractus badius* | 25.0% |
| *Micrurus spixii* | *Atractus elaps* | 20.0% |
| *Micrurus spixii* | *Erythrolamprus aesculapii* | 20.0% |
| *Micrurus brasiliensis* | *Erythrolamprus aesculapii* | 14.3% |
| *Micrurus brasiliensis* | *Oxyrhopus trigeminus* | 14.3% |
| *Micrurus decoratus* | *Erythrolamprus aesculapii* | 14.3% |

## 10. Arquivos

```
D:\treino_v2\
  checkpoints\best_model.pth      <- o modelo (107 MB)
  outputs\classes.json            <- indice -> especie (indispensavel)
  outputs\test_results.json       <- metricas completas
  outputs\confusion_matrix.png    <- matriz 246x246
  outputs\gradcam_examples.png    <- explicabilidade
  analise\RELATORIO.md            <- este arquivo
  analise\graficos\               <- 10 graficos
  analise\csv\                    <- 4 planilhas
```

## 11. Observacoes metodologicas

- O conjunto de teste nunca foi usado para treino nem para selecao de modelo; o early stopping e o checkpoint do melhor modelo usaram apenas a validacao.
- O TTA nao causa vazamento: o rotulo nunca e consultado, apenas a mesma imagem de teste e observada tambem espelhada.
- Com 11.721 imagens de teste, a margem de erro da acuracia global e de aproximadamente +/-0,8 ponto percentual (95% de confianca). Ja as metricas por especie com menos de 20 imagens de teste tem margem muito maior e devem ser lidas com cautela.
- Data augmentation offline gravado nas pastas originais NAO foi usado, pois geraria vazamento entre treino e teste.
