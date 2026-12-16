# Replcat Terms of Use

**Version:** 0.1.0 (2026.12.15)  
**Last updated:** 15 December 2026

These Terms of Use (“Terms”) govern your use of **Replcat**, the macOS application for managing app translations (the “App”), published by the Replcat open-source project (“we”, “us”). By installing or using the App, you agree to these Terms. If you do not agree, do not use the App.

---

## 1. Alpha software

Replcat is in an **alpha** stage. Features, user interface, file formats, and behavior may change without notice. Builds may contain defects. You use the App **at your own risk**.

We may ship updates via GitHub Releases. You are responsible for downloading updates if you want them. We do not guarantee uninterrupted availability of downloads or issue tracking.

---

## 2. License to the software

The App’s source code is licensed under the **GNU General Public License v3.0 (GPL-3.0)** unless a file states otherwise. Your rights to copy, modify, and distribute the software are defined by that license and the `LICENSE` file in the repository.

These Terms add **usage rules** for the distributed application binary and hosted services we operate; they do not replace the GPL for source code.

---

## 3. Your content and workspaces

- Translation data, workspaces, and files you create or import remain **yours**.
- Data is stored **locally on your Mac** (and in Git repositories you configure). We do not operate a hosted translation backend for your workspace content.
- You are responsible for **backups**, access control on your machine, and any Git remotes you configure.
- You must ensure you have the right to store and process any strings or personal data you put into Replcat.

---

## 4. Translation AI (optional)

If you enable **Translation AI** and configure cloud providers (for example OpenAI, Anthropic, Google Gemini, or Cursor-compatible endpoints):

- Selected **source strings, keys, language codes**, and related prompts are sent to the **third-party provider** you choose, under **that provider’s terms and privacy policy**.
- API keys are stored in the **macOS Keychain** on your device when you save them in Settings.
- Ollama and other local endpoints keep processing on your network as configured by you.

We are not responsible for third-party AI services, their pricing, outages, or data handling.

---

## 5. Git, GitHub, and network use

- **Version control** features run Git on your machine. Remotes you add (for example GitHub) are chosen by you; their terms apply to hosted repositories.
- **Check for updates**, **report an issue**, and similar actions may open your browser or contact **GitHub** (`github.com`, `api.github.com`) to read release metadata or pre-fill issue forms. No workspace translation content is sent for those features unless you paste it into an issue yourself.
- You must comply with GitHub’s terms when using those features.

---

## 6. Crash diagnostics and feedback

If the App detects an unexpected quit, it may offer to open a **GitHub issue** with diagnostic text such as app version, macOS version, bundle identifier, and limited crash details stored locally. Submission is **optional** and requires your action in the browser.

---

## 7. Acceptable use

You agree not to:

- Use the App in violation of applicable law.
- Reverse engineer or attack the App except where the GPL or law expressly allows.
- Use the App to infringe intellectual property or privacy rights of others.
- Misrepresent affiliation with the Replcat project.

---

## 8. Privacy

Replcat is designed to be **local-first**. We do not collect analytics or account data through the App itself. Optional cloud features (AI providers, Git remotes, GitHub in the browser) are governed by those services.

---

## 9. Disclaimer of warranties

THE APP IS PROVIDED **“AS IS”** AND **“AS AVAILABLE”**, WITHOUT WARRANTIES OF ANY KIND, WHETHER EXPRESS OR IMPLIED, INCLUDING MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, AND NON-INFRINGEMENT.

---

## 10. Limitation of Liability

TO THE MAXIMUM EXTENT PERMITTED BY APPLICABLE LAW, WE AND OUR CONTRIBUTORS WILL NOT BE LIABLE FOR ANY INDIRECT, INCIDENTAL, SPECIAL, CONSEQUENTIAL, OR PUNITIVE DAMAGES, OR ANY LOSS OF DATA, PROFITS, OR GOODWILL, ARISING FROM OR RELATING TO YOUR USE OF OR INABILITY TO USE THE APP.

OUR TOTAL AGGREGATE LIABILITY FOR ALL CLAIMS ARISING FROM OR RELATING TO THE APP WILL NOT EXCEED **ONE US DOLLAR (USD $1.00)** OR THE TOTAL AMOUNT YOU PAID FOR THE APP IN THE TWELVE MONTHS PRECEDING THE CLAIM, IF ANY, **WHICHEVER IS LESS**.

Some jurisdictions do not allow certain exclusions or limitations of liability. In such cases, these exclusions and limitations shall apply to the fullest extent permitted by applicable law.

---

## 11. Changes

We may update these Terms by shipping a new **Terms version** with the App. Continued use after a prompt to accept updated Terms constitutes acceptance. The version identifier is shown in the App’s acceptance screen.

---

## 12. Contact and repository

- Source and releases: [github.com/replcatapp/replcat-mac](https://github.com/replcatapp/replcat-mac)
- Bug reports: GitHub Issues on that repository

---

_By selecting “I agree” in Replcat, you confirm that you have read and accept these Terms of Use (version 0.1.0 (2026.12.15))._
