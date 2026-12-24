/**
 * Google Apps Script Web App for Notee Cue OTP Emails (100% Free, HTTPS)
 *
 * Setup:
 * 1. Go to https://script.google.com -> New project.
 * 2. Paste this code and replace SECRET below with a random secret string
 *    (must match GMAIL_WEBHOOK_SECRET on Render).
 * 3. Click Deploy -> New deployment -> Web app:
 *      - Execute as: Me
 *      - Who has access: Anyone
 * 4. Authorize Gmail access and copy the Web App URL into GMAIL_WEBHOOK_URL on Render.
 */

const SECRET = 'CHANGE_THIS_TO_YOUR_RANDOM_SECRET';

function doPost(e) {
  try {
    const data = JSON.parse(e.postData.contents || '{}');
    if (!data.secret || data.secret !== SECRET) {
      return ContentService.createTextOutput(
        JSON.stringify({ ok: false, error: 'Unauthorized' })
      ).setMimeType(ContentService.MimeType.JSON);
    }

    GmailApp.sendEmail(data.to, data.subject, data.text, {
      htmlBody: data.html,
      name: 'Notee Cue',
    });

    return ContentService.createTextOutput(
      JSON.stringify({ ok: true })
    ).setMimeType(ContentService.MimeType.JSON);
  } catch (err) {
    return ContentService.createTextOutput(
      JSON.stringify({ ok: false, error: String(err) })
    ).setMimeType(ContentService.MimeType.JSON);
  }
}
