/**
 * CertiChain — relais d'envoi d'e-mails depuis la boîte Gmail (Google Apps Script).
 * Déployé en « Application Web » (exécuter en tant que moi, accès : tout le monde).
 * Le serveur Render appelle son adresse (variable MAIL_RELAY_URL, jamais publiée dans le dépôt).
 * Quota Gmail gratuit : 100 destinataires par jour.
 */
function doPost(e) {
  try {
    var d = JSON.parse(e.postData.contents);
    if (d.app !== 'certichain' || !d.to || !d.subject || !d.html) {
      return reponse({ ok: false, error: 'requete invalide' });
    }
    MailApp.sendEmail({ to: d.to, subject: d.subject, htmlBody: d.html, name: d.name || 'CertiChain' });
    return reponse({ ok: true, restant: MailApp.getRemainingDailyQuota() });
  } catch (err) {
    return reponse({ ok: false, error: String(err) });
  }
}

function doGet() {
  return reponse({ ok: true, service: 'relais e-mail CertiChain', restant: MailApp.getRemainingDailyQuota() });
}

function reponse(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}
