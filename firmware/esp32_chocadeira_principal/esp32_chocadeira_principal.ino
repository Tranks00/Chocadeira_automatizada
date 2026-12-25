/**
 * ============================================================
 * CHOCADEIRA INTELIGENTE IoT — Firmware ESP32 Principal
 * ============================================================
 * Projeto Final de Curso (PFC 2) — UNIFESSPA 2026
 * Autor: Frank Fábio Santos da Silva
 * Orientador: Prof. Dr. Elton Rafael Alves
 *
 * Função: Controle On-Off com Histerese + Envio ao Firebase
 *
 * GPIOs:
 *   4  → Sensor DHT22 (Temperatura e Umidade)
 *   12 → Relé CH1: Lâmpada 1 (Aquecimento)
 *   13 → Relé CH2: Lâmpada 2 (Aquecimento)
 *   14 → Relé CH3: Motor AC 49TYJ 3RPM (Rolagem)
 *   27 → Relé CH4: Micro Ventilador 24V
 *
 * Dependências (instalar via Arduino Library Manager):
 *   - DHT sensor library by Adafruit (v1.4.x)
 *   - Firebase ESP32 Client by mobizt (v4.x)
 *   - ArduinoJson (v6.x)
 * ============================================================
 */

#include <WiFi.h>
#include <DHT.h>
#include <FirebaseESP32.h>
#include <ArduinoJson.h>
#include <time.h>
#include <Preferences.h>


// ── Configurações Wi-Fi ──────────────────────────────────────
#define WIFI_SSID     "***"
#define WIFI_PASSWORD "***"

// ── Configurações Firebase ───────────────────────────────────
#define FIREBASE_HOST "***"
#define FIREBASE_AUTH "***"

// ── Pinos GPIO ───────────────────────────────────────────────
#define DHT_PIN        4   // DHT22

// Pinos dos relés — usando apenas pinos SEGUROS do ESP32
// (evita GPIO 0, 2, 6-11, 12, 15 que interferem no boot/gravação)
#define RELAY_LAMP1   25   // Relé CH1: Lâmpada 1
#define RELAY_LAMP2   26   // Relé CH2: Lâmpada 2
#define RELAY_MOTOR   27   // Relé CH3: Motor
#define RELAY_FAN     33   // Relé CH4: Ventilador

// ── Lógica do módulo relé ────────────────────────────────────
// true  = ATIVO EM LOW  (módulo azul comum: IN=LOW → relé liga)
// false = ATIVO EM HIGH (menos comum:        IN=HIGH → relé liga)
#define RELAY_ACTIVE_LOW true

// ── Parâmetros de Incubação ──────────────────────────────
//
// FASE 1 (dias 1–17): temperatura ideal 37,5°C – 37,8°C
//   Fonte: GROFF et al., 2017
#define TEMP_LIGAR          37.5f   // Liga lâmpadas abaixo deste valor
#define TEMP_DESLIGAR       37.8f   // Desliga lâmpadas acima deste valor
//
// FASE 2 (dias 18–21): faixa 37,3°C – 37,5°C
//   Embriões já geram calor próprio nessa fase.
//   Fonte: GROFF et al., 2017
#define TEMP_FASE2_LIGAR    37.3f   // Liga lâmpadas abaixo deste valor
#define TEMP_FASE2_DESLIGAR 37.5f   // Desliga lâmpadas acima deste valor
#define TEMP_FASE2_DIA      18      // Fase 2 começa no dia 18
//
#define HUMIDITY_MIN 50.0f   // Faixa inferior aceitável
#define HUMIDITY_MAX 60.0f   // Faixa superior aceitável
// Alvo ideal: 55% (GROFF et al., 2017)

// ── Offset de calibração do DHT22 ───────────────────────────
// Ajuste após comparar com termômetro/higrômetro de referência
#define TEMP_OFFSET   0.0f
#define HUM_OFFSET    0.0f

// ── Parâmetros de Rolagem ────────────────────────────────────
#define ROTATION_INTERVAL_MS  (8UL * 60UL * 60UL * 1000UL)   // 8 horas
#define ROTATION_DURATION_MS  (10UL * 1000UL)                // 10 segundos ligado
#define ROTATION_LOCK_DAY     19                              // Desativa no dia 19 (após 432 horas completas)

