# Security Policy

## Do not commit secrets

Never commit API keys, access tokens, private photos or production credentials to this repository, issues, screenshots or logs.

- API keys are stored in the app's secure storage (`flutter_secure_storage`).
- If you find a key or private data in the repository, please open a private security report instead of a public issue.
- If a key is exposed, revoke it immediately in the provider console and rotate it.

## Reporting a vulnerability

Please open a GitHub Issue with a minimal reproduction that contains **no secrets or personal data**, or contact the maintainer privately if the issue is sensitive. We will acknowledge and investigate as soon as possible.

## Scope

This is a personal/open-source BYOK client. Security reports about third-party model providers should be directed to those providers. This project does not operate a hosted service.
