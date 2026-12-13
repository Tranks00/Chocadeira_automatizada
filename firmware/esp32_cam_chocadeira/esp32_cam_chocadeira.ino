/**
 * ============================================================
 * CHOCADEIRA INTELIGENTE IoT — Firmware ESP32-CAM
 * ============================================================
 * Projeto Final de Curso (PFC 2) — UNIFESSPA 2026
 * Autor: Frank Fábio Santos da Silva
 *
 * Função: Captura de foto (sensor OV3660) + Upload Google Drive
 *         via Google Apps Script, com URL gravada no Firebase.
 *
 * Módulo: AI-Thinker ESP32-CAM (com OV3660)
 *
 * Dependências:
 *   - Firebase ESP32 Client by mobizt (v4.x)
 *   - esp32 Arduino core >= 2.0
 *
 * v2 (otimização de latência/estabilidade):
 *   - Upload em streaming: base64 gerado em blocos direto do
 *     framebuffer (sem cópias de ~80 KB na RAM).
 *   - Conexão SSL do Firebase é fechada antes do upload
 *     (apenas uma sessão TLS por vez).
 *   - Timeouts em handshake, conexão e leitura.
 *   - Task Watchdog: reinicia sozinha se travar.
 *   - Recuperação automática da câmera e do Wi-Fi.
 *   - Frame sempre atual (CAMERA_GRAB_LATEST).
 *   - Wi-Fi sem modo economia (menor latência).
 *   - Status (camera/status) e heartbeat (camera/last_seen).
 * ============================================================
 */

#include "esp_camera.h"
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <FirebaseESP32.h>
#include <esp_task_wdt.h>

// ── Pinagem AI-Thinker ESP32-CAM ────────────────────────────
#define PWDN_GPIO_NUM     32
#define RESET_GPIO_NUM    -1
#define XCLK_GPIO_NUM      0
#define SIOD_GPIO_NUM     26
#define SIOC_GPIO_NUM     27
#define Y9_GPIO_NUM       35
#define Y8_GPIO_NUM       34
#define Y7_GPIO_NUM       39
#define Y6_GPIO_NUM       36
#define Y5_GPIO_NUM       21
#define Y4_GPIO_NUM       19
#define Y3_GPIO_NUM       18
#define Y2_GPIO_NUM        5
#define VSYNC_GPIO_NUM    25
#define HREF_GPIO_NUM     23
#define PCLK_GPIO_NUM     22

// ── Configurações ────────────────────────────────────────────
#define WIFI_SSID         "***"
#define WIFI_PASSWORD     "***"
#define FIREBASE_HOST     "***"
#define FIREBASE_AUTH     "***"

// ── Configurações Google Apps Script ────────────────────────
// URL completa (referência):
// ***
#define GOOGLE_SCRIPT_HOST "script.google.com"
#define GOOGLE_SCRIPT_PATH "***"

// Mantido para referência (não mais usado)
// #define IMGBB_API_KEY     "SUA_CHAVE_IMGBB_AQUI"

// ── Caminhos Firebase ────────────────────────────────────────
#define PATH_CAMERA        "/chocadeira/camera"
#define PATH_REQUEST       "/chocadeira/camera/request_photo"
#define PATH_STATUS        "/chocadeira/camera/status"
#define PATH_LAST_SEEN     "/chocadeira/camera/last_seen"

// ── Tempos / limites ─────────────────────────────────────────
#define WDT_TIMEOUT_S            60       // reinicia se o loop travar por 60 s
#define POLL_INTERVAL_MS         1000     // checa pedido de foto a cada 1 s
#define HEARTBEAT_INTERVAL_MS    60000    // last_seen a cada 60 s
#define SSL_HANDSHAKE_TIMEOUT_S  15       // o Google encerra handshakes lentos (~15 s) com EOF
#define TCP_CONNECT_TIMEOUT_MS   10000
#define CONNECT_ATTEMPTS         3
#define HTTP_RESPONSE_TIMEOUT_MS 30000    // Apps Script costuma levar 3–10 s
#define WIFI_LOST_RESTART_MS     60000    // sem Wi-Fi por 60 s → reinicia
#define PREVENTIVE_RESTART_MS    (12UL * 60UL * 60UL * 1000UL)  // 12 h
#define MAX_CAMERA_FAILS         3