// ── Parâmetros de Upload Firebase ────────────────────────────
#define TELEMETRY_INTERVAL_MS (30UL * 1000UL)  // Envia telemetria a cada 30s

// Ciclo periódico restrito: 10 min ligado, 2 min desligado
#define FAN_CYCLE_INTERVAL_MS  (2UL * 60UL * 1000UL)   // 2 minutos desligado
#define FAN_CYCLE_DURATION_MS  (10UL * 60UL * 1000UL)  // 10 minutos ligado


// ── Segurança Térmica ─────────────────────────────────────────
// Lâmpadas NUNCA ligam se não houver leitura válida do sensor.
// Desligamento forçado se temperatura ultrapassar MAX_SAFE_TEMP.
#define MAX_SAFE_TEMP 42.0f   // Corte de emergência independente de qualquer lógica

// ── Parâmetros de Log Serial ─────────────────────────────────
#define LOG_INTERVAL_MS       (5UL * 1000UL)   // Exibe leitura no serial a cada 5s

// ── Parâmetros do Sensor DHT22 ───────────────────────────────
// DHT22 exige mínimo 2s entre leituras; usamos 3s para folga
#define SENSOR_READ_INTERVAL_MS (3UL * 1000UL)  // Intervalo mínimo entre leituras
#define SENSOR_MAX_FAILS        10              // Tenta reiniciar sensor após N falhas
#define SENSOR_RESTART_MS       (2UL * 60UL * 1000UL) // Reinicia ESP32 após 2 min de falha

// ── Objetos Globais ──────────────────────────────────────────
DHT dht(DHT_PIN, DHT22);
FirebaseData fbData;
FirebaseConfig fbConfig;
FirebaseAuth fbAuth;

// ── Variáveis de Estado ──────────────────────────────────────
float currentTemp     = 0.0f;
float currentHumidity = 0.0f;
bool lamp1State       = false;
bool lamp2State       = false;
bool fanState         = false;
bool motorState       = false;

unsigned long lastTelemetryMs  = 0;
unsigned long lastLogMs        = 0;
unsigned long lastRotationMs   = 0;
unsigned long rotationStartMs  = 0;
bool rotationInProgress        = false;
int  dailyRotationCount        = 0;   // rolagens desde a última meia-noite (resetado diariamente)
int  totalRotationCount        = 0;   // acumulado histórico (persistido em flash)
int  incubationDay             = 0;
int  lastResetDay              = -1;  // dia do ano do último reset diário (0-365)

// ── Controle de leitura do sensor ───────────────────────────
unsigned long lastSensorReadMs  = 0;
int           sensorFailCount   = 0;
unsigned long firstFailMs       = 0;
bool          sensorValid       = false;  // false até primeira leitura OK

// ── Estado do ventilador ────────────────────────────────────
unsigned long lastFanCycleMs = 0;
bool          fanCycleActive = false;

String incubationStartDate = "";  // Lido do Firebase (boot + a cada 10 min)
time_t incubationStartTime = 0;   // Cache do epoch de início

// ── NTP / configuração ─────────────────────────────────────────────
#define NTP_RETRY_MS       (60UL * 1000UL)        // tenta NTP de novo a cada 60 s
#define CONFIG_REFRESH_MS  (10UL * 60UL * 1000UL) // relê config a cada 10 min
unsigned long lastNtpRetryMs   = 0;
unsigned long lastConfigReadMs = 0;
void verificarNTP(unsigned long agora);

Preferences preferences;

