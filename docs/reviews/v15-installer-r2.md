# Re-review: claude/v15-installer c8870e9 (lead, 2026-12-02)

Reviewed by the lead (the independent reviewer pool was stopped by the account's usage limit). **Verdict: merge**
(merged as 8fd32f0).

Blocking finding fixed: `install.ps1 -Service` no longer installs the WinSW service as LocalSystem. The <serviceaccount>
block is always written when an account is given; an empty password fails before anything is installed; LocalSystem,
NT AUTHORITY\* and NT SERVICE\* accounts are refused; after install the script reads Win32_Service.StartName and
uninstalls the service unless it is the user's own account; an existing service under another or a system account
fails with instructions. Tests: Bridge 1244 passed / 8 skipped and .github/scripts 32 passed on the merged lead.
Not measured: the PowerShell paths on a real Windows PC (CI's install-windows job is the first run).
