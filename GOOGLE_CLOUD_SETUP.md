# Google Cloud & Brand Verification Setup (TileSave 365)

Follow these steps to enable optional Google Drive `appDataFolder` sync for your public Web PWA.

---

## Part 1: Google Cloud Project & Web Client ID

1. **Create a Project**
   - Go to [Google Cloud Console](https://console.cloud.google.com/) and create a new project (e.g. `TileSave 365`).

2. **Enable Google Drive API**
   - Go to **APIs & Services → Library**.
   - Search for **Google Drive API** and click **Enable**.

3. **Configure OAuth Consent Screen**
   - Go to **Google Auth platform → Branding / Audience** (or **APIs & Services → OAuth consent screen**).
   - Choose **External** user type.
   - Fill in:
     - **App name:** `TileSave 365`
     - **User support email:** your email
     - **App logo:** upload `assets/icon/app_icon.png` (or `web/icons/Icon-192.png`)
     - **Application home page:** `https://HuzaifaSajjad588.github.io/savings-challenge-365/`
     - **Application privacy policy link:** `https://HuzaifaSajjad588.github.io/savings-challenge-365/privacy.html`
     - **Application terms of service link:** `https://HuzaifaSajjad588.github.io/savings-challenge-365/terms.html`
     - **Authorized domains:** `github.io` (or `HuzaifaSajjad588.github.io`)
   - Under **Data Access / Scopes**, add:
     - `https://www.googleapis.com/auth/drive.appdata`
     - `https://www.googleapis.com/auth/userinfo.email`
   - While in **Testing** mode, add your own Gmail under **Test users** so you can test right away.

4. **Create Web OAuth Client ID (No Client Secret Needed)**
   - Go to **Clients → Create Client → Web application**.
   - Name: `TileSave 365 Web`
   - **Authorized JavaScript origins:**
     - `https://HuzaifaSajjad588.github.io`
     - `http://localhost:8080` *(optional, for local testing)*
   - Leave **Authorized redirect URIs** empty (GIS token flow uses origins only).
   - Copy the **Client ID** (`...apps.googleusercontent.com`).

5. **Add Client ID to GitHub Actions**
   - Open your GitHub repo → **Settings → Secrets and variables → Actions → Variables**.
   - Create a variable named `GOOGLE_WEB_CLIENT_ID` with your Client ID.
   - Under **Settings → Pages**, set Source to **GitHub Actions**.

---

## Part 2: Publishing the Consent Screen & Brand Verification (For Public Users)

Until you publish, only listed **Test users** can sign in. To allow any public user:

1. **Verify Domain Ownership in Google Search Console**
   - Go to [Google Search Console](https://search.google.com/search-console) and add property `https://HuzaifaSajjad588.github.io/savings-challenge-365/` (using HTML tag or file verification in `landing/index.html`).

2. **Publish App**
   - In Google Cloud Console → **Audience**, click **Publish App** to move from *Testing* to *In production*.

3. **Submit for Brand & Scope Verification**
   - In **Verification Center**, submit:
     - Justification explaining that `drive.appdata` is used solely to store `savings_challenge_backup.json` in the user's hidden `appDataFolder`, and `userinfo.email` identifies the account locally.
     - A short unlisted YouTube screencast showing the OAuth consent screen, signing in, syncing, and deleting Drive data.