// ============================================================
//  SETUP
// ============================================================
void setup() {
  Serial.begin(115200);
  Serial.println("Chocadeira Inteligente — Iniciando...");

  // Configura pinos dos relés como saída
  // ATIVO EM LOW: sinal LOW = relé ligado, HIGH = relé desligado
  pinMode(RELAY_LAMP1, OUTPUT);
  pinMode(RELAY_LAMP2, OUTPUT);
  pinMode(RELAY_MOTOR, OUTPUT);
  pinMode(RELAY_FAN,   OUTPUT);

  // Garante que todos os relés começam DESLIGADOS
  // (ACTIVE LOW → HIGH desliga | ACTIVE HIGH → LOW desliga)
  #if RELAY_ACTIVE_LOW
    digitalWrite(RELAY_LAMP1, HIGH);
    digitalWrite(RELAY_LAMP2, HIGH);
    digitalWrite(RELAY_MOTOR, HIGH);
    digitalWrite(RELAY_FAN,   HIGH);
  #else
    digitalWrite(RELAY_LAMP1, LOW);
    digitalWrite(RELAY_LAMP2, LOW);
    digitalWrite(RELAY_MOTOR, LOW);
    digitalWrite(RELAY_FAN,   LOW);
  #endif

  // Inicializa DHT22
  dht.begin();
  delay(2000);  // DHT22 precisa de 2s para estabilizar

  // Conecta ao Wi-Fi
  conectarWiFi();

  // Inicializa Firebase
  fbConfig.host = FIREBASE_HOST;
  fbConfig.signer.tokens.legacy_token = FIREBASE_AUTH;
  Firebase.begin(&fbConfig, &fbAuth);
  Firebase.reconnectWiFi(true);

  // Aguarda Firebase autenticar (máx 10s)
  Serial.print("[Firebase] Aguardando conexão");
  int fbTentativas = 0;
  while (!Firebase.ready() && fbTentativas < 20) {
    delay(500);
    Serial.print(".");
    fbTentativas++;
  }
  if (Firebase.ready()) {
    Serial.println(" OK!");
  } else {
    Serial.println(" FALHOU! Verifique FIREBASE_HOST e FIREBASE_AUTH.");
  }

  // Sincroniza hora via NTP (para timestamps corretos)
  configTime(-3 * 3600, 0, "pool.ntp.org", "time.google.com");
  Serial.print("[NTP] Sincronizando hora");
  struct tm timeinfo;
  int ntpTentativas = 0;
  while (!getLocalTime(&timeinfo) && ntpTentativas < 20) {
    delay(500);
    Serial.print(".");
    ntpTentativas++;
  }
  
  time_t now = 0;
  if (getLocalTime(&timeinfo)) {
    Serial.printf(" OK! Hora: %02d:%02d:%02d\n",
      timeinfo.tm_hour, timeinfo.tm_min, timeinfo.tm_sec);
    time(&now);
  } else {
    Serial.println(" FALHOU! Timestamps podem estar errados.");
  }

  // Inicializa Preferences para salvar estado (recuperação de queda de energia)
  preferences.begin("chocadeira", false);
  time_t saved_last_rot = preferences.getUInt("last_rot", 0);
  totalRotationCount    = (int)preferences.getUInt("total_rot", 0);  // restaura acumulado
  Serial.printf("[Prefs] total_rotation_count restaurado: %d\n", totalRotationCount);
  
  if (now > 1000000 && saved_last_rot > 0 && now >= saved_last_rot) {
    unsigned long elapsed_sec = now - saved_last_rot;
    unsigned long elapsed_ms = elapsed_sec * 1000UL;
    
    if (elapsed_ms >= ROTATION_INTERVAL_MS) {
       // Já passou da hora de rolar, vai rodar no primeiro loop
       lastRotationMs = millis() - ROTATION_INTERVAL_MS;
    } else {
       // Restaura o progresso do temporizador (underflow de unsigned long é intencional)
       lastRotationMs = millis() - elapsed_ms;
       Serial.printf("[Motor] Temporizador restaurado. Faltam %lu min para rolagem.\n", 
                     (ROTATION_INTERVAL_MS - elapsed_ms) / 60000);
    }
  } else {
    // Começa do zero (vai rodar daqui a 8h)
    lastRotationMs = millis();
  }

  Serial.println("Setup concluído.");

  // NÃO liga o ventilador fixo aqui.
  // O controle inteligente é feito por controlarVentilador() no loop.
  // O ventilador realizará seu primeiro ciclo periódico após 1 hora,
  // ou imediatamente se temperatura/umidade estiverem fora dos limites.

  // Lê configurações iniciais do Firebase
  lerConfiguracoes();
}

