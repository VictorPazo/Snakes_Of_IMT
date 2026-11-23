# 🐍 OphidIA

> **Uma foto pode salvar a sua vida em um acidente ofídico.**

Repositório do desenvolvimento do **OphidIA**, projeto de TCC do curso de Ciência da Computação do IMT – Instituto Mauá de Tecnologia: um **aplicativo mobile multiplataforma** que utiliza **Visão Computacional** e **Deep Learning** para identificar espécies de serpentes brasileiras a partir de fotos, trazendo informações rápidas e educativas para a população — especialmente em áreas rurais — e apoiando as primeiras ações em casos de acidente ofídico.

O projeto foi apresentado na feira **EUREKA** do IMT e submetido ao **CONIC-SEMESP** (Congresso Nacional de Iniciação Científica), na categoria "Em Andamento", e apresentado na **XXV Reunião Científica Anual (RCA)** do **Instituto Butantan**, cujo tema foi "Ciênc-IA com Inteligênc-IA: Desafios e Perspectivas".

> ⚠️ **Aviso:** o OphidIA é uma ferramenta educativa e de apoio. Ele não substitui a avaliação médica: em caso de acidente com serpente, procure atendimento de saúde imediatamente.

> 🇺🇸 **[Read this in English](#-ophidia-1)**

> 📲 **Testar no Android:** baixe o APK na aba **[Releases](../../releases)**.
> ⚙️ **[Como rodar o projeto em outra máquina — SETUP.md](SETUP.md)**

---

## 📱 Telas do Aplicativo

<table>
  <tr>
    <td align="center" valign="top"><img src="docs/screenshots/login.png" width="170"><br><sub>Login e modo visitante</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/home.png" width="170"><br><sub>Início e mapa de avistamentos</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/resultado.png" width="170"><br><sub>Serpente identificada</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/historico.png" width="170"><br><sub>Histórico</sub></td>
  </tr>
  <tr>
    <td align="center" valign="top"><img src="docs/screenshots/catalogo.png" width="170"><br><sub>Catálogo de espécies</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/configuracoes.png" width="170"><br><sub>Configurações</sub></td>
  </tr>
</table>

---

## 🎯 Objetivo

Desenvolver um aplicativo móvel capaz de identificar e classificar espécies de serpentes brasileiras por meio de redes neurais profundas (Deep Learning) com análise de imagens, fornecendo informações que auxiliem a população no reconhecimento das espécies em casos de acidentes ofídicos.

### Objetivos Específicos
- Aquisição, seleção, organização e preparação de imagens de serpentes brasileiras provenientes de bases de dados públicas, estruturando um dataset adequado ao treinamento;
- Desenvolvimento de um modelo de classificação baseado na arquitetura **ConvNeXt-Tiny**, empregando *transfer learning*, capaz de identificar **246 espécies** a partir de fotos enviadas pelo usuário;
- Implementação de um aplicativo multiplataforma que permita capturar, enviar imagens e receber informações sobre a espécie identificada;
- Avaliação do desempenho do modelo por meio de métricas como acurácia, top-3, F1 e calibração da confiança, analisando sua confiabilidade e robustez;
- Desenvolvimento de um modelo de detecção com a arquitetura **YOLO**, para localização do animal na imagem antes da classificação (versão inicial implementada, com refinamento previsto como evolução do projeto).

---

## ⚙️ Funcionalidades

- **Identificação por imagem**: classificação de espécies de serpentes brasileiras via captura de câmera ou upload da galeria do dispositivo;
- **Ficha da espécie**: nome popular e científico, nível de risco (alto, médio ou baixo), se é peçonhenta, família, gênero, tipo de dentição com ilustração e descrição, com o aviso de que o app pode errar e de que, na dúvida, se deve procurar um especialista;
- **Mapa de avistamentos próximos** na tela inicial, com a contagem de registros em 5 km nos últimos 30 dias, marcadores por nível de risco e integração com o Google Maps Platform;
- **Alertas de serpentes próximas**: aviso quando alguém registra uma serpente a menos de 10 km, configurável pelo usuário;
- **Histórico** das identificações, com abertura da ficha completa, fotos ampliáveis (com opção de salvar na galeria) e exclusão arrastando o item;
- **Salvar a identificação** no histórico ou no mapa, ou salvar a foto na galeria;
- **Catálogo de espécies** com as 246 espécies reconhecidas e busca por nome científico ou gênero;
- **SoroJá**: acesso direto, pelo aplicativo, ao SoroJá, site externo (não desenvolvido por este projeto) que permite consultar onde existem pontos de aplicação de soro antiofídico no Brasil e no mundo;
- **Cadastro, login e redefinição de senha**, além de **modo visitante** (sem cadastro nada é salvo, indicado para emergências);
- **Tutorial de uso**, que pode ser aberto novamente nas configurações;
- **Configurações**: alertas de proximidade, exibição opcional da confiança da IA e flash automático da câmera.

---

## 🧠 Metodologia (resumo)

O classificador usa a arquitetura **ConvNeXt-Tiny**, pré-treinada na ImageNet, com *transfer learning* e *fine-tuning* por descongelamento gradual, sobre um dataset próprio construído a partir das bases públicas **SnakeCLEF** e **iNaturalist**.

**Dataset:** 78.139 imagens (54.697 de treino, 11.721 de validação e 11.721 de teste), cobrindo **246 espécies** com pelo menos 30 imagens cada. Isso equivale a cerca de 61% das ~405 serpentes descritas no Brasil. O dataset bruto cobre 97% delas, e a redução vem da disponibilidade de fotos, não de um recorte de escopo.

**Treinamento (v2):** imagens de 384 px, 66 épocas (6 + 10 + 50), AdamW com OneCycleLR, *CrossEntropy* com *label smoothing* de 0,1, *data augmentation* (RandomResizedCrop, TrivialAugmentWide, RandomErasing, MixUp/CutMix) e amostragem ponderada (*WeightedRandomSampler*) para mitigar o desbalanceamento entre classes.

### Resultados no conjunto de teste

| Métrica | v1 (288 px, 40 épocas) | v2 (384 px, 66 épocas) |
|---|:---:|:---:|
| Acurácia | 70,74% | **76,82%** |
| Top-3 | 85,83% | **89,95%** |
| F1-macro | 67,68% | **73,25%** |

Na v2, a acurácia top-5 é de 93,04%. A margem de erro da acurácia global é de aproximadamente ±0,8 ponto percentual (95% de confiança).

**Calibração:** a confiança média é de 74,4% quando o modelo acerta e 37,0% quando erra. Acima de 80% de confiança, o modelo acerta 98,1% das vezes, cobrindo 42% das fotos, o que sustenta uma interface com resposta única nesses casos, três sugestões na faixa intermediária e um aviso de baixa confiança no restante.

**Limitações:** espécies com poucas imagens e espécies visualmente parecidas têm desempenho menor, e há confusões de risco entre espécies peconhentas e não peconhentas (nas 48 espécies peconhentas, a acurácia média é de 72,7%). A análise completa está no **[relatório do treino v2](docs/RELATORIO_TREINO_V2.md)**.

---

## 🛠️ Tecnologias Utilizadas

### Frontend
- **Framework**: Flutter
- **Linguagem**: Dart

### Backend / IA
- **Linguagem**: Python
- **API**: FastAPI
- **Deep Learning**: PyTorch
- **Arquitetura de classificação**: ConvNeXt-Tiny (*transfer learning* + *fine-tuning*)
- **Arquitetura de detecção**: YOLO (versão inicial)
- **Datasets**: SnakeCLEF, iNaturalist

### Infraestrutura
- **Banco de dados / armazenamento**: Supabase
- **Geolocalização**: Google Maps Platform

---

## 👥 Equipe e Orientação

- **Equipe:** Douglas Portatil da Silva, João Pedro Bluhu Salgueiro dos Santos, Thiago Augusto da Costa Soto e Victor Pazo Molina da Silva
- **Orientador:** Isaac Jesus da Silva — Visão Computacional e Deep Learning
- **Coorientador:** Dr. Sávio Stefanini Sant Anna — pesquisador do Instituto Butantan (Herpetologia), que também apoiou a validação da relevância prática dos resultados

---

## 📄 Artigo Científico

O artigo completo submetido ao CONIC-SEMESP está disponível no repositório.

---

<br>

# 🐍 OphidIA

> **A photo can save your life in a snakebite accident.**

Repository for the development of **OphidIA**, the capstone project (undergraduate thesis) of the Computer Science degree at IMT – Instituto Mauá de Tecnologia: a **cross-platform mobile app** that uses **Computer Vision** and **Deep Learning** to identify Brazilian snake species from photos, providing quick and educational information for the population — especially in rural areas — and supporting the first actions in the event of a snakebite.

The project was presented at IMT's **EUREKA** fair and submitted to **CONIC-SEMESP** (National Congress of Scientific Initiation), in the "Work in Progress" category, and presented at the **XXV Annual Scientific Meeting (RCA)** of **Instituto Butantan**, themed "Ciênc-IA com Inteligênc-IA: Desafios e Perspectivas" (Science with Intelligence: Challenges and Perspectives).

> ⚠️ **Notice:** OphidIA is an educational support tool. It does not replace medical evaluation: in case of a snakebite, seek medical care immediately.

> 📲 **Try it on Android:** download the APK from the **[Releases](../../releases)** tab.
> ⚙️ **[How to run the project on another machine — SETUP.md](SETUP.md)**

---

## 📱 App Screens

<table>
  <tr>
    <td align="center" valign="top"><img src="docs/screenshots/login.png" width="170"><br><sub>Login and guest mode</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/home.png" width="170"><br><sub>Home and sightings map</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/resultado.png" width="170"><br><sub>Identified snake</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/historico.png" width="170"><br><sub>History</sub></td>
  </tr>
  <tr>
    <td align="center" valign="top"><img src="docs/screenshots/catalogo.png" width="170"><br><sub>Species catalog</sub></td>
    <td align="center" valign="top"><img src="docs/screenshots/configuracoes.png" width="170"><br><sub>Settings</sub></td>
  </tr>
</table>

---

## 🎯 Objective

Develop a mobile application capable of identifying and classifying Brazilian snake species through deep neural networks (Deep Learning) with image analysis, providing information to help the population recognize species in cases of snakebite accidents.

### Specific Objectives
- Acquisition, selection, organization, and preparation of Brazilian snake images from public databases, structuring a dataset suitable for training;
- Development of a classification model based on the **ConvNeXt-Tiny** architecture, using transfer learning, able to identify **246 species** from photos submitted by the user;
- Implementation of a cross-platform application that allows users to capture and upload images and receive information about the identified species;
- Evaluation of model performance using metrics such as accuracy, top-3, F1 and confidence calibration, to assess its reliability and robustness;
- Development of a detection model using the **YOLO** architecture, to locate the animal in the image prior to classification (initial version implemented, with refinement planned as a future evolution of the project).

---

## ⚙️ Features

- **Image identification**: classification of Brazilian snake species via camera capture or gallery upload;
- **Species profile**: common and scientific name, risk level (high, medium or low), whether it is venomous, family, genus, dentition type with illustration and description, with a notice that the app can make mistakes and that, when in doubt, a specialist should be consulted;
- **Nearby sightings map** on the home screen, with the number of records within 5 km in the last 30 days, risk-level markers and Google Maps Platform integration;
- **Nearby snake alerts**: a notice when someone registers a snake less than 10 km away, configurable by the user;
- **History** of identifications, with the full profile, zoomable photos (with the option to save to the gallery) and deletion by swiping the item;
- **Save the identification** to the history or the map, or save the photo to the gallery;
- **Species catalog** with the 246 recognized species and search by scientific name or genus;
- **SoroJá**: direct access from the app to SoroJá, an external website (not developed by this project) that shows where antivenom application points are located in Brazil and worldwide;
- **Sign-up, login and password reset**, plus a **guest mode** (nothing is saved without an account, meant for emergencies);
- **Usage tutorial**, which can be shown again in the settings;
- **Settings**: proximity alerts, optional display of the AI confidence and automatic camera flash.

---

## 🧠 Methodology (summary)

The classifier uses the **ConvNeXt-Tiny** architecture, pretrained on ImageNet, with transfer learning and fine-tuning through gradual unfreezing, on a custom dataset built from the public **SnakeCLEF** and **iNaturalist** databases.

**Dataset:** 78,139 images (54,697 for training, 11,721 for validation and 11,721 for testing), covering **246 species** with at least 30 images each. That is about 61% of the ~405 snake species described in Brazil. The raw dataset covers 97% of them, and the reduction comes from photo availability, not from a scope restriction.

**Training (v2):** 384 px images, 66 epochs (6 + 10 + 50), AdamW with OneCycleLR, cross-entropy with label smoothing of 0.1, data augmentation (RandomResizedCrop, TrivialAugmentWide, RandomErasing, MixUp/CutMix) and weighted sampling (*WeightedRandomSampler*) to mitigate class imbalance.

### Test set results

| Metric | v1 (288 px, 40 epochs) | v2 (384 px, 66 epochs) |
|---|:---:|:---:|
| Accuracy | 70.74% | **76.82%** |
| Top-3 | 85.83% | **89.95%** |
| F1-macro | 67.68% | **73.25%** |

On v2, top-5 accuracy is 93.04%. The margin of error of the overall accuracy is about ±0.8 percentage points (95% confidence).

**Calibration:** average confidence is 74.4% when the model is right and 37.0% when it is wrong. Above 80% confidence, the model is right 98.1% of the time, covering 42% of the photos, which supports an interface with a single answer in those cases, three suggestions in the intermediate range and a low-confidence warning for the rest.

**Limitations:** species with few images and visually similar species have lower performance, and there are risky confusions between venomous and non-venomous species (across the 48 venomous species, average accuracy is 72.7%). The full analysis is in the **[v2 training report](docs/RELATORIO_TREINO_V2.md)**.

---

## 🛠️ Technologies Used

### Frontend
- **Framework**: Flutter
- **Language**: Dart

### Backend / AI
- **Language**: Python
- **API**: FastAPI
- **Deep Learning**: PyTorch
- **Classification architecture**: ConvNeXt-Tiny (transfer learning + fine-tuning)
- **Detection architecture**: YOLO (initial version)
- **Datasets**: SnakeCLEF, iNaturalist

### Infrastructure
- **Database / storage**: Supabase
- **Geolocation**: Google Maps Platform

---

## 👥 Team and Advisors

- **Team:** Douglas Portatil da Silva, João Pedro Bluhu Salgueiro dos Santos, Thiago Augusto da Costa Soto and Victor Pazo Molina da Silva
- **Advisor:** Isaac Jesus da Silva — Computer Vision and Deep Learning
- **Co-advisor:** Dr. Sávio Stefanini Sant Anna — researcher at Instituto Butantan (Herpetology), who also supported the validation of the practical relevance of the results

---

## 📄 Scientific Paper

The full paper submitted to CONIC-SEMESP is available in this repository.
