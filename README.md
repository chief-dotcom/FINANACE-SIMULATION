# BRIOGENT GROUP: front end + backend in one package

This folder is the whole system. **One program serves both the web app and the API from one address**, so you deploy once and open one link.

```
static/index.html   the web app (what people see)
app/                the server: sign-in, roles, accounting rules, audit trail, files, email, M-Pesa inbox
render.yaml         one-click deploy settings for Render
Dockerfile          how the server is packaged
tests/              39 automated tests
```

## Deploy on Render with Supabase (recommended, about 20 minutes)

Render runs the program. Supabase keeps the data. (Supabase cannot run this program itself; it is a database service.)

**1. Create the database on Supabase**
1. supabase.com → **New project**. Choose a region near your Render region. Set a strong database password and save it.
2. When the project is ready, click **Connect** → **Session pooler** and copy the connection string. It looks like
   `postgresql://postgres.abcdefgh:[YOUR-PASSWORD]@aws-0-xx.pooler.supabase.com:5432/postgres`
3. Replace `[YOUR-PASSWORD]` with your password. If it contains symbols, encode them (`@` becomes `%40`, `#` becomes `%23`, `/` becomes `%2F`).

The server creates its own tables (all start with `briogent_`) the first time it starts and **locks them against Supabase's public API automatically** (row-level security with no policies), so the public "anon" key cannot read or change company data. Do not paste your Supabase anon or service-role keys anywhere; this app does not use them.

**2. Put the code on GitHub**
Create a **private** repository and upload everything in this folder (the GitHub website lets you drag and drop files). Do not upload a `.env` file.

**3. Deploy on Render**
1. render.com → **New** → **Blueprint** → choose your repository. Render reads `render.yaml`.
2. When asked for `DATABASE_URL`, paste your Supabase connection string. The secret keys are generated for you.
3. Click **Apply** and wait for the first build.
4. Open your `https://….onrender.com` address. The first visit asks you to **create the administrator**; that also loads the standard Kenyan chart of accounts. Add everyone else in **Admin Console → Users and roles**.
5. Under the service's **Environment**, add `BRIOGENT_BASE_URL` with your address (for example `https://briogent.onrender.com`). Emailed links need it.

HTTPS is provided by Render. For your own domain, add it under **Settings → Custom Domains**.

**Free plans:** a free Render service sleeps when idle and takes up to a minute to wake, and free Supabase projects can pause after a period of inactivity. Fine for trying it out. For real use choose paid plans so it is always on and Supabase keeps automatic backups.

## What the server enforces (the browser cannot bypass any of this)
- **Sign-in:** emails and bcrypt-hashed passwords (10+ characters, upper and lower case, a number). Five wrong attempts block that email and address for 15 minutes. Changing or resetting a password, or disabling a user, signs them out everywhere immediately.
- **Roles:** `admin` everything · `manager` finance, payroll and HR · `staff` drafts and requests, never sees salaries, ID numbers or bank details · `viewer` read only.
- **Ledger:** posted entries must balance, cannot be edited or deleted (only reversed), and respect the period lock.
- **All-or-nothing saving:** one user action is one atomic batch, so an invoice can never be sent without its ledger entry.
- **No lost updates:** if two people edit one record, the second save is refused with a clear message.
- **Payroll:** PAYE, NSSF, SHIF and housing levy are recomputed by the server before a pay run is approved. Approved runs are frozen. People cannot approve what they created (an admin can turn this off in Settings).
- **Audit trail:** every change is logged with the real user and chained by hashes so tampering is detectable (`GET /api/audit/verify`, admin only).

## Turning on the optional features

### Email: password reset and the daily summary
Add these under **Environment** on Render (or in `.env`), using the SMTP settings from your email provider (for Gmail, create an *App password* and use `smtp.gmail.com`, port `587`, `starttls`):

| Variable | Example |
|---|---|
| `SMTP_HOST` | `smtp.gmail.com` |
| `SMTP_PORT` | `587` |
| `SMTP_USER` | `accounts@yourdomain.co.ke` |
| `SMTP_PASSWORD` | the app password |
| `SMTP_FROM` | `BRIOGENT <accounts@yourdomain.co.ke>` |
| `BRIOGENT_BASE_URL` | `https://briogent.onrender.com` |