// ============================================================
//  LOOP PRINCIPAL
// ============================================================
void loop() {
  unsigned long agora = millis();

  // 0. Garante hora válida (NTP) e config atualizada
  verificarNTP(agora);
  if (agora - lastConfigReadMs >= CONFIG_REFRESH_MS) {
    lerConfiguracoes();
    lastConfigReadMs = agora;
  }

  // Atualiza o dia de incubação se a hora estiver sincronizada
  time_t nowTime;
  time(&nowTime);
  if (nowTime > 1000000 && incubationStartTime > 0) {
    double diff_sec = difftime(nowTime, incubationStartTime);
    if (diff_sec > 0) {
      incubationDay = (int)(diff_sec / 86400.0); // 1 dia = 86400s
    }
  }

  // 1. Lê sensores
  lerSensores();

  // 2. Controle térmico com histerese — FAIL-SAFE:
  //
  // 1. Se sensor ainda não teve leitura válida (sensorValid=false):
  //    → Lâmpadas permanecem DESLIGADAS até o sensor funcionar.
  //    Evita aquecimento com currentTemp=0 após reinicialização.
  //
  // 2. Se temperatura > MAX_SAFE_TEMP (42°C):
  //    → Desligamento de emergência independente de qualquer outra lógica.
  controleTermico();

  // 3. Controle inteligente do ventilador
  controlarVentilador(agora);

  // 4. Reseta contador de rolagens diárias à meia-noite
  resetarContadorDiario();

  // 5. Controle de rolagem
  controleRolagem(agora);

  // 6. Log periódico no Monitor Serial
  if (agora - lastLogMs >= LOG_INTERVAL_MS) {
    exibirStatusSerial();
    lastLogMs = agora;
  }

  // 7. Envia telemetria ao Firebase
  if (agora - lastTelemetryMs >= TELEMETRY_INTERVAL_MS) {
    enviarTelemetria();
    atualizarStatus();
    lastTelemetryMs = agora;
  }

  // 8. Verifica comandos remotos (ex: request_photo do app)
  verificarComandos();

  delay(500);  // Meio segundo por ciclo
}

// ============================================================
//  NTP — nova tentativa periódica
// ============================================================
/**
 * Se a hora não estiver sincronizada, refaz o configTime() a cada 60 s.
 * Sem isso, uma falha de DNS/NTP no boot deixava o ESP sem hora para
 * sempre: dia de incubação = 0 (rolagem bloqueada), last_update em 1970
 * e telemetria gravada com chaves erradas.
 */
void verificarNTP(unsigned long agora) {
  time_t now;
  time(&now);
  if (now > 1000000000) return;  // hora OK
  if (WiFi.status() != WL_CONNECTED) return;
  if (lastNtpRetryMs != 0 && agora - lastNtpRetryMs < NTP_RETRY_MS) return;
  lastNtpRetryMs = agora;

  Serial.println("[NTP] Hora não sincronizada. Tentando novamente...");
  configTime(-3 * 3600, 0, "pool.ntp.org", "time.google.com", "a.st1.ntp.br");
}

// ============================================================
//  FUNÇÕES DE CONTROLE
// ============================================================

/**
 * Lê temperatura e umidade do DHT22.
 *
 * Estratégia de recuperação em 2 níveis:
 *  Nível 1 — Após 10 falhas seguidas: chama dht.begin() (reset de software)
 *  Nível 2 — Após 2 minutos ininterruptos de falha: ESP.restart()
 *             Equivale a desligar e ligar o ESP32 manualmente.
 *             O controle térmico reinicia em ~15s.
 */
