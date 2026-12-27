// Google E-Tablonuzda Uzantılar -> Apps Script bölümüne yapıştırın.
// Dağıt -> Yeni dağıtım -> Web uygulaması -> Erişim: Herkes olarak yayınlayın.
// Oluşan URL'yi uygulamadaki Profil / Ayarlar -> Apps Script Köprüsü alanına yapıştırın.
function doGet() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var out = {};
  ss.getSheets().forEach(function(sh) {
    var vals = sh.getDataRange().getDisplayValues();
    if (vals.length > 3) {
      out[sh.getName().trim()] = vals;
    }
  });
  return ContentService
    .createTextOutput(JSON.stringify({ ok: true, updatedAt: new Date().toISOString(), sheets: out }))
    .setMimeType(ContentService.MimeType.JSON);
}
