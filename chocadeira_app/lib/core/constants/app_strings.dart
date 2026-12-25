/// Constantes de texto do aplicativo
class AppStrings {
  AppStrings._();

  static const String appName = 'Chocadeira Automatizada';
  static const String appSubtitle = 'Monitoramento IoT em tempo real';

  // ── Navegação ─────────────────────────────────────────────────────────
  static const String navDashboard  = 'Painel';
  static const String navCharts     = 'Gráficos';
  static const String navCamera     = 'Câmera';
  static const String navAlerts     = 'Alertas';
  static const String navSettings   = 'Config.';

  // ── Dashboard ─────────────────────────────────────────────────────────
  static const String temperature    = 'Temperatura';
  static const String humidity       = 'Umidade';
  static const String incubationDay  = 'Dia de Incubação';
  static const String daysOf21       = 'dias de 23';
  static const String actuators      = 'Atuadores (Comando)';
  static const String lamp1          = 'Lâmpada 1';
  static const String lamp2          = 'Lâmpada 2';
  static const String fan            = 'Ventilador';
  static const String motor          = 'Motor';
  static const String lastPhoto      = 'Última Foto';
  static const String requestPhoto   = 'Solicitar Foto';
  static const String statusOn       = 'LIGADO';
  static const String statusOff      = 'DESLIGADO';
  static const String statusNormal   = 'NORMAL';
  static const String statusWarning  = 'ATENÇÃO';
  static const String statusCritical = 'CRÍTICO';
  static const String offline        = 'Dispositivo Offline';

  // ── Gráficos ──────────────────────────────────────────────────────────
  static const String chartTitle       = 'Histórico Climático';
  static const String chartTemp        = 'Temperatura (°C)';
  static const String chartHumidity    = 'Umidade (%)';
  static const String period24h        = '24h';
  static const String period7d         = '7 dias';
  static const String periodAll        = '23 dias';
  static const String idealRange       = 'Faixa ideal';

  // ── Câmera ────────────────────────────────────────────────────────────
  static const String cameraTitle      = 'Câmera Remota';
  static const String noPhotoYet       = 'Nenhuma foto disponível';
  static const String photoLocked      = 'Trava ativa: temperatura acima de 37,8°C';
  static const String photoRequested   = 'Foto solicitada ao dispositivo...';
  static const String photoHistory     = 'Histórico de Fotos';

  // ── Alertas ───────────────────────────────────────────────────────────
  static const String alertsTitle      = 'Alertas';
  static const String noAlerts         = 'Nenhum alerta ativo';
  static const String alertTempCrit    = 'Temperatura Crítica';
  static const String alertHumLow      = 'Umidade Baixa — Reabastecer bandeja';
  static const String alertRotSkip     = 'Rolagem não executada';
  static const String alertConnLost    = 'Dispositivo offline';
  static const String alertDay19       = 'Após o dia 23, a rolagem para automaticamente';

  // ── Configurações ─────────────────────────────────────────────────────
  static const String settingsTitle    = 'Configurações';
  static const String tempMin          = 'Temperatura Mínima (°C)';
  static const String tempMax          = 'Temperatura Máxima (°C)';
  static const String humidityTarget   = 'Umidade Alvo (%)';
  static const String rotationInterval = 'Intervalo de Rolagem (horas)';
  static const String startDate        = 'Data de Início da Incubação';
  static const String saveSettings     = 'Salvar Configurações';
  static const String deviceInfo       = 'Informações do Dispositivo';
}
