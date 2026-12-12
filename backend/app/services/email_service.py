import html
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.utils import formataddr
from typing import Optional

from starlette.concurrency import run_in_threadpool

from app.core.config import settings
from app.services.system_monitor import record_server_error


def _build_otp_email_content(
    code: str,
    purpose: str,
    user_name: Optional[str] = None,
) -> tuple[str, str, str]:
    """Menyusun subject, plain text, dan HTML email OTP bertema FinChat."""
    expire_minutes = max(1, int(settings.OTP_EXPIRE_MINUTES or 10))
    safe_name = html.escape((user_name or "Pengguna FinChat").strip() or "Pengguna FinChat")
    safe_code = html.escape(code)

    if purpose == "reset_password":
        subject = f"[{settings.SMTP_FROM_NAME}] Kode OTP Reset Password Anda"
        heading = "Reset Password Akun FinChat"
        intro = (
            "Kami menerima permintaan untuk mengatur ulang password akun FinChat Anda. "
            "Masukkan kode OTP 6 digit di bawah ini pada aplikasi untuk melanjutkan:"
        )
        footer_note = (
            "Jika Anda tidak merasa meminta reset password, abaikan email ini. "
            "Password akun Anda tetap aman."
        )
    elif purpose == "change_email":
        subject = f"[{settings.SMTP_FROM_NAME}] Kode OTP Perubahan Email"
        heading = "Konfirmasi Perubahan Email FinChat"
        intro = (
            "Kami menerima permintaan untuk mengganti alamat email akun FinChat Anda ke email ini. "
            "Masukkan kode OTP 6 digit di bawah ini pada aplikasi untuk mengonfirmasi perubahan:"
        )
        footer_note = (
            "Jika Anda tidak merasa meminta perubahan email, silakan abaikan email ini."
        )
    else:
        subject = f"[{settings.SMTP_FROM_NAME}] Kode Verifikasi Email Anda"
        heading = "Verifikasi Email Akun FinChat"
        intro = (
            "Terima kasih telah mendaftar di FinChat. "
            "Masukkan kode OTP 6 digit berikut pada aplikasi untuk mengaktifkan akun Anda:"
        )
        footer_note = (
            "Jika Anda tidak merasa mendaftar di FinChat, silakan abaikan email ini."
        )

    plain_body = (
        f"Halo {user_name or 'Pengguna FinChat'},\n\n"
        f"{heading}\n\n"
        f"{intro}\n\n"
        f"Kode OTP: {code}\n"
        f"Berlaku selama: {expire_minutes} menit.\n\n"
        f"Jangan bagikan kode ini kepada siapa pun.\n"
        f"{footer_note}\n\n"
        f"— Tim {settings.SMTP_FROM_NAME}"
    )

    html_body = f"""<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>{html.escape(subject)}</title>
</head>
<body style="margin:0;padding:0;background-color:#F8FAFC;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;color:#0F172A;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:28px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:520px;background-color:#FFFFFF;border-radius:20px;border:1px solid #E2E8F0;overflow:hidden;">
          <tr>
            <td style="background:linear-gradient(135deg,#5B4DFF 0%,#7417F6 100%);padding:26px 28px;text-align:center;">
              <div style="font-size:24px;font-weight:800;color:#FFFFFF;letter-spacing:-0.4px;">FinChat</div>
              <div style="font-size:12px;color:#E0E7FF;margin-top:4px;font-weight:600;">Laporan Keuangan Cerdas</div>
            </td>
          </tr>
          <tr>
            <td style="padding:28px;">
              <h2 style="margin:0 0 12px 0;font-size:19px;font-weight:800;color:#0F172A;">{html.escape(heading)}</h2>
              <p style="margin:0 0 12px 0;font-size:14px;line-height:1.6;color:#334155;">Halo <strong>{safe_name}</strong>,</p>
              <p style="margin:0 0 22px 0;font-size:14px;line-height:1.6;color:#475569;">{html.escape(intro)}</p>
              <div style="background-color:#EEF2FF;border:1.5px dashed #5B4DFF;border-radius:16px;padding:20px 16px;text-align:center;margin-bottom:20px;">
                <div style="font-size:11px;font-weight:700;text-transform:uppercase;letter-spacing:1.2px;color:#4F46E5;margin-bottom:8px;">Kode Verifikasi OTP</div>
                <div style="font-size:34px;font-weight:900;letter-spacing:10px;color:#1E1B4B;font-family:'Courier New',Courier,monospace;">{safe_code}</div>
                <div style="font-size:12px;color:#64748B;margin-top:10px;">Berlaku selama <strong>{expire_minutes} menit</strong></div>
              </div>
              <p style="margin:0 0 10px 0;font-size:12.5px;line-height:1.5;color:#EF4444;font-weight:600;">
                Demi keamanan akun Anda, jangan pernah membagikan kode OTP ini kepada siapa pun.
              </p>
              <p style="margin:0;font-size:12.5px;line-height:1.6;color:#64748B;">{html.escape(footer_note)}</p>
            </td>
          </tr>
          <tr>
            <td style="background-color:#F8FAFC;border-top:1px solid #E2E8F0;padding:16px 28px;text-align:center;font-size:11.5px;color:#94A3B8;">
              Email ini dikirim otomatis oleh sistem {html.escape(settings.SMTP_FROM_NAME)}. Mohon tidak membalas email ini.
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>"""

    return subject, plain_body, html_body