void lerSensores() {
  unsigned long agora = millis();

  // Garante intervalo mínimo de 3s entre leituras
  if (agora - lastSensorReadMs < SENSOR_READ_INTERVAL_MS) return;

  float t = dht.readTemperature();
  float h = dht.readHumidity();

  if (!isnan(t) && !isnan(h)) {
    currentTemp      = t + TEMP_OFFSET;
    currentHumidity  = h + HUM_OFFSET;
    lastSensorReadMs = agora;
    sensorFailCount  = 0;
    firstFailMs      = 0;
    if (!sensorValid) {
      sensorValid = true;
      Serial.println("[DHT22] Primeira leitura válida. Controle térmico ATIVADO.");
    }
  } else {
    // Registra início da série de falhas
    if (sensorFailCount == 0) firstFailMs = agora;
    sensorFailCount++;
    lastSensorReadMs = agora;

    unsigned long tempoFalhando = agora - firstFailMs;
    Serial.printf("[DHT22] Falha %d | %.0fs sem leitura válida\n",
                  sensorFailCount, tempoFalhando / 1000.0);

    // Nível 1: reset de software do sensor
    if (sensorFailCount % SENSOR_MAX_FAILS == 0) {
      Serial.println("[DHT22] Nv1: reiniciando sensor (dht.begin())...");
      dht.begin();
      delay(2000);   // aguarda sensor estabilizar
    }

    // Nível 2: reinicia o ESP32 inteiro se falhar por mais de 2 minutos
    if (firstFailMs > 0 && tempoFalhando >= SENSOR_RESTART_MS) {
      Serial.println("[DHT22] Nv2: sensor irrecuperável — reiniciando ESP32...");
      Serial.flush();
      delay(500);
      ESP.restart();
    }
  }
}

/**
 * Exibe no Monitor Serial um resumo formatado do estado atual:
 * temperatura, umidade e estado dos atuadores.
 */
void exibirStatusSerial() {
  Serial.println("\n╔══════════════════════════════════════════╗");
  Serial.println(  "║       CHOCADEIRA — STATUS ATUAL           ║");
  Serial.println(  "╠══════════════════════════════════════════╣");
  Serial.printf(   "║  Temperatura : %6.2f °C                  ║\n", currentTemp);
  Serial.printf(   "║  Umidade     : %6.2f %%                   ║\n", currentHumidity);
  Serial.println(  "╠══════════════════════════════════════════╣");
  Serial.printf(   "║  Lampada 1   : %-5s                      ║\n", lamp1State  ? "LIGADA" : "DESLIG");
  Serial.printf(   "║  Lampada 2   : %-5s                      ║\n", lamp2State  ? "LIGADA" : "DESLIG");
  Serial.printf(   "║  Ventilador  : %-5s                      ║\n", fanState    ? "LIGADO" : "DESLIG");
  Serial.printf(   "║  Motor       : %-5s                      ║\n", motorState  ? "LIGADO" : "DESLIG");
  Serial.println(  "╠══════════════════════════════════════════╣");
  Serial.printf(   "║  Dia Incubac.: %-3d | Rotacoes hoje: %-3d  ║\n", incubationDay, dailyRotationCount);
  Serial.println(  "╚══════════════════════════════════════════╝");
}

/**
 * Controle On-Off com Histerese — DUAS FASES conforme GROFF et al. (2017):
 *
 *  FASE 1 (dias 1–17): setpoint 37,5°C – 37,8°C
 *    Liga lâmpadas quando temp cai abaixo de 37,5°C.
 *    Desliga quando temp sobe acima de 37,8°C.
 *
 *  FASE 2 (dias 18–21): setpoint 36,0°C – 37,0°C
 *    Embriões já geram calor metabólico próprio.
 *    Liga apenas se temp cair muito (< 36°C).
 *    Desliga para manter abaixo de 37°C.
 */
