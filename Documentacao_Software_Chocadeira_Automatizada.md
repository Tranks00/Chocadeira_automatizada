<div align="center">

**UNIVERSIDADE FEDERAL DO SUL E SUDESTE DO PARÁ — UNIFESSPA**
**FACULDADE DE ENGENHARIA DA COMPUTAÇÃO — FEC**
Disciplina: Programação para Redes Móveis

<br>

# DOCUMENTAÇÃO DE SOFTWARE

## CHOCADEIRA AUTOMATIZADA

*Aplicativo móvel para monitoramento remoto, em tempo real, de uma chocadeira IoT baseada em ESP32 e Firebase*

<br>

**Autor:**
Frank Fábio Santos da Silva

**Docente:** Prof. [ Nome do professor ]

Marabá — Outubro / 2026

</div>

---

## Ficha Técnica do Documento

| Campo | Conteúdo |
|---|---|
| Nome do sistema | Chocadeira Automatizada |
| Plataforma-alvo | Android (Flutter, multiplataforma) |
| Tecnologia principal | Flutter / Dart 3.11 + Firebase Realtime Database + ESP32 (C++/Arduino) |
| Identificador do pacote | `br.edu.unifesspa.chocadeira_app` |
| Repositório do código | [ Link do GitHub/GitLab ] |
| Versão do aplicativo | 1.0.0+1 |
| Versão deste documento | 1.0 |
| Data da última atualização | 26/10/2026 |

### Controle de Versões

| Versão | Data | Autor | Descrição das alterações |
|---|---|---|---|
| 1.0 | 26/10/2026 | Frank Fábio Santos da Silva | Versão inicial do documento. |
| | | | |

---

## Sumário