def _send_smtp_email_sync(
    to_email: str,
    subject: str,
    plain_body: str,
    html_body: str,
) -> bool:
    smtp_host = (settings.SMTP_HOST or "smtp.gmail.com").strip()
    smtp_port = int(settings.SMTP_PORT or 587)
    smtp_user = (settings.SMTP_USER or "").strip()
    smtp_password = (settings.SMTP_PASSWORD or "").replace(" ", "").strip()
    from_name = (settings.SMTP_FROM_NAME or "FinChat").strip()

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = formataddr((from_name, smtp_user))
    msg["To"] = to_email

    msg.attach(MIMEText(plain_body, "plain", "utf-8"))
    msg.attach(MIMEText(html_body, "html", "utf-8"))

    with smtplib.SMTP(smtp_host, smtp_port, timeout=10) as server:
        server.ehlo()
        server.starttls()
        server.ehlo()
        server.login(smtp_user, smtp_password)
        server.sendmail(smtp_user, [to_email], msg.as_string())

    return True


async def send_otp_email(
    to_email: str,
    code: str,
    purpose: str,
    user_name: Optional[str] = None,
) -> bool:
    """Mengirim email OTP 6 digit lewat SMTP di threadpool tanpa memblokir event loop."""
    smtp_user = (settings.SMTP_USER or "").strip()
    smtp_password = (settings.SMTP_PASSWORD or "").strip()
    smtp_configured = bool(smtp_user and smtp_password)

    if settings.DEBUG or not smtp_configured:
        print(f"[OTP] email={to_email} purpose={purpose} code={code}")

    if not smtp_configured:
        print(
            "[EmailService] SMTP_USER/SMTP_PASSWORD belum diisi di backend/.env. "
            "Pengiriman email dilewati (gunakan kode OTP dari log console di atas)."
        )
        return False

    subject, plain_body, html_body = _build_otp_email_content(
        code=code,
        purpose=purpose,
        user_name=user_name,
    )

    try:
        return await run_in_threadpool(
            _send_smtp_email_sync,
            to_email,
            subject,
            plain_body,
            html_body,
        )
    except Exception as exc:
        print(f"[EmailService Warning] Gagal mengirim email OTP ke {to_email}: {exc}")
        record_server_error(
            source="SMTP",
            endpoint="SMTP/send_otp_email",
            message=f"Gagal mengirim email OTP ({purpose}): {type(exc).__name__}: {exc}",
        )
        return False