FirebaseData fbData;
FirebaseConfig fbConfig;
FirebaseAuth fbAuth;

unsigned long lastPoll       = 0;
unsigned long lastHeartbeat  = 0;
unsigned long wifiLostSince  = 0;
int           cameraFails    = 0;

// Protótipos
bool inicializarCamera();
bool capturarEEnviarFoto();
void configurarWatchdog();
void conectarWiFi();
void logMemoria(const char* etapa);

// ============================================================
//  SETUP
// ============================================================
void setup() {
  Serial.begin(115200);

  // Imprime logo no início antes de qualquer crash
  Serial.println("\n\n--- INICIALIZANDO ESP32-CAM ---");
  if (psramFound()) {
    Serial.println("-> PSRAM ATIVADO COM SUCESSO!");
  } else {
    Serial.println("-> ALERTA CRÍTICO: PSRAM NÃO DETECTADO!");
  }
  Serial.println("-------------------------------\n");

  Serial.println("ESP32-CAM Chocadeira — Iniciando...");

  configurarWatchdog();

  // Inicializa câmera (se falhar, reinicia a placa)
  if (!inicializarCamera()) {
    Serial.println("Câmera falhou na inicialização. Reiniciando em 3 s...");
    delay(3000);
    ESP.restart();
  }

  // Conecta Wi-Fi (sem modo economia → menor latência)
  conectarWiFi();

  // Inicializa Firebase
  fbConfig.host = FIREBASE_HOST;
  fbConfig.signer.tokens.legacy_token = FIREBASE_AUTH;
  fbConfig.timeout.serverResponse   = 10 * 1000;
  fbConfig.timeout.socketConnection = 10 * 1000;

  Firebase.begin(&fbConfig, &fbAuth);
  Firebase.reconnectWiFi(true);

  // Configura NTP para timestamps
  configTime(-3 * 3600, 0, "pool.ntp.org");

  // Sinaliza que a câmera está online
  Firebase.setString(fbData, PATH_STATUS, "pronta");
  Firebase.setTimestamp(fbData, PATH_LAST_SEEN);
  lastHeartbeat = millis();

  logMemoria("setup");
  Serial.println("ESP32-CAM pronto. Monitorando Firebase...");
}

// ============================================================
//  LOOP
// ============================================================
void loop() {
  esp_task_wdt_reset();

  // ── Verifica Wi-Fi ────────────────────────────────────────
  if (WiFi.status() != WL_CONNECTED) {
    if (wifiLostSince == 0) {
      wifiLostSince = millis();
      Serial.println("Wi-Fi caiu. Tentando reconectar...");
      WiFi.reconnect();
    }
    if (millis() - wifiLostSince > WIFI_LOST_RESTART_MS) {
      Serial.println("Sem Wi-Fi por muito tempo. Reiniciando...");
      ESP.restart();
    }
    delay(500);
    return;
  }
  if (wifiLostSince != 0) {
    Serial.println("Wi-Fi reconectado.");
    wifiLostSince = 0;
  }

  if (!Firebase.ready()) {
    delay(500);
    return;
  }

  unsigned long agora = millis();

  // ── Monitora o pedido de foto ─────────────────────────────
  if (agora - lastPoll >= POLL_INTERVAL_MS) {
    lastPoll = agora;

    bool requestPhoto = false;
    if (Firebase.getBool(fbData, PATH_REQUEST)) {
      requestPhoto = fbData.boolData();
    }

    if (requestPhoto) {
      Serial.println("\n=== Solicitação de foto recebida! ===");

      // Reseta o pedido e atualiza o status numa única requisição
      FirebaseJson json;
      json.set("request_photo", false);
      json.set("status", "capturando");
      Firebase.updateNode(fbData, PATH_CAMERA, json);

      bool ok = capturarEEnviarFoto();

      // A conexão do Firebase foi fechada para o upload;
      // a biblioteca reabre automaticamente aqui.
      Firebase.setString(fbData, PATH_STATUS, ok ? "ok" : "erro");
      lastHeartbeat = 0;  // força heartbeat logo em seguida
    }
  }

  // ── Heartbeat (app sabe se a câmera está online) ──────────
  if (millis() - lastHeartbeat >= HEARTBEAT_INTERVAL_MS) {
    lastHeartbeat = millis();
    Firebase.setTimestamp(fbData, PATH_LAST_SEEN);
  }

  // ── Reinício preventivo (limpa fragmentação de memória) ───
  if (millis() > PREVENTIVE_RESTART_MS) {
    Serial.println("Reinício preventivo (12 h de funcionamento)...");
    Firebase.setString(fbData, PATH_STATUS, "reiniciando");
    delay(200);
    ESP.restart();
  }

  delay(50);
}