1. [Introdução](#1-introdução)
2. [Visão Geral do Sistema](#2-visão-geral-do-sistema)
3. [Requisitos do Sistema](#3-requisitos-do-sistema)
4. [Arquitetura do Sistema](#4-arquitetura-do-sistema)
5. [Modelagem do Sistema](#5-modelagem-do-sistema)
6. [Projeto de Interface (UI/UX)](#6-projeto-de-interface-uiux)
7. [Aspectos de Redes Móveis](#7-aspectos-de-redes-móveis)
8. [Implementação](#8-implementação)
9. [Testes](#9-testes)
10. [Implantação e Distribuição](#10-implantação-e-distribuição)
11. [Manual do Usuário](#11-manual-do-usuário)
12. [Conclusão e Trabalhos Futuros](#12-conclusão-e-trabalhos-futuros)
- [Referências](#referências)
- [Apêndices](#apêndices)

> [!TIP]
> Os diagramas deste documento foram escritos em **Mermaid**. Para visualizá-los no VS Code / Antigravity, abra a pré-visualização do Markdown com **`Ctrl + Shift + V`** (ou **`Ctrl + K`, `V`** para abrir lado a lado).

---

## 1. Introdução

### 1.1. Contexto e Motivação

A avicultura de pequeno porte e a criação familiar de aves dependem, em grande parte, da incubação artificial de ovos. Chocadeiras comerciais com controle preciso de temperatura, umidade e viragem automática têm custo elevado para o pequeno produtor, enquanto modelos caseiros exigem acompanhamento manual constante durante os **23 dias** de ciclo adotados neste projeto.

A popularização de microcontroladores de baixo custo com Wi-Fi integrado (ESP32) e de serviços de nuvem gratuitos (Firebase) permite construir uma chocadeira automatizada e conectada. Falta, porém, uma interface móvel que permita ao criador **acompanhar o processo de qualquer lugar**, sem precisar estar fisicamente ao lado do equipamento. Este aplicativo nasce dessa necessidade e integra o Projeto Final de Curso (PFC 2) do autor.

### 1.2. Problema

O criador não consegue saber, à distância, se a temperatura e a umidade da chocadeira estão dentro da faixa ideal, se as lâmpadas de aquecimento e o motor de viragem estão funcionando, nem visualizar os ovos. Falhas de energia, superaquecimento ou falta de água na bandeja de umidade só são percebidas quando o criador está presente — muitas vezes tarde demais para salvar a ninhada.

### 1.3. Objetivos

#### 1.3.1. Objetivo Geral

Desenvolver um aplicativo móvel que permita monitorar remotamente, em tempo real, o estado de uma chocadeira automatizada baseada em ESP32, exibindo telemetria, estado dos atuadores, histórico gráfico e imagens dos ovos.

#### 1.3.2. Objetivos Específicos

- Exibir em tempo real a temperatura e a umidade medidas pelo sensor DHT22.
- Mostrar o estado dos quatro atuadores (lâmpada 1, lâmpada 2, ventilador e motor de rolagem), o número de rolagens do dia e o horário da próxima rolagem.
- Contabilizar o dia de incubação (ciclos completos de 24 h, limitado ao dia 23) e a data prevista de término.
- Apresentar gráficos históricos de 24 h, 7 dias e 23 dias, além do histórico de ninhadas anteriores, com cache local para uso em redes móveis.
- Solicitar fotos ao ESP32-CAM com trava de segurança térmica e organizar o histórico de imagens por ninhada.

### 1.4. Público-Alvo

Pequenos produtores rurais, criadores domésticos de aves e estudantes/pesquisadores da área de IoT. O uso típico ocorre **fora de casa**, em smartphones Android com conexão móvel (3G/4G) nem sempre estável, e em consultas rápidas ao longo do dia.

### 1.5. Escopo

#### Dentro do escopo

- Monitoramento em tempo real de temperatura, umidade e atuadores.
- Indicação de ESP32 online/offline.
- Contador de dias de incubação e previsão de término (23 dias).
- Gráficos históricos com cache local em SQLite.
- Histórico de ninhadas anteriores (gráficos e fotos).
- Solicitação de foto ao ESP32-CAM, visualização e exclusão de fotos.
- Configuração da data/hora de início da incubação e arquivamento automático do ciclo anterior.

#### Fora do escopo

- Controle manual dos atuadores pelo aplicativo (o controle é autônomo no ESP32).
- Sistema de notificações push (implementado, mas **desativado** nesta versão).
- Autenticação de múltiplos usuários e gerenciamento de várias chocadeiras.
- Publicação na Google Play Store.
- Versão para iOS (o código é multiplataforma, mas não foi compilado/testado em iOS).

### 1.6. Glossário

| Termo / Sigla | Definição |
|---|---|
| API | *Application Programming Interface* — interface de comunicação entre sistemas. |
| BLoC | *Business Logic Component* — padrão de gerenciamento de estado baseado em eventos e *streams*. |
| DHT22 | Sensor digital de temperatura e umidade relativa. |
| ESP32 | Microcontrolador da Espressif com Wi-Fi e Bluetooth integrados. |
| ESP32-CAM | Módulo ESP32 com câmera (OV3660 neste projeto). |
| Firebase RTDB | *Realtime Database* — banco NoSQL em nuvem do Google, estruturado em árvore JSON. |
| Histerese | Faixa entre os limiares de ligar (37,5 °C) e desligar (37,8 °C) que evita chaveamentos rápidos do relé. |
| Ninhada / Ciclo | Lote de ovos incubados em um mesmo período de 23 dias. |
| NTP | *Network Time Protocol* — protocolo de sincronização de relógio. |
| REST | Estilo arquitetural de APIs baseado em recursos e métodos HTTP. |
| Rolagem / Viragem | Giro periódico dos ovos pelo motor, necessário para o desenvolvimento do embrião. |
| SQLite | Banco de dados relacional embarcado, usado como cache local. |
| Telemetria | Leituras periódicas de sensores enviadas para a nuvem. |
| TLS | *Transport Layer Security* — protocolo de criptografia usado no HTTPS. |
| Downsampling | Redução de resolução de uma série temporal (aqui: média por hora). |

---

## 2. Visão Geral do Sistema

### 2.1. Descrição Geral

O sistema é composto por três partes: o **hardware** (ESP32 principal com sensor DHT22 e quatro relés, e ESP32-CAM), a **nuvem** (Firebase Realtime Database e Google Apps Script/Google Drive) e o **aplicativo móvel** Chocadeira Automatizada.

Ao abrir o aplicativo, o usuário vê o **Painel**, com o dia de incubação, uma barra de progresso do ciclo, os valores atuais de temperatura e umidade (com indicação de faixa ideal), o estado de cada atuador, a contagem de rolagens do dia, o horário da próxima rolagem, a última foto e o status de conexão do ESP32.

Na aba **Gráficos**, escolhe o período (24 h, 7 dias ou 23 dias) e visualiza as curvas de temperatura e umidade com a faixa ideal destacada; abaixo, pode expandir o histórico de cada ninhada anterior. Na aba **Câmera**, solicita uma nova foto — permitida somente com as lâmpadas acesas e temperatura abaixo de 37,8 °C — e navega pelo histórico de fotos agrupado por ninhada. Na aba **Configurações**, define a data e a hora de início da incubação e consulta a data prevista de término.

### 2.2. Principais Funcionalidades

- Visualizar temperatura e umidade em tempo real.
- Visualizar o estado das lâmpadas, ventilador e motor de rolagem.
- Acompanhar o dia de incubação e o progresso do ciclo de 23 dias.
- Consultar o número de rolagens do dia e o horário da próxima rolagem.
- Consultar gráficos históricos (24 h / 7 dias / 23 dias).
- Consultar gráficos e fotos de ninhadas anteriores.
- Solicitar foto ao ESP32-CAM (com trava de segurança).
- Visualizar, ampliar e excluir fotos.
- Configurar data/hora de início da incubação e ver a previsão de término.
- Detectar se o ESP32 está online ou offline.

### 2.3. Perfis de Usuário

| Perfil | Descrição | Permissões principais |
|---|---|---|
| Criador (usuário único) | Proprietário da chocadeira que acompanha a incubação pelo celular. | Visualizar todos os dados, solicitar e excluir fotos, alterar a data de início do ciclo. |
| ESP32 Principal (ator de sistema) | Dispositivo que lê sensores e controla os relés. | Escrever telemetria e status; ler configurações. |
| ESP32-CAM (ator de sistema) | Dispositivo que captura as imagens. | Ler pedidos de foto, enviar imagens ao Apps Script, atualizar status da câmera. |

### 2.4. Restrições e Suposições

- **Restrição:** Android com SDK mínimo definido pelo Flutter (≥ 21, exigido pelo Firebase).
- **Restrição:** o ESP32 precisa de Wi-Fi 2,4 GHz com acesso à internet e às portas 443 (HTTPS) e 123/UDP (NTP).
- **Restrição:** o firmware do ESP32 não pode ser regravado durante uma ninhada ativa, pois o reinício interromperia o controle térmico.
- **Restrição:** o ESP32 publica o status a cada 30 s, o que limita a latência mínima percebida no aplicativo.
- **Suposição:** o usuário possui conexão ao menos intermitente; os gráficos já baixados continuam disponíveis via cache.
- **Suposição:** existe um único criador e uma única chocadeira por instância do Firebase.

---

## 3. Requisitos do Sistema

### 3.1. Requisitos Funcionais (RF)

| ID | Requisito funcional | Prioridade |
|---|---|---|
| RF01 | O sistema deve exibir a temperatura e a umidade atuais da chocadeira em tempo real. | Alta |
| RF02 | O sistema deve exibir o estado (ligado/desligado) das lâmpadas 1 e 2, do ventilador e do motor. | Alta |
| RF03 | O sistema deve indicar se o ESP32 está online (visto nos últimos 3 minutos) ou offline. | Alta |
| RF04 | O sistema deve calcular o dia de incubação em ciclos completos de 24 h a partir da data/hora de início, travando no dia 23. | Alta |
| RF05 | O sistema deve exibir o número de rolagens realizadas no dia e o horário da próxima rolagem (última + 8 h), indicando quando o motor estiver acionado. | Média |
| RF06 | O sistema deve indicar a rolagem como desativada a partir do dia 19. | Média |
| RF07 | O sistema deve exibir gráficos de temperatura e umidade para os períodos de 24 h, 7 dias e 23 dias, com a faixa ideal destacada. | Alta |
| RF08 | O sistema deve exibir o histórico de ninhadas anteriores, cada uma com duração de exatamente 23 dias, carregando os gráficos sob demanda. | Média |
| RF09 | O sistema deve permitir solicitar uma foto ao ESP32-CAM somente se ao menos uma lâmpada estiver acesa e a temperatura for inferior a 37,8 °C. | Alta |
| RF10 | O sistema deve exibir a última foto e o histórico de fotos agrupado por ninhada. | Média |
| RF11 | O sistema deve permitir excluir uma foto do histórico. | Baixa |
| RF12 | O sistema deve permitir configurar a data e a hora de início da incubação. | Alta |
| RF13 | O sistema deve exibir a data prevista de término da incubação (início + 23 dias). | Média |
| RF14 | O sistema deve arquivar automaticamente a data do ciclo anterior ao salvar uma nova data de início. | Média |
| RF15 | O sistema deve permitir atualizar os gráficos manualmente (“puxar para atualizar”), limpando o cache local. | Baixa |

### 3.2. Requisitos Não Funcionais (RNF)

| ID | Requisito não funcional | Categoria |
|---|---|---|
| RNF01 | Os gráficos de 24 h/7 dias devem ser exibidos em até ~2 s em rede 4G após o primeiro carregamento. | Desempenho |
| RNF02 | Toda comunicação com a nuvem (app e ESP32) deve usar HTTPS/TLS na porta 443. | Segurança |
| RNF03 | O app deve funcionar em modo degradado sem conexão, exibindo os gráficos já armazenados no cache local. | Disponibilidade |
| RNF04 | O volume de dados baixados deve ser reduzido por *downsampling* (1 ponto/hora) e por download incremental apenas dos intervalos faltantes. | Consumo de dados |
| RNF05 | A interface deve usar tema escuro, alto contraste e navegação por barra inferior com no máximo 4 abas. | Usabilidade |
| RNF06 | O app não deve travar a interface durante downloads (operações assíncronas com *timeouts* de 10–12 s). | Desempenho |
| RNF07 | Escritas concorrentes no SQLite devem ser serializadas para evitar *locks*. | Confiabilidade |
| RNF08 | A captura de fotos deve respeitar a trava térmica (≥ 37,8 °C bloqueia). | Segurança operacional |

### 3.3. Histórias de Usuário

- Como **criador**, quero ver a temperatura e a umidade da chocadeira pelo celular, para que eu saiba se os ovos estão seguros mesmo estando fora de casa.
- Como **criador**, quero saber quantas rolagens foram feitas hoje e quando será a próxima, para que eu confie que os ovos estão sendo virados.
- Como **criador**, quero ver os gráficos dos últimos dias, para que eu identifique quedas de energia ou variações de temperatura.
- Como **criador**, quero comparar com ninhadas anteriores, para que eu avalie se o ciclo atual está se comportando como os anteriores.
- Como **criador**, quero tirar uma foto dos ovos à distância, para que eu acompanhe visualmente a eclosão.
- Como **criador**, quero saber a data prevista de término, para que eu me programe para o nascimento dos pintinhos.

---

## 4. Arquitetura do Sistema

### 4.1. Visão Arquitetural

O sistema segue uma arquitetura **IoT em três camadas** (dispositivo → nuvem → aplicação). Não há servidor próprio: o **Firebase Realtime Database** atua como *back-end as a service*, e o **Google Apps Script** funciona como uma função *serverless* que recebe as imagens e as armazena no Google Drive.

```mermaid
flowchart LR
    subgraph HW["Camada de Dispositivos"]
        DHT["Sensor DHT22"]
        ESP["ESP32 Principal"]
        REL["Módulo Relé 4 canais<br/>Lâmpadas, Ventilador, Motor"]
        CAM["ESP32-CAM<br/>OV3660"]
        DHT --> ESP
        ESP --> REL
    end

    subgraph CLOUD["Camada de Nuvem - Google"]
        RTDB[("Firebase<br/>Realtime Database")]
        GAS["Google Apps Script<br/>doPost"]
        DRIVE[("Google Drive<br/>Fotos JPEG")]
        GAS --> DRIVE
        GAS -- "PUT REST" --> RTDB
    end

    subgraph APP["Camada de Aplicação"]
        FL["App Chocadeira Automatizada<br/>Flutter"]
        SQL[("SQLite local<br/>cache de gráficos")]
        FL <--> SQL
    end

    ESP -- "HTTPS - status e telemetria a cada 30 s" --> RTDB
    RTDB -- "config/incubation_start_date" --> ESP
    CAM -- "polling request_photo - 1 s" --> RTDB
    CAM -- "HTTPS POST imagem Base64" --> GAS
    FL <-- "SDK Firebase - streams em tempo real" --> RTDB
    FL -- "REST GET - histórico de telemetria" --> RTDB
    FL -- "HTTPS GET thumbnail" --> DRIVE
```

**Fluxo de dados:**

1. O **ESP32 Principal** lê o DHT22, executa o controle térmico com histerese, o ciclo do ventilador e a rolagem, e publica `status` e `telemetry/<epoch>` no Firebase a cada 30 s. Lê a data de início em `config` a cada 10 min.
2. O **aplicativo** assina os nós `status` e `camera` por *streams* do SDK (tempo real) e baixa o histórico de `telemetry` via **REST**, armazenando-o em SQLite.
3. Ao solicitar foto, o app grava `camera/request_photo = true`. O **ESP32-CAM** detecta o pedido, captura a imagem e a envia ao **Apps Script**, que salva no **Drive** e grava a URL em `camera` e `photos` no Firebase. O app recebe a URL pelo *stream* e exibe a imagem.

### 4.2. Padrão Arquitetural do App

O aplicativo adota uma **arquitetura em camadas organizada por funcionalidade (*feature-first*)**, inspirada em *Clean Architecture*, com gerenciamento de estado pelo padrão **BLoC**:

- **Apresentação** (`features/*/presentation`): páginas e *widgets* sem regra de negócio.
- **Lógica de estado** (`features/*/bloc`): `DashboardBloc` e `ChartsBloc` recebem eventos, consomem os serviços e emitem estados imutáveis (`Equatable`).
- **Serviços/Dados** (`core/services`): `FirebaseService` (nuvem) e `LocalDatabaseService` (SQLite), implementados como *singletons*.
- **Modelos** (`shared/models`): entidades imutáveis com conversão `fromMap`/`toMap`.

**Justificativa:** o BLoC encaixa-se naturalmente nos *streams* do Firebase, isola a UI das fontes de dados, facilita testes e evita reconstruções desnecessárias da interface. A organização por funcionalidade mantém cada aba independente e facilita a manutenção por um único desenvolvedor.

### 4.3. Pilha Tecnológica (Tech Stack)

| Camada | Tecnologia / Ferramenta | Justificativa |
|---|---|---|
| Front-end (app) | Flutter 3 / Dart 3.11 | Código único multiplataforma, alto desempenho de renderização e ecossistema maduro para Firebase e gráficos. |
| Estado | flutter_bloc + equatable | Fluxo unidirecional, integração natural com *streams*. |
| Navegação | go_router (ShellRoute) | Rotas declarativas com barra de navegação persistente. |
| Back-end / API | Firebase Realtime Database (SDK + REST) | Sincronização em tempo real sem servidor próprio; plano gratuito suficiente. |
| Serviço de imagens | Google Apps Script + Google Drive | Armazenamento gratuito de imagens sem necessidade de Firebase Storage pago. |
| Banco de dados local | SQLite (sqflite) | Cache persistente e consultas por intervalo de tempo. |
| Firmware | C++/Arduino no ESP32 (FirebaseESP32, DHT, Preferences) | Baixo custo, Wi-Fi nativo e TLS por hardware (mbedTLS). |
| Serviços externos | NTP (pool.ntp.org, time.google.com) | Timestamps corretos na telemetria e cálculo do dia de incubação no ESP32. |

### 4.4. Componentes Principais

- **`main.dart` / `app.dart`** — inicializa o Firebase, cria os BLoCs globais e aplica o tema.
- **`routes.dart`** — define as rotas `/dashboard`, `/charts`, `/camera`, `/settings` dentro do `MainScaffold`.
- **`FirebaseService`** — fachada única para a nuvem: *streams* de telemetria, atuadores e câmera; download REST do histórico; pedido/exclusão de fotos; leitura e gravação de configurações e histórico de ciclos; cálculo do dia de incubação.
- **`LocalDatabaseService`** — cache SQLite com tabelas `telemetry` e `synced_ranges`, cálculo de intervalos faltantes e fila de escrita serializada.
- **`DashboardBloc`** — combina os *streams* em um único estado do painel e reavalia periodicamente o status online.
- **`ChartsBloc`** — carrega o período selecionado a partir do cache e sincroniza o que falta.
- **`DayCounter`, `ClimateCard`, `ActuatorStatus`** — *widgets* do painel.
- **`ChartsPage` / `_NinhadaHistoryBlock`** — gráficos (fl_chart) e acordeões de ninhadas anteriores carregados sob demanda.
- **`CameraPage`** — trava de segurança, solicitação de foto e galeria por ninhada.
- **`SettingsPage`** — data/hora de início e previsão de término.

---

## 5. Modelagem do Sistema

### 5.1. Diagrama de Casos de Uso

```mermaid
flowchart LR
    U(["👤 Criador"])
    E(["🔌 ESP32 Principal"])
    C(["📷 ESP32-CAM"])

    subgraph S["Sistema Chocadeira Automatizada"]
        UC1(["Monitorar temperatura e umidade"])
        UC2(["Visualizar estado dos atuadores"])
        UC3(["Acompanhar dia de incubação"])
        UC4(["Consultar rolagens e próxima rolagem"])
        UC5(["Consultar gráficos históricos"])
        UC6(["Consultar ninhadas anteriores"])
        UC7(["Solicitar foto"])
        UC8(["Verificar trava de segurança"])
        UC9(["Visualizar / excluir fotos"])
        UC10(["Configurar início da incubação"])
        UC11(["Arquivar ciclo anterior"])
        UC12(["Publicar telemetria e status"])
        UC13(["Capturar e enviar foto"])
    end

    U --- UC1 & UC2 & UC3 & UC4 & UC5 & UC6 & UC7 & UC9 & UC10
    UC7 -. "include" .-> UC8
    UC10 -. "include" .-> UC11
    E --- UC12
    C --- UC13
    UC7 -. "dispara" .-> UC13
```

**Explicação do diagrama:** o **Criador** é o único ator humano e interage com todas as funcionalidades de consulta e configuração. “Solicitar foto” *inclui* obrigatoriamente a verificação da trava de segurança (lâmpadas acesas e temperatura < 37,8 °C) e dispara o caso “Capturar e enviar foto”, executado pelo ator de sistema **ESP32-CAM**. “Configurar início da incubação” inclui o arquivamento automático da data anterior em `cycle_history`. O **ESP32 Principal** é o ator que alimenta os dados de monitoramento.

### 5.2. Diagrama de Classes

```mermaid
classDiagram
    direction LR

    class TelemetryModel {
        +double temperature
        +double humidity
        +DateTime timestamp
        +fromMap(map) TelemetryModel
        +toMap() Map
        +bool isTemperatureIdeal
        +bool isHumidityIdeal
    }

    class ActuatorModel {
        +bool lamp1On
        +bool lamp2On
        +bool fanOn
        +bool motorOn
        +int dailyRotationCount
        +int totalRotationCount
        +int lastRotationEpoch
        +int incubationDay
        +DateTime lastUpdate
        +bool isOnline
        +bool isRotationLocked
        +double cycleProgress
        +DateTime nextRotationAt
    }

    class PhotoModel {
        +String firebaseKey
        +String url
        +DateTime timestamp
        +int incubationDay
    }

    class CameraStateModel {
        +bool requestPhoto
        +String lastPhotoUrl
        +DateTime lastPhotoTimestamp
    }

    class FirebaseService {
        <<singleton>>
        +initialize()
        +Stream latestTelemetryStream
        +Stream actuatorStream
        +Stream cameraStream
        +Stream photoHistoryStream
        +getTelemetryHistory(period) List
        +getTelemetryForPeriod(start, end) List
        +requestPhoto() bool
        +deletePhoto(key)
        +getConfig() Map
        +saveConfig(config)
        +getCycleStartDates() List
        +calcIncubationDay(start)$ int
        -_downloadTelemetry(from, to) List
        -_fetchAndCacheTelemetry(start, end) List
        -_downsample(raw) List
    }

    class LocalDatabaseService {
        <<singleton>>
        +insertTelemetryBatch(list)
        +getTelemetryPeriod(start, end) List
        +getMissingRanges(start, end) List
        +addSyncedRange(start, end)
        +clearCache()
        -_synchronizedWrite(action)
    }

    class SyncedRange {
        +DateTime start
        +DateTime end
    }

    class DashboardBloc {
        +on DashboardStarted
        +on DashboardTelemetryUpdated
        +on DashboardActuatorUpdated
        +on DashboardCameraUpdated
        +on DashboardTick
    }

    class DashboardState {
        +DashboardStatus status
        +TelemetryModel telemetry
        +ActuatorModel actuator
        +CameraStateModel camera
    }

    class ChartsBloc {
        +on ChartsPeriodChanged
        +on ChartsRefreshRequested
    }

    class ChartsState {
        +ChartPeriod period
        +List~TelemetryModel~ data
        +int refreshCount
    }

    FirebaseService ..> TelemetryModel : cria
    FirebaseService ..> ActuatorModel : cria
    FirebaseService ..> PhotoModel : cria
    FirebaseService ..> CameraStateModel : cria
    FirebaseService --> LocalDatabaseService : usa cache
    LocalDatabaseService ..> SyncedRange
    DashboardBloc --> FirebaseService
    DashboardBloc --> DashboardState : emite
    DashboardState o-- TelemetryModel
    DashboardState o-- ActuatorModel
    DashboardState o-- CameraStateModel
    ChartsBloc --> FirebaseService
    ChartsBloc --> ChartsState : emite
    ChartsState o-- TelemetryModel
```

**Explicação do diagrama:** os modelos (`TelemetryModel`, `ActuatorModel`, `PhotoModel`, `CameraStateModel`) são imutáveis e derivam valores calculados, como `isOnline` (status recebido há menos de 180 s), `nextRotationAt` (última rolagem + 8 h) e `cycleProgress` (dia / 23). O `FirebaseService` é a única porta de entrada para a nuvem e delega o cache ao `LocalDatabaseService`. Os BLoCs consomem o serviço e emitem estados que a interface apenas desenha.

### 5.3. Modelo de Dados (ER / Esquema)

#### a) Firebase Realtime Database (NoSQL — árvore JSON)

```mermaid
flowchart TD
    R["/chocadeira"] --> CFG["config"]
    R --> ST["status"]
    R --> TL["telemetry"]
    R --> CM["camera"]
    R --> PH["photos"]

    CFG --> CFG1["incubation_start_date: string ISO"]
    CFG --> CFG2["rotation_interval_hours: int"]
    CFG --> CFG3["cycle_history/{pushId}: data YYYY-MM-DD"]

    ST --> ST1["temperature, humidity: double"]
    ST --> ST2["lamp1_on, lamp2_on, fan_on, motor_on: bool"]
    ST --> ST3["daily_rotation_count, total_rotation_count: int"]
    ST --> ST4["last_rotation_epoch: int s"]
    ST --> ST5["incubation_day: int"]
    ST --> ST6["last_update: string ISO UTC"]

    TL --> TL1["{epoch_s}"]
    TL1 --> TL2["temperature, humidity: double<br/>timestamp: double ms"]

    CM --> CM1["request_photo: bool"]
    CM --> CM2["status: string"]
    CM --> CM3["last_photo_url: string"]
    CM --> CM4["last_photo_timestamp: int ms"]
    CM --> CM5["last_seen: timestamp servidor"]

    PH --> PH1["{pushId}"]
    PH1 --> PH2["url: string<br/>timestamp: int ms<br/>incubation_day: int"]
```

A chave de cada leitura em `telemetry` é o **epoch Unix em segundos**, o que permite consultas por intervalo com `orderBy="$key"&startAt=...&endAt=...` sem índices adicionais.

#### b) Cache local SQLite (`chocadeira_cache.db`, versão 6)

```mermaid
erDiagram
    TELEMETRY {
        INTEGER timestamp PK "epoch ms, início da hora"
        REAL temperature "média da hora"
        REAL humidity "média da hora"
    }
    SYNCED_RANGES {
        INTEGER start_ms "início do intervalo baixado"
        INTEGER end_ms "fim do intervalo baixado"
    }
    SYNCED_RANGES ||--o{ TELEMETRY : "cobre o período de"
```

A tabela `synced_ranges` registra quais intervalos já foram baixados com sucesso, permitindo ao app calcular apenas as **lacunas** a buscar na nuvem.

### 5.4. Diagramas de Sequência

#### a) Carregamento de gráficos com cache incremental

```mermaid
sequenceDiagram
    autonumber
    actor U as Criador
    participant P as ChartsPage
    participant B as ChartsBloc
    participant F as FirebaseService
    participant L as SQLite
    participant R as Firebase REST

    U->>P: Seleciona período (ex.: 7 dias)
    P->>B: ChartsPeriodChanged(d7)
    B->>F: getTelemetryHistory(7 dias)
    F->>L: getMissingRanges(início, fim)
    L-->>F: lacunas não sincronizadas
    loop Para cada lacuna, em blocos de 1 dia
        F->>R: GET /telemetry.json?orderBy="$key"&startAt&endAt
        R-->>F: JSON com leituras brutas
        F->>F: _downsample() - média por hora
        F->>L: insertTelemetryBatch() + addSyncedRange()
    end
    F->>L: getTelemetryPeriod(início, fim)
    L-->>F: pontos horários
    F-->>B: List de TelemetryModel
    B-->>P: ChartsState(data)
    P-->>U: Gráficos de temperatura e umidade
```

#### b) Solicitação e entrega de foto

```mermaid
sequenceDiagram
    autonumber
    actor U as Criador
    participant A as App (CameraPage)
    participant DB as Firebase RTDB
    participant CAM as ESP32-CAM
    participant GAS as Apps Script
    participant DR as Google Drive

    U->>A: Toca em "Solicitar foto"
    A->>A: Verifica trava (lâmpada acesa e T < 37,8 °C)
    alt Trava ativa
        A-->>U: Botão bloqueado / aviso
    else Liberado
        A->>DB: SET camera/request_photo = true
        CAM->>DB: GET request_photo (polling 1 s)
        DB-->>CAM: true
        CAM->>DB: UPDATE request_photo=false, status="capturando"
        CAM->>CAM: Captura JPEG e libera sessão TLS do Firebase
        CAM->>GAS: HTTPS POST {"image": base64}
        GAS->>DR: createFile(blob JPEG)
        GAS->>DB: PUT last_photo_url / timestamp e push em photos
        GAS-->>CAM: HTTP 302/200
        CAM->>DB: SET camera/status = "ok"
        DB-->>A: Stream cameraStream (nova URL)
        A->>DR: GET thumbnail?id=...&sz=w1200
        A-->>U: Exibe nova foto
    end
```

### 5.5. Ciclo de Incubação (gráfico de fases)

O gráfico abaixo ilustra as regras de negócio aplicadas ao longo dos 23 dias (exemplo com início em 07/10/2026):

```mermaid
gantt
    title Fases do ciclo de incubação - 23 dias
    dateFormat  YYYY-MM-DD
    axisFormat  %d/%m
    section Rolagem
    Estabilização - sem rolagem (dias 0 e 1)   :done, r1, 2026-10-07, 2d
    Rolagem a cada 8 h (dias 2 a 18)           :active, r2, after r1, 17d
    Rolagem travada (dias 19 a 23)             :crit, r3, after r2, 4d
    section Temperatura
    Fase 1 - 37,5 a 37,8 °C (dias 0 a 17)      :t1, 2026-10-07, 18d
    Fase 2 - 37,3 a 37,5 °C (dias 18 a 23)     :t2, after t1, 5d
    section Marcos
    Término previsto (início + 23 dias)        :milestone, m1, 2026-10-30, 0d
```

### 5.6. Diagrama de Estados do Controle Térmico (firmware)

```mermaid
stateDiagram-v2
    [*] --> SemLeitura
    SemLeitura: Aguardando 1ª leitura válida<br/>lâmpadas DESLIGADAS
    SemLeitura --> Aquecendo: leitura OK e T < limiar inferior
    SemLeitura --> Resfriando: leitura OK e T > limiar superior
    Aquecendo: Lâmpadas LIGADAS
    Resfriando: Lâmpadas DESLIGADAS
    Aquecendo --> Resfriando: T > 37,8 °C (fase 1) ou 37,5 °C (fase 2)
    Resfriando --> Aquecendo: T < 37,5 °C (fase 1) ou 37,3 °C (fase 2)
    Aquecendo --> Emergencia: T >= 42 °C
    Resfriando --> Emergencia: T >= 42 °C
    Emergencia: Corte de emergência<br/>lâmpadas DESLIGADAS
    Emergencia --> Resfriando: T < 42 °C
```

> [!NOTE]
> Entre os dois limiares o estado atual é mantido (histerese). É esse ciclo — tipicamente de algumas dezenas de segundos — que define a janela em que a câmera tem iluminação e, portanto, a trava de segurança da foto.

---

## 6. Projeto de Interface (UI/UX)

### 6.1. Fluxo de Navegação

```mermaid
flowchart TD
    START(["Abrir app"]) --> INIT["Inicializa Firebase<br/>e BLoCs"]
    INIT --> DASH

    subgraph NAV["MainScaffold - barra de navegação inferior"]
        DASH["🏠 Painel<br/>/dashboard"]
        CHT["📈 Gráficos<br/>/charts"]
        CAMP["📷 Câmera<br/>/camera"]
        SET["⚙️ Configurações<br/>/settings"]
    end

    DASH <--> CHT
    CHT <--> CAMP
    CAMP <--> SET
    DASH -- "toque no card da foto" --> CAMP

    CHT --> PER["Seletor 24h / 7 dias / 23 dias"]
    CHT --> HIST["Acordeão Ninhada N<br/>carrega sob demanda"]
    CAMP --> REQ["Solicitar foto<br/>com trava"]
    CAMP --> DET["Diálogo de foto ampliada"]
    DET --> DEL["Confirmar exclusão"]
    SET --> PICK["Seletor de data e hora"]
    PICK --> SAVE["Salvar e arquivar ciclo anterior"]
```

### 6.2. Telas e Protótipos

> Insira as capturas de tela do aplicativo nas posições abaixo (por exemplo, `![Painel](imagens/painel.png)`).

| Tela | Descrição |
|---|---|
| **Painel** | Cabeçalho com nome e data; card do dia de incubação (“X de 23 dias”), badge de fase e “↺ N rolagens hoje”; barra de progresso; cards de temperatura e umidade com faixa ideal; grade dos 4 atuadores (ícone do ventilador/motor gira quando ligado; motor mostra “TRAVA” a partir do dia 19); card da próxima rolagem; última foto; status de conexão do ESP32. |
| **Gráficos** | Seletor de período; gráficos de linha de temperatura (36,5–39 °C) e umidade (40–80 %) com faixa ideal sombreada e valor mais recente; seção “Histórico de Ninhadas” com acordeões (início → início + 23 dias), sem valor numérico agregado para não distorcer a leitura por picos. |
| **Câmera** | Área da última foto com data/hora; botão de solicitação com estado bloqueado/liberado; card de trava de segurança com temperatura e estado das lâmpadas; galeria em grade agrupada por ninhada (toque amplia, toque longo exclui). |
| **Configurações** | Data/hora de início da incubação com seletor; card “Término da Incubação (23 dias)” com selo “Concluído” quando aplicável; texto explicativo das regras; botão Salvar. |

### 6.3. Decisões de Usabilidade

- **Tema escuro com cores semânticas:** reduz o brilho em consultas noturnas e usa cores consistentes (âmbar = aquecimento, ciano = ventilação/umidade, verde = rolagem/sucesso, vermelho = offline).
- **Barra de navegação inferior com 4 abas:** alcançável com o polegar no uso com uma mão.
- **Informação crítica no topo do Painel:** dia de incubação e clima ficam visíveis sem rolagem.
- **Feedback de estado de rede:** *shimmer*/indicadores de carregamento, botão “Tentar novamente” em falhas e indicador “ESP32 Conectado / Offline” com “Atualizado há X”.
- **Trava de segurança explícita:** o botão de foto mostra o motivo do bloqueio (“Lâmpadas apagadas” ou “Temp. ≥ 37,8 °C”), evitando ações sem efeito.
- **Carregamento sob demanda:** ninhadas anteriores ficam recolhidas e só baixam dados quando expandidas, economizando dados móveis.
- **Animações sutis:** ícones girando e barra de progresso animada comunicam atividade sem poluir a tela.

---

## 7. Aspectos de Redes Móveis

### 7.1. Comunicação Cliente-Servidor

O aplicativo usa **dois canais complementares** com o Firebase:

| Canal | Protocolo | Uso | Formato |
|---|---|---|---|
| SDK Firebase (tempo real) | WebSocket seguro sobre TLS (`wss://`, porta 443) | *Streams* de `status`, `camera`, `photos`; leitura/gravação de `config` | JSON |
| API REST do RTDB | HTTPS (`GET`, porta 443) | Download do histórico de `telemetry` por intervalo | JSON |

O canal em tempo real entrega atualizações por *push* assim que o ESP32 grava no banco, sem *polling* do app. O canal REST foi adotado para o histórico porque o SDK nativo, com o nó `telemetry` contendo cerca de **193 mil registros**, travava e expirava as consultas; via REST, um dia inteiro (~4.400 pontos) é obtido em aproximadamente **1 s**.

O **ESP32 Principal** comunica-se por HTTPS com a biblioteca FirebaseESP32 (TLS via mbedTLS). O **ESP32-CAM** usa FirebaseESP32 para o pedido de foto e um `WiFiClientSecure` dedicado para enviar a imagem ao Apps Script em `script.google.com:443`.

### 7.2. Endpoints / Serviços de Rede

Base: `***`

| Método | Endpoint | Descrição | Resposta |
|---|---|---|---|
| GET | `/telemetry.json?orderBy="$key"&startAt="<ini>"&endAt="<fim>"` | Histórico de leituras por intervalo (app, REST) | 200 / JSON |
| LISTEN | `/status` | Estado atual de sensores e atuadores (app, *stream*) | evento / JSON |
| LISTEN | `/camera` | URL e horário da última foto (app, *stream*) | evento / JSON |
| LISTEN | `/photos` | Histórico de fotos (app, *stream*) | evento / JSON |
| SET | `/camera/request_photo` | Solicita nova foto (app) | 200 |
| DELETE | `/photos/{pushId}` | Exclui foto (app) | 200 |
| GET / UPDATE | `/config` | Lê/salva data de início (app e ESP32) | 200 / JSON |
| PUSH | `/config/cycle_history` | Arquiva ciclo anterior (app) | 200 / JSON |
| PUT | `/telemetry/{epoch}` | Grava leitura (ESP32, a cada 30 s) | 200 / JSON |
| PUT | `/status` | Atualiza status (ESP32, a cada 30 s) | 200 / JSON |
| POST | `https://script.google.com/macros/s/{id}/exec` | Recebe `{"image": "<base64>"}` do ESP32-CAM, salva no Drive e grava a URL no Firebase | 302 / JSON |
| GET | `https://drive.google.com/thumbnail?id={id}&sz=w1200` | Imagem exibida no app | 200 / JPEG |

### 7.3. Gerenciamento de Conectividade

- **Timeouts explícitos:** conexão HTTP com 10 s e leitura com 12 s no app; *handshake* TLS de 15 s e conexão TCP de 10 s no ESP32-CAM.
- **Falhas não “envenenam” o cache:** um intervalo só é marcado em `synced_ranges` se o download trouxe dados; em caso de erro ele será tentado novamente na próxima abertura.
- **Novas tentativas no ESP32-CAM:** até 3 tentativas de conexão, com reconexão do Wi-Fi antes da última; *watchdog* de 60 s e reinício após 60 s sem Wi-Fi.
- **Reconexão automática:** `Firebase.reconnectWiFi(true)` no firmware; o SDK do app reconecta os *streams* sozinho.
- **Detecção de ESP32 offline independente do relógio do ESP:** o app considera o dispositivo ativo quando recebe uma alteração no nó `status`, mesmo que o NTP do ESP32 tenha falhado (`last_update` em 1970).
- **Recuperação de NTP no firmware:** nova tentativa de sincronização a cada 60 s enquanto a hora for inválida.
- **Interface tolerante a falhas:** mensagens de erro com botão “Tentar novamente” e modo *mock* quando o Firebase não está disponível.

### 7.4. Modo Offline e Sincronização

O app mantém um **cache local SQLite** dos gráficos:

1. Para um período solicitado, calcula as **lacunas** comparando com `synced_ranges`.
2. Baixa apenas as lacunas, em **blocos de 1 dia**, reduz a 1 ponto/hora e grava no SQLite.
3. Responde **sempre a partir do cache**, de modo que, sem rede, os dados já baixados continuam visíveis.
4. A hora corrente nunca é marcada como sincronizada, garantindo que novos pontos sejam buscados depois.

Não há conflitos de escrita, pois a telemetria é **somente leitura** para o app (o único escritor é o ESP32). O “puxar para atualizar” apaga o cache e força um novo download completo. Os dados em tempo real (painel) dependem de conexão; sem ela, o painel exibe o último valor recebido e o indicador fica “Offline”.

### 7.5. Segurança na Comunicação

- **Criptografia em trânsito:** 100 % do tráfego (app ↔ Firebase, ESP32 ↔ Firebase, ESP32-CAM ↔ Apps Script, app ↔ Drive) usa **HTTPS/TLS na porta 443**; o Firebase rejeita HTTP puro.
- **Autenticação dos dispositivos:** os ESP32 e o Apps Script usam o *database secret* (token legado) do Firebase.
- **Trava de segurança operacional:** a foto só é solicitada com lâmpadas acesas e temperatura < 37,8 °C, verificada na interface, no serviço e também no firmware do ESP32 principal.
- **Imagens:** compartilhadas no Drive com acesso “qualquer pessoa com o link — somente leitura”.

> [!WARNING]
> **Limitações conhecidas:** (1) o token legado está embutido no firmware e no Apps Script; (2) o ESP32-CAM usa `setInsecure()`, ou seja, criptografa o canal mas não valida o certificado do servidor; (3) as leituras REST do app dependem de regras do banco que permitem leitura sem autenticação de usuário. Essas melhorias estão listadas em Trabalhos Futuros.

### 7.6. Desempenho em Redes Móveis

| Estratégia | Efeito |
|---|---|
| *Downsampling* horário (média por hora) | De ~120 leituras/hora (a cada 30 s) para 1 ponto/hora — redução de ~99 % no volume armazenado e desenhado. |
| Download incremental por lacunas | Cada intervalo é baixado uma única vez; aberturas seguintes leem o SQLite. |
| Consultas por chave (`orderBy="$key"`) | O servidor filtra o intervalo; o app recebe só o necessário. |
| Blocos de 1 dia | Respostas pequenas (~1 s), menor pico de memória e progresso mesmo em redes lentas. |
| REST em vez do SDK para o histórico | Evita a sincronização completa do nó `telemetry` (~193 mil registros) e a persistência em disco do SDK (desativada). |
| Carregamento sob demanda das ninhadas | Nada é baixado até o usuário expandir a ninhada. |
| Miniaturas do Drive (`sz=w1200`) + `cached_network_image` | Imagens redimensionadas e reaproveitadas do cache. |

```mermaid
pie showData
    title Leituras por dia - bruto vs. após downsampling
    "Brutas (a cada 30 s)" : 2880
    "Após downsampling (1 por hora)" : 24
```

---

## 8. Implementação

### 8.1. Organização do Código

```text
chocadeira_app/lib/
├── main.dart                       # ponto de entrada, inicializa Firebase
├── app/
│   ├── app.dart                    # MaterialApp, tema, BlocProviders
│   └── routes.dart                 # GoRouter + ShellRoute
├── core/
│   ├── constants/                  # cores, textos, chaves do Firebase
│   └── services/
│       ├── firebase_service.dart   # acesso à nuvem (SDK + REST)
│       └── local_database_service.dart  # cache SQLite
├── features/
│   ├── dashboard/  (bloc/ + presentation/ + widgets/)
│   ├── charts/     (bloc/ + presentation/)
│   ├── camera/     (presentation/)
│   ├── settings/   (presentation/)
│   └── alerts/     (presentation/ — desativado)
└── shared/
    ├── models/                     # Telemetry, Actuator, Photo, CameraState
    └── widgets/main_scaffold.dart  # barra de navegação inferior

firmware/
├── esp32_chocadeira_principal/     # controle térmico, ventilador, rolagem, telemetria
├── esp32_cam_chocadeira/           # captura e upload de fotos
└── google_apps_script/             # doPost: Drive + Firebase
```

**Convenções:** organização por funcionalidade; arquivos em `snake_case`; classes em `PascalCase`; *widgets* privados prefixados com `_`; textos e cores centralizados em `core/constants`.

Distribuição do código do aplicativo (linhas não vazias por módulo):

```mermaid
pie showData
    title Linhas de código por módulo - app Flutter
    "Painel (dashboard)" : 1152
    "Serviços e constantes (core)" : 1045
    "Gráficos (charts)" : 876
    "Câmera" : 721
    "Configurações" : 530
    "Modelos e widgets (shared)" : 427
    "Alertas (desativado)" : 249
    "App e rotas" : 139
```

### 8.2. Principais Bibliotecas e Dependências

| Biblioteca / Pacote | Função no projeto |
|---|---|
| `firebase_core`, `firebase_database` | Inicialização e acesso em tempo real ao Realtime Database. |
| `firebase_messaging`, `firebase_analytics` | Infraestrutura de push e métricas (push desativado nesta versão). |
| `flutter_bloc`, `equatable` | Gerenciamento de estado e comparação de estados imutáveis. |
| `go_router` | Navegação declarativa com ShellRoute. |
| `fl_chart` | Gráficos de linha de temperatura e umidade. |
| `sqflite`, `path_provider` | Banco SQLite local para cache. |
| `cached_network_image` | Exibição e cache das fotos do Drive. |
| `intl` | Formatação de datas/horas em pt-BR. |
| `google_fonts`, `shimmer`, `lottie`, `animations` | Tipografia, *skeletons* de carregamento e animações. |
| `connectivity_plus`, `shared_preferences` | Estado de conectividade e preferências locais. |
| `flutter_local_notifications` | Notificações locais (desativadas). |
| **Firmware:** `FirebaseESP32`, `DHT sensor library`, `ArduinoJson`, `Preferences`, `esp_camera` | Comunicação com o Firebase, leitura do DHT22, JSON, persistência em flash e câmera. |

### 8.3. Trechos de Código Relevantes

**a) Download REST do histórico por intervalo de chaves** (`firebase_service.dart`)

```dart
// Consulta apenas o intervalo [fromSec, toSec] pelas chaves (epoch em segundos),
// com timeouts curtos para não travar a interface em redes móveis.
final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
final url = '$_rtdbBaseUrl/telemetry.json'
    '?orderBy=%22\$key%22&startAt=%22$fromSec%22&endAt=%22$toSec%22';
final req  = await client.getUrl(Uri.parse(url));
final resp = await req.close().timeout(const Duration(seconds: 12));
if (resp.statusCode == 200) {
  final body = await resp.transform(utf8.decoder).join();
  // ... converte cada entrada em TelemetryModel, descartando leituras inválidas
}
```

**b) Sincronização incremental com cache e tratamento de falhas** (`firebase_service.dart`)

```dart
final gaps = await localDb.getMissingRanges(start, effectiveEnd);
for (final gap in gaps) {
  var chunkStart = _floorHour(gap.start);
  while (chunkStart.isBefore(gap.end)) {
    var chunkEnd = chunkStart.add(const Duration(days: 1)); // blocos de 1 dia
    if (chunkEnd.isAfter(gap.end)) chunkEnd = gap.end;

    final raw = await _downloadTelemetry(chunkStart, chunkEnd);
    if (raw.isNotEmpty) {                       // só marca como sincronizado
      await localDb.insertTelemetryBatch(_downsample(raw)); // se houve sucesso
      await localDb.addSyncedRange(chunkStart, syncEnd);
    }
    chunkStart = chunkEnd;
  }
}
return localDb.getTelemetryPeriod(start, effectiveEnd); // sempre lê do cache
```

**c) Regra de negócio do dia de incubação** (`firebase_service.dart`)

```dart
static const int totalIncubationDays = 23;

/// Só soma +1 dia após 24 h completas desde o início; trava no dia 23.
static int calcIncubationDay(DateTime start, [DateTime? now]) {
  final n = now ?? DateTime.now();
  if (n.isBefore(start)) return 0;
  final day = n.difference(start).inSeconds ~/ 86400;
  return day > totalIncubationDays ? totalIncubationDays : day;
}
```

**d) Trava de segurança da câmera** (`firebase_service.dart`)

```dart
Future<bool> requestPhoto() async {
  final lampsOn = _lastLamp1On || _lastLamp2On;
  final temp = _lastTemperature;
  if (!lampsOn || (temp != null && temp >= 37.8)) return false; // bloqueado
  await _db!.ref('${FirebaseKeys.camera}/request_photo').set(true);
  return true;
}
```

**e) Controle térmico com histerese em duas fases** (firmware ESP32)

```cpp
float setLigar    = (incubationDay >= 18) ? 37.3f : 37.5f;
float setDesligar = (incubationDay >= 18) ? 37.5f : 37.8f;

if (currentTemp >= MAX_SAFE_TEMP) { setLamp1(false); setLamp2(false); return; } // 42 °C
if (currentTemp < setLigar)         { setLamp1(true);  setLamp2(true);  }
else if (currentTemp > setDesligar) { setLamp1(false); setLamp2(false); }
// entre os limiares: mantém o estado atual (histerese)
```

### 8.4. Configuração do Ambiente

1. Instalar o **Flutter SDK** (Dart ≥ 3.11) e o **Android Studio** (Android SDK e um dispositivo/emulador).
2. Clonar o repositório e acessar `chocadeira_app/`.
3. Criar um projeto no **Firebase**, ativar o **Realtime Database** e baixar o `google-services.json` para `android/app/`.
4. Executar `flutter pub get`.
5. Executar `flutter run` (dispositivo conectado) ou `flutter build apk --debug`.
6. **Firmware:** na Arduino IDE, instalar o *core* ESP32 (≥ 2.0) e as bibliotecas FirebaseESP32, DHT sensor library e ArduinoJson; preencher `WIFI_SSID`, `WIFI_PASSWORD`, `FIREBASE_HOST` e `FIREBASE_AUTH`; gravar `esp32_chocadeira_principal.ino` no ESP32 e `esp32_cam_chocadeira.ino` no ESP32-CAM (placa AI-Thinker, PSRAM habilitada).
7. **Apps Script:** criar um script com `doPost`, definir `FOLDER_ID` (pasta do Drive), `FIREBASE_HOST` e `FIREBASE_AUTH`, publicar como *Web App* (acesso: qualquer pessoa) e copiar o caminho para `GOOGLE_SCRIPT_PATH` no firmware da câmera.

---

## 9. Testes

### 9.1. Estratégia de Testes

- **Análise estática:** `flutter analyze` a cada alteração (sem erros; apenas avisos informativos de depreciação de `withOpacity`).
- **Testes manuais em dispositivo real** Android, com o sistema operando em uma **ninhada real**, em Wi-Fi doméstico e em rede móvel (4G), inclusive fora de casa.
- **Testes de integração ponta a ponta:** ESP32 → Firebase → app; app → Firebase → ESP32-CAM → Apps Script → Drive → app.
- **Scripts de diagnóstico** (PowerShell e Dart) para medir o tempo de consulta REST ao nó `telemetry` e validar a ordenação das chaves.
- **Monitor Serial** do ESP32/ESP32-CAM para medir tempos de captura, *handshake* TLS e resposta do Apps Script.

### 9.2. Casos de Teste

| ID | Requisito | Cenário testado | Resultado esperado | Status |
|---|---|---|---|---|
| CT01 | RF01 | Abrir o Painel com o ESP32 enviando dados | Temperatura e umidade atualizadas a cada envio do ESP32 | OK |
| CT02 | RF02 | Lâmpadas ligam/desligam pela histerese | Cards dos atuadores refletem o estado ON/OFF | OK |
| CT03 | RF03 | Desligar o ESP32 por mais de 3 min | Indicador muda para “Offline” | OK |
| CT04 | RF04 | Início às 10:00; consultar às 09:59 e às 10:00 do dia seguinte | Dia 0 e depois dia 1; nunca acima de 23 | OK |
| CT05 | RF05 | Motor acionado durante a rolagem | Card mostra “Rolagem em andamento — Motor acionado agora!” | OK |
| CT06 | RF06 | Dia de incubação ≥ 19 | Motor exibe “TRAVA” e rolagem “desativada (Dia 19+)” | OK |
| CT07 | RF07, RNF01 | Abrir gráficos de 24 h e 7 dias em 4G | Gráficos exibidos em cerca de 1 s (≈ 4.400 pontos/dia baixados em ≈ 979 ms) | OK |
| CT08 | RF08 | Expandir “Ninhada 1” (início 13/08/2026) | Período 13/08 → 05/09/2026 (23 dias), sem valor numérico agregado | OK |
| CT09 | RF09, RNF08 | Tentar foto com lâmpadas apagadas ou T ≥ 37,8 °C | Botão bloqueado com o motivo exibido | OK |
| CT10 | RF09, RF10 | Solicitar foto com lâmpadas acesas e T < 37,8 °C | Foto aparece na tela e no histórico da ninhada atual | OK |
| CT11 | RF11 | Toque longo em uma foto e confirmar | Foto removida do histórico | OK |
| CT12 | RF12, RF13 | Alterar data/hora de início | Término exibido = início + 23 dias | OK |
| CT13 | RF14 | Salvar nova data de início | Data anterior incluída em `config/cycle_history` | OK |
| CT14 | RNF03 | Abrir gráficos já carregados em modo avião | Dados exibidos a partir do cache SQLite | OK |
| CT15 | RNF02 | Inspecionar endpoints usados | Todos em `https://` (porta 443) | OK |
| CT16 | RNF07 | Trocar rapidamente entre 24 h / 7 dias / 23 dias | Sem erro de *database locked* | OK |

> [!NOTE]
> Durante os testes foi identificado que, quando o ESP32 inicia sem sincronização NTP, o próprio firmware calcula o dia de incubação como 0 e bloqueia a rolagem por segurança. O aplicativo exibe corretamente o estado recebido; a correção está prevista para a próxima gravação do firmware (Seção 12.3).

---

## 10. Implantação e Distribuição

- **Aplicativo:** compilado com `flutter build apk --debug` e distribuído por **instalação direta do APK** (*sideload*) no celular do criador. O arquivo gerado (`build/app/outputs/flutter-apk/app-debug.apk`) é copiado como `chocadeira.apk`. Não há publicação em loja nesta versão.
- **Back-end:** totalmente gerenciado pelo Google — Firebase Realtime Database (plano gratuito) e Google Apps Script publicado como *Web App*, gravando em uma pasta do Google Drive.
- **Firmware:** gravado via USB pela Arduino IDE. Os parâmetros de rede e de nuvem são definidos por constantes no código-fonte. O ESP32 persiste em memória *flash* (`Preferences`) o horário da última rolagem e o total de rolagens, recuperando o temporizador após queda de energia.

```mermaid
flowchart LR
    DEV["💻 PC de desenvolvimento"] -- "flutter build apk" --> APK["📦 chocadeira.apk"]
    APK -- "instalação direta" --> PHONE["📱 Android do criador"]
    DEV -- "Arduino IDE / USB" --> ESP["ESP32 Principal"]
    DEV -- "Arduino IDE / USB" --> CAM["ESP32-CAM"]
    DEV -- "Publicar Web App" --> GAS["Google Apps Script"]
    PHONE & ESP & CAM & GAS --> FB[("Firebase RTDB")]
```

---

## 11. Manual do Usuário

### 11.1. Instalação

1. Copie o arquivo `chocadeira.apk` para o celular Android.
2. Nas configurações do Android, permita a **instalação de apps de fontes desconhecidas** para o gerenciador de arquivos usado.
3. Abra o arquivo e toque em **Instalar** (se houver versão anterior, ela será atualizada).
4. Abra o aplicativo **Chocadeira Automatizada**; ele carregará diretamente o Painel.

### 11.2. Guia de Uso

**Iniciar uma nova ninhada**
1. Abra a aba **⚙️ Configurações**.
2. Toque no ícone de calendário, escolha a **data** e depois a **hora** em que os ovos foram colocados.
3. Confira o card **Término da Incubação (23 dias)** e toque em **Salvar**. A ninhada anterior é arquivada automaticamente.

**Acompanhar a incubação**
- No **🏠 Painel**, confira o dia (“X de 23 dias”), a fase, a temperatura e a umidade (indicação de faixa ideal), os atuadores e o horário da próxima rolagem.
- O dia só avança após **24 horas completas** desde o início; a rolagem ocorre a cada 8 h entre os dias 2 e 18 e é travada a partir do dia 19.
- Se aparecer **Offline**, verifique a energia e o Wi-Fi da chocadeira.

**Consultar gráficos**
1. Abra **📈 Gráficos** e escolha **24h**, **7 dias** ou **23 dias**.
2. A faixa sombreada indica o intervalo ideal (37,5–37,8 °C; 50–60 %).
3. Role até **Histórico de Ninhadas** e toque em uma ninhada para carregar seus gráficos.
4. Puxe a tela para baixo para forçar a atualização completa.

**Tirar e gerenciar fotos**
1. Abra **📷 Câmera**.
2. O botão só fica disponível quando as lâmpadas estão **acesas** e a temperatura está **abaixo de 37,8 °C**; caso contrário, o motivo é exibido.
3. Toque em **Solicitar foto** e aguarde alguns segundos até a imagem aparecer.
4. Toque em uma miniatura para ampliar; mantenha pressionado (ou use a lixeira) para excluir.

---

## 12. Conclusão e Trabalhos Futuros

### 12.1. Resultados Alcançados

Todos os objetivos específicos da Seção 1.3 foram atendidos. O aplicativo monitora em tempo real uma chocadeira em operação real, exibe o estado dos atuadores, o dia de incubação com a regra de 24 h e o limite de 23 dias, a previsão de término, a contagem e o horário das rolagens, gráficos históricos com cache local e o histórico de ninhadas anteriores, além de solicitar e organizar fotos com trava de segurança térmica. A otimização da camada de rede reduziu o carregamento dos gráficos de “não carrega” para cerca de **1 segundo**.

### 12.2. Dificuldades Encontradas

- **Volume de telemetria:** com ~193 mil registros, o SDK nativo do Firebase (WebSocket + persistência em disco) travava e gravava intervalos vazios no cache. *Solução:* download via REST por intervalo de chaves, persistência do SDK desativada, *downsampling* horário e marcação de intervalos apenas após sucesso.
- **Concorrência no SQLite:** trocas rápidas de período geravam *locks*. *Solução:* fila de escrita serializada.
- **ESP32 sem NTP:** falhas de DNS/NTP geravam `last_update` em 1970 e chaves de telemetria baseadas em *uptime*. *Solução:* detecção de “online” por mudança de *snapshot*, conversão das chaves de *uptime* para epoch real no app e nova tentativa de NTP no firmware.
- **Upload do ESP32-CAM:** erros SSL (`EOF`) pelo limite de tempo de *handshake* do Google e falta de memória. *Solução:* *streaming* do Base64 em blocos, uma única sessão TLS por vez, *timeouts*, novas tentativas e reconexão do Wi-Fi.
- **Latência da iluminação para fotos:** o status é publicado a cada 30 s, enquanto o ciclo de aquecimento dura poucas dezenas de segundos. A solução correta foi mantida para o firmware, preservando a trava de segurança no aplicativo.
- **Restrição de manutenção:** o firmware não pôde ser regravado durante a ninhada ativa, exigindo que as correções fossem feitas no lado do aplicativo.

### 12.3. Trabalhos Futuros

- Publicar imediatamente no Firebase as mudanças de estado das lâmpadas e do motor (evento a evento), reduzindo a latência de 30 s para menos de 1 s.
- Usar o LED *flash* integrado do ESP32-CAM (GPIO 4) na captura, tornando a foto independente do ciclo de aquecimento.
- Corrigir no firmware o bloqueio da rolagem quando o NTP falha (persistir a data de início e o horário em *flash*).
- Substituir o token legado por **Firebase Authentication** e regras de segurança por usuário; validar o certificado TLS no ESP32-CAM.
- Reativar as notificações *push* (temperatura crítica, umidade baixa, ESP32 offline) com Firebase Cloud Messaging.
- Permitir controle remoto manual dos atuadores com confirmação de segurança.
- Suportar múltiplas chocadeiras e múltiplos usuários.
- Exportar relatórios da ninhada (CSV/PDF) e calcular a taxa de eclosão.
- Publicar o aplicativo na Google Play Store com *build* de *release* assinado.

---

## Referências

ESPRESSIF SYSTEMS. **ESP32 Technical Reference Manual**. Xangai: Espressif, 2023. Disponível em: <https://www.espressif.com/en/support/documents/technical-documents>. Acesso em: 26 out. 2026.

FLUTTER. **Flutter documentation**. Mountain View: Google, 2026. Disponível em: <https://docs.flutter.dev>. Acesso em: 26 out. 2026.

GOOGLE. **Firebase Realtime Database — REST API**. Mountain View: Google, 2026. Disponível em: <https://firebase.google.com/docs/reference/rest/database>. Acesso em: 26 out. 2026.

GOOGLE. **Google Apps Script — Web Apps**. Mountain View: Google, 2026. Disponível em: <https://developers.google.com/apps-script/guides/web>. Acesso em: 26 out. 2026.

GROFF, A. M. *et al.* Incubação artificial de ovos. 2017. [ completar dados da publicação conforme a referência utilizada no PFC ].

MOBIZT. **Firebase ESP32 Client**. GitHub, 2024. Disponível em: <https://github.com/mobizt/Firebase-ESP32>. Acesso em: 26 out. 2026.

ANGELOV, F. **bloc — A predictable state management library for Dart**. 2026. Disponível em: <https://bloclibrary.dev>. Acesso em: 26 out. 2026.

FL_CHART. **fl_chart package**. pub.dev, 2026. Disponível em: <https://pub.dev/packages/fl_chart>. Acesso em: 26 out. 2026.

SQFLITE. **sqflite package**. pub.dev, 2026. Disponível em: <https://pub.dev/packages/sqflite>. Acesso em: 26 out. 2026.

---

## Apêndices

### Apêndice A — Parâmetros operacionais do firmware

| Parâmetro | Valor |
|---|---|
| Temperatura fase 1 (dias 0–17) | liga < 37,5 °C · desliga > 37,8 °C |
| Temperatura fase 2 (dias ≥ 18) | liga < 37,3 °C · desliga > 37,5 °C |
| Corte de emergência | ≥ 42,0 °C |
| Umidade ideal | 50–60 % (alvo 55 %) |
| Intervalo de rolagem | 8 h, motor ligado por 10 s |
| Rolagem ativa | dias 2 a 18 (travada a partir do dia 19) |
| Ventilador | ciclo de 10 min ligado / 2 min desligado |
| Envio de telemetria e status | a cada 30 s |
| Leitura do DHT22 | a cada 3 s (reinício do sensor após 10 falhas; do ESP32 após 2 min) |
| Releitura da configuração | a cada 10 min |
| Polling do pedido de foto (ESP32-CAM) | a cada 1 s |
| Duração total do ciclo | 23 dias |

### Apêndice B — Mapeamento de GPIOs

| GPIO | Função |
|---|---|
| 4 | Sensor DHT22 |
| 25 | Relé CH1 — Lâmpada 1 |
| 26 | Relé CH2 — Lâmpada 2 |
| 27 | Relé CH3 — Motor de rolagem (AC 49TYJ, 3 RPM) |
| 33 | Relé CH4 — Micro ventilador 24 V |

Os relés são **ativos em nível baixo** e iniciam desligados no *boot*.