Once set, the sign-in page shows **Forgot password?** (links last 30 minutes and work once), and at about 07:00 Nairobi time administrators and managers receive one email summarising overdue invoices, bills due within a week, and items waiting for approval. It sends nothing on days with nothing to report. Some hosts block outgoing email on their free plans; if messages never arrive, use a paid plan or ask your email provider for their SMTP relay settings.

### Two-factor sign-in
Everyone can switch it on from the round avatar at the top right: **Set up two-factor**, scan the code with Google Authenticator, Microsoft Authenticator or Authy, and save the eight recovery codes. A code can only be used once. If someone loses their phone, an administrator uses **Reset 2-step** in the Admin Console. The authenticator keys are stored encrypted with `BRIOGENT_SECRET_KEY`, so **never change that key** without first asking people to turn two-factor off and on again.

### Documents
Upload PDFs, images, CSV, text, Word, Excel and PowerPoint files (10 MB each by default, `BRIOGENT_MAX_FILE_MB`). Files are checked for type and content, stored in the database and always downloaded as attachments. Files linked to an employee are visible to managers and administrators only. Mind your database size: Supabase's free database is 500 MB. There is no virus scanner, so only upload files you trust.

### M-Pesa payments inbox
When customers pay your Paybill or Till and use the **invoice number as the account number**, the payment lands in **Finance → M-Pesa Payments**, with the invoice suggested. A manager clicks **Match** and the system posts the ledger entry and marks the invoice paid. Nothing posts by itself.
1. You need a Safaricom Daraja account, a Paybill or Till, and Safaricom's approval to go live. Their documents describe the steps.
2. The Admin Console → **Connections** shows two addresses (validation and confirmation). Register both with Daraja as your C2B URLs. Treat them like a password: the secret in them is what stops strangers posting fake payments. The addresses deliberately avoid words Safaricom rejects.
3. Repeated notifications for the same payment are ignored, and payments larger than the invoice's balance cannot be matched.
This was tested with simulated Safaricom notifications only. Test in Daraja's sandbox before going live.

### KRA eTIMS: not included
Connecting to eTIMS needs things only you and KRA can provide: a KRA sandbox account in your company's PIN, a registered OSCU or VSCU device and its communication key, KRA's technical specification, and KRA's testing and certification of the integration. Until that is done, keep issuing tax invoices through your eTIMS channel. The Admin Console shows it honestly as "Not connected".

## Backups (before real use)
- **Admin Console → Download backup** gives a portable file; **Restore from backup** loads one. Uploaded document files and sign-in history are not in it.
- On Supabase paid plans, daily backups are automatic. On any plan you can run `pg_dump "$DATABASE_URL" -Fc -f briogent.dump` from your computer. This includes the uploaded files.
- Test a restore once. A backup you have never restored is a guess.

## Run it on your own computer
```bash
python -m venv .venv && source .venv/bin/activate     # Windows: .venv\Scripts\activate
pip install -r requirements.txt
export BRIOGENT_SECRET_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(48))')"
uvicorn app.main:app --port 8000          # uses a local SQLite file when DATABASE_URL is empty
```
Open http://localhost:8000. To run against Supabase, also set `DATABASE_URL`.

## Run it on your own server instead of Render
`cp .env.example .env`, fill it in, then `docker compose up -d --build`. Put Caddy or nginx in front for HTTPS (`yourdomain.co.ke { reverse_proxy 127.0.0.1:8000 }`). Keep one worker.

## Tests
```bash
pip install -r requirements-dev.txt
pytest -q                                   # SQLite
DATABASE_URL=postgresql://... pytest -q     # PostgreSQL (the tests empty the briogent_ tables, so use a test database)
```

## Honest limits
- **Not included:** KRA eTIMS and iTax connections, SMS, automatic posting of M-Pesa payments (a person always confirms), virus scanning of uploads.
- The browser still calculates payroll and posts entries for convenience; the server checks the results and rejects anything inconsistent, but does not yet compute them itself.
- One worker keeps the sign-in rate limiter and the email job simple. That is plenty for a small or medium company.
- Statutory rates are in Settings and in `app/rules.py`. Check them against current KRA, NSSF and SHA guidance before each pay run.