// ============================================================
//  CAPTURA E UPLOAD — Google Apps Script (streaming)
// ============================================================
// Escreve todos os bytes no socket, tolerando escritas parciais.
static bool escreverTudo(WiFiClientSecure& client, const uint8_t* data, size_t len) {
  size_t enviado = 0;
  unsigned long inicio = millis();
  while (enviado < len) {
    if (!client.connected()) return false;
    size_t n = client.write(data + enviado, len - enviado);
    if (n > 0) {
      enviado += n;
      inicio = millis();
    } else {
      if (millis() - inicio > 10000) return false;  // 10 s sem progresso
      delay(5);
    }
    esp_task_wdt_reset();
  }
  return true;
}

// Reconecta o Wi-Fi do zero (usado antes da última tentativa).
static void reconectarWiFiRapido() {
  Serial.println("  Reconectando Wi-Fi antes da última tentativa...");
  WiFi.disconnect(false);
  delay(200);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  unsigned long inicio = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - inicio < 10000) {
    esp_task_wdt_reset();
    delay(100);
  }
  Serial.printf("  Wi-Fi %s (RSSI %d dBm)\n",
                WiFi.status() == WL_CONNECTED ? "reconectado" : "NÃO reconectou", WiFi.RSSI());
}

// Envia o JPEG (já copiado para a PSRAM) ao Apps Script em streaming.
static bool enviarFoto(const uint8_t* foto, size_t fotoLen, unsigned long t0, unsigned long tCaptura) {
  // ── 2. Libera a sessão SSL do Firebase (só 1 TLS por vez) ─
  fbData.stopWiFiClient();
  logMemoria("antes do upload");

  // ── 3. Conecta ao Apps Script com timeouts e novas tentativas ─
  WiFiClientSecure client;
  client.setInsecure();
  client.setHandshakeTimeout(SSL_HANDSHAKE_TIMEOUT_S);

  bool conectado = false;
  for (int tentativa = 1; tentativa <= CONNECT_ATTEMPTS && !conectado; tentativa++) {
    esp_task_wdt_reset();

    if (tentativa == CONNECT_ATTEMPTS) {
      reconectarWiFiRapido();
    }

    // DNS separado para diagnosticar onde falha
    IPAddress ip;
    unsigned long tDns = millis();
    if (!WiFi.hostByName(GOOGLE_SCRIPT_HOST, ip)) {
      Serial.printf("  Tentativa %d: falha no DNS (%lu ms)\n", tentativa, millis() - tDns);
      delay(1000);
      continue;
    }
    Serial.printf("  Tentativa %d: DNS %s (%lu ms) | RSSI %d dBm\n",
                  tentativa, ip.toString().c_str(), millis() - tDns, WiFi.RSSI());

    unsigned long tConn = millis();
    esp_task_wdt_reset();
    if (client.connect(GOOGLE_SCRIPT_HOST, 443, TCP_CONNECT_TIMEOUT_MS)) {
      conectado = true;
      break;
    }

    char erroSsl[128] = {0};
    int codErro = client.lastError(erroSsl, sizeof(erroSsl));
    Serial.printf("  Tentativa %d: conexão falhou após %lu ms | SSL %d: %s\n",
                  tentativa, millis() - tConn, codErro, erroSsl);
    client.stop();
    logMemoria("falha conexão");
    delay(1000);
  }

  if (!conectado) {
    Serial.println("ERRO: não conectou ao Google após todas as tentativas.");
    return false;
  }
  unsigned long tConexao = millis();
  Serial.printf("[%lu ms] Conectado ao Google (conexão+handshake %lu ms)\n",
                tConexao - t0, tConexao - tCaptura);

  // ── 4. Envia cabeçalho HTTP ───────────────────────────────
  const char* prefixo = "{\"image\":\"";
  const char* sufixo  = "\"}";
  size_t b64Len = ((fotoLen + 2) / 3) * 4;
  size_t contentLength = strlen(prefixo) + b64Len + strlen(sufixo);

  String header;
  header.reserve(320);
  header  = "POST " GOOGLE_SCRIPT_PATH " HTTP/1.1\r\n";
  header += "Host: " GOOGLE_SCRIPT_HOST "\r\n";
  header += "Content-Type: application/json\r\n";
  header += "Content-Length: " + String(contentLength) + "\r\n";
  header += "Connection: close\r\n\r\n";

  bool ok = escreverTudo(client, (const uint8_t*)header.c_str(), header.length());
  ok = ok && escreverTudo(client, (const uint8_t*)prefixo, strlen(prefixo));

  // ── 5. Base64 em blocos ───────────────────────────────────
  // 3072 bytes de entrada → 4096 caracteres de saída por bloco.
  static const char b64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  static char saida[4096];
  const size_t BLOCO = 3072;  // múltiplo de 3 → sem padding no meio

  const uint8_t* d = foto;
  size_t total = fotoLen;
  for (size_t pos = 0; ok && pos < total; pos += BLOCO) {
    size_t n = (total - pos < BLOCO) ? (total - pos) : BLOCO;
    size_t j = 0;
    size_t i = 0;
    while (i + 3 <= n) {
      uint32_t t = ((uint32_t)d[pos + i] << 16) | ((uint32_t)d[pos + i + 1] << 8) | d[pos + i + 2];
      saida[j++] = b64[(t >> 18) & 0x3F];
      saida[j++] = b64[(t >> 12) & 0x3F];
      saida[j++] = b64[(t >>  6) & 0x3F];
      saida[j++] = b64[ t        & 0x3F];
      i += 3;
    }
    size_t resto = n - i;  // só acontece no último bloco
    if (resto == 1) {
      uint32_t t = (uint32_t)d[pos + i] << 16;
      saida[j++] = b64[(t >> 18) & 0x3F];
      saida[j++] = b64[(t >> 12) & 0x3F];
      saida[j++] = '=';
      saida[j++] = '=';
    } else if (resto == 2) {
      uint32_t t = ((uint32_t)d[pos + i] << 16) | ((uint32_t)d[pos + i + 1] << 8);
      saida[j++] = b64[(t >> 18) & 0x3F];
      saida[j++] = b64[(t >> 12) & 0x3F];
      saida[j++] = b64[(t >>  6) & 0x3F];
      saida[j++] = '=';
    }
    ok = escreverTudo(client, (const uint8_t*)saida, j);
  }

  ok = ok && escreverTudo(client, (const uint8_t*)sufixo, strlen(sufixo));

  if (!ok) {
    Serial.println("ERRO: falha ao enviar dados ao Google.");
    client.stop();
    return false;
  }
  unsigned long tEnvio = millis();
  Serial.printf("[%lu ms] Upload enviado (%u bytes em %lu ms). Aguardando Apps Script...\n",
                tEnvio - t0, (unsigned)contentLength, tEnvio - tConexao);

  // ── 6. Lê apenas a linha de status da resposta ────────────
  int httpCode = -1;
  unsigned long inicioEspera = millis();
  while (client.connected() && !client.available()) {
    if (millis() - inicioEspera > HTTP_RESPONSE_TIMEOUT_MS) break;
    esp_task_wdt_reset();
    delay(20);
  }
  if (client.available()) {
    String statusLine = client.readStringUntil('\n');  // ex.: "HTTP/1.1 302 Found"
    int sp = statusLine.indexOf(' ');
    if (sp > 0) httpCode = statusLine.substring(sp + 1, sp + 4).toInt();
  }
  client.stop();

  unsigned long tFim = millis();
  Serial.printf("[%lu ms] Resposta HTTP %d (Apps Script levou %lu ms)\n",
                tFim - t0, httpCode, tFim - tEnvio);
  logMemoria("após upload");

  if (httpCode == 200 || httpCode == 302 || httpCode == 301) {
    // 302 = script executou → foto salva no Drive e URL no Firebase
    Serial.println("Foto enviada com sucesso!");
    return true;
  }
  if (httpCode == -1) {
    // Timeout na leitura: o script pode ter executado mesmo assim.
    Serial.println("Aviso: sem resposta a tempo. A foto pode ter sido salva — verifique o app.");
    return false;
  }
  Serial.printf("ERRO HTTP: %d\n", httpCode);
  return false;
}