void controleTermico() {
  // ── PROTEÇÃO 1: aguarda leitura válida do sensor ──────────
  // Evita ligar lâmpadas com currentTemp=0 após reinicialização.
  if (!sensorValid) {
    if (lamp1State || lamp2State) {
      setLamp1(false);
      setLamp2(false);
      Serial.println("[SEGURANÇA] Sensor sem leitura válida — Lâmpadas DESLIGADAS.");
    }
    return;
  }

  // ── PROTEÇÃO 2: corte de emergência por temperatura absurda ──
  if (currentTemp >= MAX_SAFE_TEMP) {
    setLamp1(false);
    setLamp2(false);
    Serial.printf("[EMERGÊNCIA] Temp %.1f°C >= %.0f°C — Lâmpadas DESLIGADAS!\n",
                  currentTemp, MAX_SAFE_TEMP);
    return;
  }

  // Seleciona setpoints de acordo com a fase de incubação
  float setLigar    = (incubationDay >= TEMP_FASE2_DIA) ? TEMP_FASE2_LIGAR    : TEMP_LIGAR;
  float setDesligar = (incubationDay >= TEMP_FASE2_DIA) ? TEMP_FASE2_DESLIGAR : TEMP_DESLIGAR;
  bool  fase2       = (incubationDay >= TEMP_FASE2_DIA);

  if (currentTemp < setLigar) {
    if (!lamp1State)
      Serial.printf("[AQUEC] Temp %.2f°C < %.1f°C (Fase %d) → Lampadas LIGADAS\n",
                    currentTemp, setLigar, fase2 ? 2 : 1);
    setLamp1(true);
    setLamp2(true);
  } else if (currentTemp > setDesligar) {
    if (lamp1State)
      Serial.printf("[AQUEC] Temp %.2f°C > %.1f°C (Fase %d) → Lampadas DESLIGADAS\n",
                    currentTemp, setDesligar, fase2 ? 2 : 1);
    setLamp1(false);
    setLamp2(false);
  }
  // Dentro da janela → mantém estado atual (histerese)
}


/**
 * Controle do ventilador — Ciclo Fixo:
 * Liga por 10 minutos, desliga por 2 minutos.
 * Independe da temperatura ou umidade.
 */
void controlarVentilador(unsigned long agora) {
  // OFF → aguarda FAN_CYCLE_INTERVAL_MS → liga
  if (!fanCycleActive && (agora - lastFanCycleMs >= FAN_CYCLE_INTERVAL_MS)) {
    fanCycleActive = true;
    lastFanCycleMs = agora;   // marca início do ciclo ON
    Serial.println("[FAN] Ciclo periódico iniciado (10 min ligado).");
  }
  // ON → aguarda FAN_CYCLE_DURATION_MS → desliga
  if (fanCycleActive && (agora - lastFanCycleMs >= FAN_CYCLE_DURATION_MS)) {
    fanCycleActive = false;
    lastFanCycleMs = agora;   // ← BUG FIX: marca início do ciclo OFF para medir os 2 min
    Serial.println("[FAN] Ciclo periódico concluído (aguardando 2 min desligado).");
  }

  bool deveLigar = fanCycleActive;

  if (deveLigar && !fanState) {
    Serial.println("[FAN] LIGADO — Ciclo periódico");
  } else if (!deveLigar && fanState) {
    Serial.println("[FAN] DESLIGADO.");
  }

  setFan(deveLigar);
}

/**
 * Reseta o contador diário de rolagens à meia-noite UTC.
 * Deve ser chamado no início de cada iteração do loop.
 */
void resetarContadorDiario() {
  time_t now;
  time(&now);
  if (now < 1000000) return;  // NTP ainda não sincronizou

  struct tm* t = gmtime(&now);
  int hoje = t->tm_yday;  // dia do ano (0–365)

  if (lastResetDay == -1) {
    lastResetDay = hoje;  // inicializa na primeira chamada
  } else if (hoje != lastResetDay) {
    dailyRotationCount = 0;
    lastResetDay = hoje;
    Serial.printf("[INFO] Novo dia (dia %d). Contador diário de rolagens zerado.\n", hoje);
  }
}

/**
 * Controle de rolagem dos ovos:
 * - Inicia no Dia 1 (após as primeiras 24h completas)
 * - A cada 8 horas, aciona o motor por 10 segundos
 * - Desativado automaticamente a partir do Dia 19
 */
