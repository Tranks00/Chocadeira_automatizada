# 🐣 Chocadeira Automatizada IoT com ESP32

Sistema embarcado de baixo custo integrado à Internet das Coisas (IoT) para controle térmico autônomo, automação mecânica e monitoramento climático/visual remoto de incubação avícola. 

Projeto desenvolvido como Trabalho de Conclusão de Curso (Bacharelado em Engenharia da Computação — UNIFESSPA).

---

## ⚙️ Arquitetura da Solução

A solução é dividida em três camadas desacopladas para garantir que o processamento crítico de controle climático opere localmente sem depender da latência de rede, enquanto a telemetria e o controle remoto ocorrem em nuvem:

### 1. Hardware Embarcado & Controle
* **Núcleo de Processamento:** Microcontrolador **ESP32** (32-bit Dual-Core) gerenciando a aquisição de dados e acionamento de cargas.
* **Instrumentação Climática:** Sensor digital **DHT22** (resolução de $0,1^\circ\text{C}$ e $0,1\%$) calibrado para leitura contínua de temperatura e umidade relativa.
* **Lógica de Controle Térmico:** Algoritmo **On-Off com histerese** atuando sobre lâmpada incandescente de 40 W via módulo relé optoacoplado. O sistema ajusta autonomamente o *setpoint* térmico conforme a fase biológica do ciclo:
  * **Dias 1 a 18 (Desenvolvimento):** $37,5^\circ\text{C}$ a $37,8^\circ\text{C}$
  * **Dias 19 a 23 (Eclosão/Bicagem):** $37,3^\circ\text{C}$ a $37,5^\circ\text{C}$ (compensação do calor metabólico dos embriões)
* **Automação Mecânica & Ventilação:** 
  * Micro ventilador DC ($24\text{V}$) para homogeneização térmica e troca gasosa.
  * Motor síncrono AC ($3\text{ RPM}$) acionado a cada $8\text{h}$ ($3\text{ rolagens/dia}$) com trava temporal automática em software a partir do $19^\circ$ dia.
* **Proteção Eletromagnética:** Filtro **Snubber RC** instalado em paralelo à bobina do motor AC para suprimir ruídos indutivos no chaveamento do relé e evitar falhas de leitura no barramento do DHT22.
* **Sensoriamento Visual:** Módulo **ESP32-CAM (OV3660)** operando sob demanda com trava de segurança térmica (captura habilitada apenas quando o ciclo natural de aquecimento mantém a lâmpada acesa, evitando superaquecimento da câmara).

### 2. Cloud & Backend
* **Firebase Realtime Database:** Banco de dados NoSQL estruturado em árvore JSON para sincronização bidirecional em tempo real (telemetria, status dos 4 canais do relé, parâmetros de ciclo e fila de solicitação de fotos).
* **Google Apps Script + Google Drive:** API REST intermediária que recebe as requisições `POST` da ESP32-CAM via HTTPS/TLS e armazena o histórico fotográfico organizado por ninhada.

### 3. Aplicativo Móvel
Desenvolvido em **Flutter (Dart)** para **Android (API 23+)**, escutando alterações em tempo real no Firebase:
* Dashboard instantâneo com temperatura, umidade, status individual dos atuadores e contagem regressiva para a próxima rolagem.
* Gráficos históricos interativos ($24\text{h}$, $7\text{ dias}$ e ciclo completo de $23\text{ dias}$) com indicadores visuais de faixa ideal.
* Galeria remota com disparo de captura sob demanda.
* Gerenciamento de ciclos (configuração da data de início e histórico de ninhadas).

---

## 🔌 Pinout do ESP32

| Pino ESP32 | Periférico | Tipo | Função |
| :--- | :--- | :--- | :--- |
| `GPIO 4` | Sensor DHT22 | Entrada Digital | Leitura de temperatura e umidade |
| `GPIO 25` | Módulo Relé (CH 1) | Saída Digital | Lâmpada de aquecimento principal (40 W) |
| `GPIO 26` | Módulo Relé (CH 2) | Saída Digital | Lâmpada reserva de segurança |
| `GPIO 27` | Módulo Relé (CH 3) | Saída Digital | Motor síncrono AC de rolagem (3 RPM) |
| `GPIO 33` | Módulo Relé (CH 4) | Saída Digital | Micro ventilador DC (24 V) |

---

## 📊 Validação Experimental

O protótipo (construído com custo total de **R$ 447,65**) foi validado em campo ao longo de **3 ciclos consecutivos de 23 dias** ($24\text{ ovos/ciclo}$):
* **Estabilidade Climática (PT):** Permanência média na faixa ideal de **$95,57\%$** para temperatura e **$90,86\%$** para umidade (após calibração da área de evaporação nos ciclos 2 e 3).
* **Eficiência de Eclosão:** **$83,3\%$** de sucesso ($60$ nascimentos em $72$ ovos), superando os $62,2\%$ da incubação natural ($p = 0,0041$ no teste Qui-Quadrado).

---

## 🛠️ Stack Tecnológica

* **Firmware:** C++ / Arduino IDE
* **Microcontroladores:** ESP32 DevKit V1 (30 pinos) & ESP32-CAM
* **Mobile:** Flutter / Dart
* **Cloud & APIs:** Firebase Realtime Database, Google Apps Script, Google Drive API
* **Protocolos:** Wi-Fi, HTTPS/TLS, REST, WebSockets

---

## 👨‍💻 Autor

**Frank Fábio Santos da Silva**  
Engenharia da Computação — Universidade Federal do Sul e Sudeste do Pará (UNIFESSPA)  
Orientador: Prof. Dr. Elton Rafael Alves