bool capturarEEnviarFoto() {
  unsigned long t0 = millis();

  // ── 1. Captura ────────────────────────────────────────────
  camera_fb_t* fb = esp_camera_fb_get();
  if (!fb) {
    Serial.println("ERRO: esp_camera_fb_get() falhou. Reinicializando câmera...");
    esp_camera_deinit();
    delay(200);
    if (inicializarCamera()) {
      fb = esp_camera_fb_get();
    }
  }
  if (!fb) {
    cameraFails++;
    Serial.printf("ERRO: captura falhou (%d/%d)\n", cameraFails, MAX_CAMERA_FAILS);
    if (cameraFails >= MAX_CAMERA_FAILS) {
      Serial.println("Muitas falhas de câmera. Reiniciando placa...");
      Firebase.setString(fbData, PATH_STATUS, "reiniciando");
      delay(200);
      ESP.restart();
    }
    return false;
  }
  cameraFails = 0;
  unsigned long tCaptura = millis();
  Serial.printf("[%lu ms] Foto capturada: %u bytes (JPEG)\n", tCaptura - t0, fb->len);

  // ── 1b. Copia a foto para a PSRAM e DESLIGA a câmera ──────
  // Durante o envio, o clock de 20 MHz e o DMA da câmera ficam
  // parados: menos interferência no rádio Wi-Fi, menos consumo
  // e menos calor (importante dentro da chocadeira).
  size_t fotoLen = fb->len;
  uint8_t* foto = (uint8_t*)ps_malloc(fotoLen);
  if (!foto) foto = (uint8_t*)malloc(fotoLen);
  if (!foto) {
    Serial.println("ERRO: sem memória para copiar a foto.");
    esp_camera_fb_return(fb);
    return false;
  }
  memcpy(foto, fb->buf, fotoLen);
  esp_camera_fb_return(fb);
  esp_camera_deinit();
  Serial.println("Câmera desligada durante o envio.");

  bool ok = enviarFoto(foto, fotoLen, t0, tCaptura);
  free(foto);

  // ── 7. Religa a câmera para a próxima foto ────────────────
  esp_task_wdt_reset();
  if (!inicializarCamera()) {
    Serial.println("ERRO: câmera não religou. Reiniciando placa...");
    Firebase.setString(fbData, PATH_STATUS, "reiniciando");
    delay(200);
    ESP.restart();
  }
  return ok;
}