void controleRolagem(unsigned long agora) {
  // Bloqueia rolagem apenas nas primeiras 24h (Dia 0 — ovos estabilizando)
  if (incubationDay < 1) {
    if (motorState) {
      setMotor(false);
    }
    return;
  }

  // Bloqueia rolagem no dia 23+ (pré-eclosão)
  if (incubationDay >= ROTATION_LOCK_DAY) {
    if (motorState) {
      setMotor(false);
      Serial.println("Rolagem TRAVADA: Dia 18+ — Motor desativado.");
    }
    return;
  }

  // Verifica se está no meio de uma rotação
  if (rotationInProgress) {
    if (agora - rotationStartMs >= ROTATION_DURATION_MS) {
      // Rotação concluída
      setMotor(false);
      rotationInProgress = false;
      dailyRotationCount++;
      totalRotationCount++;
      preferences.putUInt("total_rot", (uint32_t)totalRotationCount);
      Serial.printf("Rotação concluída. Hoje: %d | Total: %d\n",
                    dailyRotationCount, totalRotationCount);
    }
    return;
  }

  // Verifica se passou o intervalo para próxima rotação
  if (agora - lastRotationMs >= ROTATION_INTERVAL_MS) {
    setMotor(true);
    rotationInProgress = true;
    rotationStartMs    = agora;
    lastRotationMs     = agora;
    
    // Salva o timestamp da rolagem na memória flash para evitar perda de estado
    time_t nowTime;
    time(&nowTime);
    if (nowTime > 1000000) {
      preferences.putUInt("last_rot", (uint32_t)nowTime);
    }
    
    Serial.println("Iniciando rotação dos ovos...");
  }
}

// ============================================================
//  FIREBASE — ENVIO DE DADOS
// ============================================================

void enviarTelemetria() {
  if (!Firebase.ready()) {
    Serial.println("[Firebase] Não pronto para telemetria. Reconectando...");
    return;
  }

  // Gera timestamp Unix
  time_t now;
  time(&now);

  // Sem hora válida NÃO grava: a chave seria "tempo desde o boot" e
  // os pontos ficariam fora dos gráficos. O status continua sendo
  // atualizado (com last_seen do servidor), então o app segue online.
  if (now < 1000000000) {
    Serial.println("[Firebase] Telemetria adiada: aguardando sincronização NTP.");
    return;
  }

  String path = "/chocadeira/telemetry/" + String((long)now);

  FirebaseJson json;
  json.set("temperature", currentTemp);
  json.set("humidity",    currentHumidity);
  // Milissegundos em 64 bits (com long de 32 bits o valor estourava)
  json.set("timestamp",   (double)now * 1000.0);

  Serial.print("[Firebase] Enviando telemetria para " + path + "... ");
  if (Firebase.setJSON(fbData, path, json)) {
    Serial.println("OK!");
  } else {
    Serial.println("ERRO: " + fbData.errorReason());
  }
}

void atualizarStatus() {
  if (!Firebase.ready()) return;

  time_t now;
  time(&now);

  char buf[30];
  struct tm* timeinfo = gmtime(&now);  // gmtime = UTC correto (localtime estava escrevendo hora local com 'Z')
  strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", timeinfo);

  // Lê o epoch da última rolagem da flash
  uint32_t lastRotEpoch = preferences.getUInt("last_rot", 0);

  FirebaseJson status;
  status.set("temperature",          currentTemp);
  status.set("humidity",             currentHumidity);
  status.set("lamp1_on",             lamp1State);
  status.set("lamp2_on",             lamp2State);
  status.set("fan_on",               fanState);
  status.set("motor_on",             motorState);
  status.set("daily_rotation_count", dailyRotationCount);
  status.set("total_rotation_count", totalRotationCount);
  status.set("last_rotation_epoch",  (long)lastRotEpoch);  // segundos Unix
  status.set("incubation_day",       incubationDay);
  status.set("last_update",          String(buf));
  // Horário do SERVIDOR Firebase (independe do relógio do ESP).
  // O app usa este campo para saber se o ESP está online.
  status.set("last_seen/.sv",        "timestamp");

  if (Firebase.setJSON(fbData, "/chocadeira/status", status)) {
    Serial.println("[Firebase] Status atualizado.");
  } else {
    Serial.println("[Firebase] ERRO status: " + fbData.errorReason());
  }
}

