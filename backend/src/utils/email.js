import crypto from 'node:crypto';
import dns from 'node:dns/promises';
import nodemailer from 'nodemailer';
import env from '../config/env.js';
import { ApiError } from './ApiError.js';

const DISPOSABLE_DOMAINS = new Set([
  'mailinator.com',
  'tempmail.com',
  '10minutemail.com',
  'guerrillamail.com',
  'yopmail.com',
  'trashmail.com',
  'throwawaymail.com',
  'fakeinbox.com',
  'sharklasers.com',
]);

// Used only when NODE_ENV === 'test' so integration tests can verify OTP delivery
export const testOtpOutbox = new Map();

let cachedTransporter = null;

function getTransporter() {
  if (!env.smtp.user || !env.smtp.pass) {
    throw new ApiError(
      503,
      'Email service is not configured. Set SMTP_USER and SMTP_PASS.'
    );
  }

  if (!cachedTransporter) {
    cachedTransporter = nodemailer.createTransport({
      host: env.smtp.host,
      port: env.smtp.port,
      secure: env.smtp.port === 465,
      connectionTimeout: 10000,
      greetingTimeout: 10000,
      socketTimeout: 15000,
      auth: {
        user: env.smtp.user,
        pass: env.smtp.pass,
      },
    });
  }
  return cachedTransporter;
}

export async function verifyEmailDomain(email) {
  const domain = email.split('@')[1]?.toLowerCase();
  if (!domain) {
    throw new ApiError(400, 'Please enter a valid email address');
  }

  if (DISPOSABLE_DOMAINS.has(domain)) {
    throw new ApiError(400, 'Disposable email addresses are not allowed');
  }

  if (env.isTest) {
    return;
  }

  try {
    const records = await dns.resolveMx(domain);
    const hasValidMx = Array.isArray(records) && records.some((r) => r.exchange);
    if (!hasValidMx) {
      throw new ApiError(400, 'Please enter a genuine, deliverable email address');
    }
  } catch (err) {
    if (err instanceof ApiError) throw err;
    throw new ApiError(400, 'Please enter a genuine, deliverable email address');
  }
}

export function generateOtp() {
  return crypto.randomInt(100000, 1000000).toString();
}

export function hashOtp(otp) {
  return crypto.createHash('sha256').update(otp).digest('hex');
}

export function verifyOtpHash(otp, expectedHash) {
  if (!expectedHash) return false;
  const candidate = Buffer.from(hashOtp(otp), 'hex');
  const expected = Buffer.from(expectedHash, 'hex');
  if (candidate.length !== expected.length) return false;
  return crypto.timingSafeEqual(candidate, expected);
}

export async function sendOtpEmail({ to, code, purpose }) {
  if (env.isTest) {
    testOtpOutbox.set(`${purpose}:${to}`, code);
    return;
  }

  const isVerify = purpose === 'verify';
  const subject = isVerify
    ? 'Verify your Notee Cue email address'
    : 'Reset your Notee Cue password';
  const heading = isVerify ? 'Verify your email' : 'Reset your password';
  const description = isVerify
    ? 'Use the 6-digit code below to verify your email address and activate your Notee Cue account.'
    : 'Use the 6-digit code below to reset your Notee Cue password.';

  const textBody = `${heading}\n\n${description}\n\nCode: ${code}\n\nThis code expires in 10 minutes. If you did not request this, you can safely ignore this email.`;
  const htmlBody = `
      <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 480px; margin: 0 auto; padding: 24px; color: #17181D;">
        <h2 style="margin: 0 0 12px;">${heading}</h2>
        <p style="margin: 0 0 20px; color: #555761; line-height: 1.5;">${description}</p>
        <div style="background: #17181D; color: #C9FA55; font-size: 28px; font-weight: 700; letter-spacing: 6px; text-align: center; padding: 16px 24px; border-radius: 12px; margin-bottom: 20px;">
          ${code}
        </div>
        <p style="margin: 0; font-size: 13px; color: #858793;">This code expires in 10 minutes. If you did not request this, you can safely ignore this email.</p>
      </div>
    `;

  if (env.gmailWebhookUrl) {
    const res = await fetch(env.gmailWebhookUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        secret: env.gmailWebhookSecret,
        to,
        subject,
        text: textBody,
        html: htmlBody,
      }),
      signal: AbortSignal.timeout(15000),
    });

    if (!res.ok) {
      const errText = await res.text().catch(() => '');
      throw new ApiError(502, `Email delivery failed (${res.status}): ${errText}`);
    }

    const bodyText = await res.text().catch(() => '');
    try {
      const parsed = JSON.parse(bodyText);
      if (parsed && parsed.ok === false) {
        throw new ApiError(502, parsed.error || 'Email delivery failed');
      }
    } catch (e) {
      if (e instanceof ApiError) throw e;
    }
    return;
  }

  if (env.brevoApiKey) {
    const senderRaw = env.smtp.from || env.smtp.user;
    const match = senderRaw.match(/^(.*)<([^>]+)>$/);
    const sender = match
      ? { name: match[1].trim() || 'Notee', email: match[2].trim() }
      : { name: 'Notee', email: senderRaw.trim() };

    const res = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'api-key': env.brevoApiKey,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        sender,
        to: [{ email: to }],
        subject,
        textContent: textBody,
        htmlContent: htmlBody,
      }),
      signal: AbortSignal.timeout(15000),
    });

    if (!res.ok) {
      const errText = await res.text().catch(() => '');
      throw new ApiError(502, `Email delivery failed (${res.status}): ${errText}`);
    }
    return;
  }

  if (env.resendApiKey) {
    const res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.resendApiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: env.smtp.from || 'Notee <onboarding@resend.dev>',
        to: [to],
        subject,
        text: textBody,
        html: htmlBody,
      }),
      signal: AbortSignal.timeout(15000),
    });

    if (!res.ok) {
      const errText = await res.text().catch(() => '');
      throw new ApiError(502, `Email delivery failed (${res.status}): ${errText}`);
    }
    return;
  }

  if (!env.smtp.user || !env.smtp.pass) {
    if (env.nodeEnv !== 'production') {
      console.log(`[DEV OTP] ${purpose} code for ${to}: ${code}`);
      return;
    }
  }

  const transporter = getTransporter();
  await transporter.sendMail({
    from: env.smtp.from || env.smtp.user,
    to,
    subject,
    text: textBody,
    html: htmlBody,
  });
}