// ============================================================
//  WATCHDOG
// ============================================================
void configurarWatchdog() {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
  esp_task_wdt_config_t cfg = {
    .timeout_ms     = WDT_TIMEOUT_S * 1000,
    .idle_core_mask = 0,
    .trigger_panic  = true
  };
  if (esp_task_wdt_reconfigure(&cfg) != ESP_OK) {
    esp_task_wdt_init(&cfg);
  }
#else
  esp_task_wdt_init(WDT_TIMEOUT_S, true);
#endif
  esp_task_wdt_add(NULL);  // monitora a task do loop()
  Serial.printf("Watchdog ativo (%d s).\n", WDT_TIMEOUT_S);
}


// ============================================================
//  WI-FI
// ============================================================
void conectarWiFi() {
  WiFi.mode(WIFI_STA);
  WiFi.setSleep(false);         // sem modem sleep → respostas mais rápidas
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Conectando Wi-Fi");

  unsigned long inicio = millis();
  while (WiFi.status() != WL_CONNECTED) {
    if (millis() - inicio > 30000) {
      Serial.println("\nWi-Fi não conectou em 30 s. Reiniciando...");
      ESP.restart();
    }
    esp_task_wdt_reset();
    delay(500); Serial.print(".");
  }
  Serial.println("\nWi-Fi OK! IP: " + WiFi.localIP().toString() +
                 "  RSSI: " + String(WiFi.RSSI()) + " dBm");
}