void verificarComandos() {
  if (!Firebase.ready()) return;

  // Verifica se o app solicitou uma foto
  bool requestPhoto = false;
  if (Firebase.getBool(fbData, "/chocadeira/camera/request_photo")) {
    requestPhoto = fbData.boolData();
  }

  if (requestPhoto) {
    Serial.println("[Firebase] Solicitação de foto recebida do app.");
    // A ESP32-CAM (sketch separado) monitorará este nó
    // Este ESP32 principal apenas garante que a temperatura está ok
    if (currentTemp >= TEMP_DESLIGAR) {
      Serial.println("TRAVA: Temperatura alta, foto negada.");
      // Reseta o request sem tirar foto
      Firebase.setBool(fbData, "/chocadeira/camera/request_photo", false);
    }
  }
}

void lerConfiguracoes() {
  if (!Firebase.ready()) return;

  // Lê data de início da incubação para calcular dia atual
  if (Firebase.getString(fbData, "/chocadeira/config/incubation_start_date")) {
    incubationStartDate = fbData.stringData();
    
    // Faz o parse da data (formatos: YYYY-MM-DDTHH:MM:SS ou YYYY-MM-DD)
    struct tm tm = {0};
    bool ok = strptime(incubationStartDate.c_str(), "%Y-%m-%dT%H:%M:%S", &tm) != NULL;
    if (!ok) {
      memset(&tm, 0, sizeof(tm));  // limpa tentativa parcial anterior
      ok = strptime(incubationStartDate.c_str(), "%Y-%m-%d", &tm) != NULL;
    }
    if (ok) {
      tm.tm_isdst = 0;
      incubationStartTime = mktime(&tm);  // hora local (UTC-3)
    }
    
    Serial.println("[Firebase] Config carregada. Start Date: " + incubationStartDate);
  }
}

// ============================================================
//  CONTROLE DOS ATUADORES (Relés ativo em LOW)
// ============================================================
void setLamp1(bool on) {
  if (lamp1State == on) return;
  lamp1State = on;
  #if RELAY_ACTIVE_LOW
    digitalWrite(RELAY_LAMP1, on ? LOW : HIGH);
  #else
    digitalWrite(RELAY_LAMP1, on ? HIGH : LOW);
  #endif
  Serial.printf("[RELE] Lampada 1: %s\n", on ? "LIGADA" : "DESLIGADA");
}

void setLamp2(bool on) {
  if (lamp2State == on) return;
  lamp2State = on;
  #if RELAY_ACTIVE_LOW
    digitalWrite(RELAY_LAMP2, on ? LOW : HIGH);
  #else
    digitalWrite(RELAY_LAMP2, on ? HIGH : LOW);
  #endif
  Serial.printf("[RELE] Lampada 2: %s\n", on ? "LIGADA" : "DESLIGADA");
}

void setMotor(bool on) {
  if (motorState == on) return;
  motorState = on;
  #if RELAY_ACTIVE_LOW
    digitalWrite(RELAY_MOTOR, on ? LOW : HIGH);
  #else
    digitalWrite(RELAY_MOTOR, on ? HIGH : LOW);
  #endif
  Serial.printf("[RELE] Motor: %s\n", on ? "LIGADO" : "DESLIGADO");
}

void setFan(bool on) {
  if (fanState == on) return;
  fanState = on;
  #if RELAY_ACTIVE_LOW
    digitalWrite(RELAY_FAN, on ? LOW : HIGH);
  #else
    digitalWrite(RELAY_FAN, on ? HIGH : LOW);
  #endif
  Serial.printf("[RELE] Ventilador: %s\n", on ? "LIGADO" : "DESLIGADO");
}

// ============================================================
//  UTILIDADES
// ============================================================
void conectarWiFi() {
  Serial.print("Conectando ao Wi-Fi: ");
  Serial.println(WIFI_SSID);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  int tentativas = 0;
  while (WiFi.status() != WL_CONNECTED && tentativas < 30) {
    delay(500);
    Serial.print(".");
    tentativas++;
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\nWi-Fi conectado! IP: " + WiFi.localIP().toString());
  } else {
    Serial.println("\nFalha no Wi-Fi. Operando em modo offline.");
    // Em modo offline o controle local continua funcionando
  }
}
