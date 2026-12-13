/**
 * ============================================================
 * Google Apps Script — Upload de Fotos da Chocadeira
 * ============================================================
 * Projeto Final de Curso (PFC 2) — UNIFESSPA 2026
 * Autor: Frank Fábio Santos da Silva
 * ============================================================
 */

var FOLDER_ID     = '***';
var FIREBASE_HOST = '***';
var FIREBASE_AUTH = '***';

// ============================================================
//  ENDPOINT PRINCIPAL — Recebe POST da ESP32-CAM
// ============================================================
function doPost(e) {
  try {
    var data = JSON.parse(e.postData.contents);
    var dataAtual = Utilities.formatDate(new Date(), "America/Sao_Paulo", "yyyy-MM-dd_HH-mm-ss");
    var filename = "chocadeira_" + dataAtual + ".jpg";

    var decodedFile = Utilities.base64Decode(data.image);
    var blob = Utilities.newBlob(decodedFile, 'image/jpeg', filename);
    var folder = DriveApp.getFolderById(FOLDER_ID);
    var file = folder.createFile(blob);
    file.setSharing(DriveApp.Access.ANYONE_WITH_LINK, DriveApp.Permission.VIEW);

    var fileId  = file.getId();
    // thumbnail?sz=w1200 funciona sem redirect e é compatível com Flutter Image.network()
    var fileUrl = "https://drive.google.com/thumbnail?id=" + fileId + "&sz=w1200";
    Logger.log("Foto salva: " + filename + " → " + fileUrl);

    // Grava no Firebase diretamente
    salvarNoFirebase(fileUrl);

    return ContentService.createTextOutput(JSON.stringify({
      "status": "success", "url": fileUrl
    })).setMimeType(ContentService.MimeType.JSON);

  } catch (error) {
    Logger.log("ERRO doPost: " + error.toString());
    return ContentService.createTextOutput(JSON.stringify({
      "status": "error", "message": error.toString()
    })).setMimeType(ContentService.MimeType.JSON);
  }
}

// ============================================================
//  Grava URL no Firebase via REST API
// ============================================================
function salvarNoFirebase(photoUrl) {
  var timestamp = new Date().getTime();
  var base = "https://" + FIREBASE_HOST;
  var auth = "?auth=" + FIREBASE_AUTH;

  // Atualiza última foto
  var r1 = UrlFetchApp.fetch(base + "/chocadeira/camera/last_photo_url.json" + auth, {
    method: "put",
    contentType: "application/json",
    payload: JSON.stringify(photoUrl),
    muteHttpExceptions: true
  });
  Logger.log("last_photo_url → HTTP " + r1.getResponseCode() + ": " + r1.getContentText());

  UrlFetchApp.fetch(base + "/chocadeira/camera/last_photo_timestamp.json" + auth, {
    method: "put",
    contentType: "application/json",
    payload: JSON.stringify(timestamp),
    muteHttpExceptions: true
  });

  // Adiciona ao histórico
  var r3 = UrlFetchApp.fetch(base + "/chocadeira/photos.json" + auth, {
    method: "post",
    contentType: "application/json",
    payload: JSON.stringify({ "url": photoUrl, "timestamp": timestamp }),
    muteHttpExceptions: true
  });
  Logger.log("photos → HTTP " + r3.getResponseCode() + ": " + r3.getContentText());
}

// ============================================================
//  TESTE — Rode manualmente no editor para verificar Firebase
// ============================================================
function testFirebase() {
  var urlTeste = "https://drive.google.com/uc?export=view&id=TESTE_" + new Date().getTime();
  Logger.log("Testando Firebase com: " + urlTeste);
  salvarNoFirebase(urlTeste);
  Logger.log("Teste concluído. Veja os logs acima.");
}

// ── Health check ───────────────────────────────────────────────
function doGet(e) {
  return ContentService.createTextOutput(
    JSON.stringify({ status: "OK", service: "Chocadeira IoT - Photo Upload" })
  ).setMimeType(ContentService.MimeType.JSON);
}