// ============================================================
//  DIAGNÓSTICO DE MEMÓRIA
// ============================================================
void logMemoria(const char* etapa) {
  Serial.printf("[MEM %s] heap livre: %u | maior bloco interno: %u | PSRAM livre: %u\n",
                etapa,
                ESP.getFreeHeap(),
                heap_caps_get_largest_free_block(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT),
                ESP.getFreePsram());
}


// ============================================================
//  INICIALIZAÇÃO DA CÂMERA
// ============================================================
bool inicializarCamera() {
  camera_config_t config;
  config.ledc_channel = LEDC_CHANNEL_0;
  config.ledc_timer   = LEDC_TIMER_0;
  config.pin_d0       = Y2_GPIO_NUM;
  config.pin_d1       = Y3_GPIO_NUM;
  config.pin_d2       = Y4_GPIO_NUM;
  config.pin_d3       = Y5_GPIO_NUM;
  config.pin_d4       = Y6_GPIO_NUM;
  config.pin_d5       = Y7_GPIO_NUM;
  config.pin_d6       = Y8_GPIO_NUM;
  config.pin_d7       = Y9_GPIO_NUM;
  config.pin_xclk     = XCLK_GPIO_NUM;
  config.pin_pclk     = PCLK_GPIO_NUM;
  config.pin_vsync    = VSYNC_GPIO_NUM;
  config.pin_href     = HREF_GPIO_NUM;
  config.pin_sscb_sda = SIOD_GPIO_NUM;
  config.pin_sscb_scl = SIOC_GPIO_NUM;
  config.pin_pwdn     = PWDN_GPIO_NUM;
  config.pin_reset    = RESET_GPIO_NUM;
  config.xclk_freq_hz = 20000000;
  config.pixel_format = PIXFORMAT_JPEG;

  // Configuração de qualidade para sensor OV3660
  if (psramFound()) {
    config.frame_size   = FRAMESIZE_SVGA;   // 800x600
    config.jpeg_quality = 12;               // 0-63; menor = melhor qualidade
    config.fb_count     = 2;
    config.fb_location  = CAMERA_FB_IN_PSRAM;
    config.grab_mode    = CAMERA_GRAB_LATEST;  // sempre o frame mais recente
  } else {
    config.frame_size   = FRAMESIZE_VGA;    // 640x480
    config.jpeg_quality = 20;
    config.fb_count     = 1;
    config.fb_location  = CAMERA_FB_IN_DRAM;
    config.grab_mode    = CAMERA_GRAB_WHEN_EMPTY;
  }

  esp_err_t err = esp_camera_init(&config);
  if (err != ESP_OK) {
    Serial.printf("ERRO: Câmera não inicializada (0x%x)\n", err);
    return false;
  }

  // Ajustes do sensor OV3660 para ambiente interno com luz artificial
  sensor_t* s = esp_camera_sensor_get();
  if (!s) return false;

  // Corrigir orientação da câmera montada de ponta-cabeça
  s->set_vflip(s, 1);           // Inverte a imagem verticalmente
  s->set_hmirror(s, 1);         // Espelha a imagem horizontalmente

  s->set_brightness(s, 1);      // -2 a 2 (1 = um pouco mais brilhante)
  s->set_contrast(s, 1);        // -2 a 2
  s->set_saturation(s, 0);      // -2 a 2
  s->set_whitebal(s, 1);        // Balanço de branco automático
  s->set_awb_gain(s, 1);
  s->set_wb_mode(s, 2);         // 2 = Fluorescente (similar à iluminação de lâmpadas)
  s->set_exposure_ctrl(s, 1);   // Exposição automática
  s->set_aec2(s, 0);
  s->set_gain_ctrl(s, 1);       // Ganho automático
  s->set_agc_gain(s, 0);
  s->set_gainceiling(s, (gainceiling_t)0);
  s->set_bpc(s, 0);
  s->set_wpc(s, 1);
  s->set_raw_gma(s, 1);
  s->set_lenc(s, 1);

  Serial.println("Câmera OV3660 inicializada com sucesso.");
  return true;
}
