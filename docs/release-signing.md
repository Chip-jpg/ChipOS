# Signing ChipOS releases

Android only installs an update if it is signed with the same key as the installed app. ChipOS
releases are signed with one private key that only the maintainer has. This page explains how to
create it on Windows, back it up and give it to GitHub Actions.

You do not need any of this to build ChipOS for yourself: `.\gradlew.bat assembleDebug` works without
a key.

**Never** commit the key, send it to anyone, or paste its password into an issue, a chat or a command.

The commands are for **PowerShell**. Use the same window for steps 1 to 4, because later steps use the
variables set in step 1.

## 1. Create the key

`keytool` comes with Android Studio. If you only have a JDK, use the `bin\keytool.exe` in its folder.

```powershell
$keytool = "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe"
Test-Path $keytool    # must print True
```

Create the key in a folder of its own, outside the ChipOS folder:

```powershell
$keyDir = "$HOME\chipos-key"
$keystore = "$keyDir\chipos-release.p12"
New-Item -ItemType Directory -Force $keyDir
Test-Path $keystore   # must print False: if True, you already have a key, so keep it
& $keytool -genkeypair -storetype PKCS12 -keystore $keystore -alias chipos-release -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=ChipOS"
```

`keytool` asks for a password twice and does not show it as you type. Let your password manager make a
long one, using only plain letters and digits, and save it there first. This file type (PKCS12) uses
one password for both the file and the key, so you are not asked for a second one.

`CN=ChipOS` is the name inside the certificate. It is public, so it does not contain your own name.
`-validity 10000` is about 27 years: updates must keep using this key for as long as the app exists.

## 2. Check it and write down its fingerprint

```powershell
& $keytool -list -v -keystore $keystore -alias chipos-release
```

It must say `Entry type: PrivateKeyEntry` and `Owner: CN=ChipOS`. Copy the line that starts with
`SHA256:` and keep it with the password. The fingerprint is public: anyone can use it to check
that an APK is really yours. (Do not pipe this command into another one: the password could then be
shown as you type it.)

## 3. Back it up

Copy `chipos-release.p12` to **two** offline places, for example two USB sticks kept apart. Keep the
password in your password manager and on paper, not on the same stick as the file. Check each copy by
running the command of step 2 on it (replace `E:` with the stick's letter):

```powershell
Copy-Item $keystore "E:\chipos-release.p12"
& $keytool -list -v -keystore "E:\chipos-release.p12" -alias chipos-release
```

GitHub is not a backup: it never shows a secret again after you save it.

If you lose the key or its password, you cannot make updates any more: you need a new key, and everyone
has to uninstall ChipOS again. If someone else gets both, they can sign a fake ChipOS that installs
over the real one: stop using the key and tell users.

## 4. Give it to GitHub

In the repository on GitHub, go to **Settings > Environments > New environment** and name it exactly
`release`. In it:

1. Tick **Required reviewers**, add yourself and save. Every release then waits for your approval before
   it can read the key. Leave **Prevent self-review** off, or you cannot approve your own releases.
2. Under **Deployment branches and tags**, choose **Selected branches and tags**, then **Add deployment
   branch or tag rule**, ref type **Tag**, name pattern `v*`. Add no branch rule.
3. Under **Environment secrets** (not repository secrets), add these four:

| Secret name | Value |
| --- | --- |
| `CHIPOS_KEYSTORE_BASE64` | the key file as text (command below) |
| `CHIPOS_KEYSTORE_PASSWORD` | the password from step 1 |
| `CHIPOS_KEY_ALIAS` | `chipos-release` |
| `CHIPOS_KEY_PASSWORD` | the same password again |

If clipboard history (Windows key + V) or clipboard sync between devices is on, turn it off first in
Windows **Settings > System > Clipboard**. Then copy the key file as text:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)) | Set-Clipboard
```

Paste it into the `CHIPOS_KEYSTORE_BASE64` secret and save. After adding all four, clear the clipboard:

```powershell
Set-Clipboard -Value " "
```

If clipboard history was on, also use **Clear clipboard data** on that settings page.

## 5. Test the key before a release

This makes a signed release APK on your PC and publishes nothing. Run it in the ChipOS folder. The
password is asked for and not shown.

```powershell
$env:CHIPOS_KEYSTORE_FILE = "$HOME\chipos-key\chipos-release.p12"
$env:CHIPOS_KEY_ALIAS = "chipos-release"
$secure = Read-Host "Key password" -AsSecureString
$env:CHIPOS_KEYSTORE_PASSWORD = [Net.NetworkCredential]::new("", $secure).Password
$env:CHIPOS_KEY_PASSWORD = $env:CHIPOS_KEYSTORE_PASSWORD
.\gradlew.bat --no-daemon assembleRelease
```

Then see who signed it (`apksigner` needs Java, so point `JAVA_HOME` to it if it complains):

```powershell
$buildTools = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" | Sort-Object { [version]($_.Name -replace "-.*") } | Select-Object -Last 1
& "$($buildTools.FullName)\apksigner.bat" verify --print-certs app\build\outputs\apk\release\app-release.apk
```

The `certificate SHA-256 digest` must be the fingerprint of step 2. `apksigner` writes it in small letters
without colons. To compare, put your fingerprint in this command:

```powershell
"PASTE-THE-FINGERPRINT-HERE".Replace(":", "").ToLower()
```

Close the PowerShell window when you are done, so the password does not stay in it.

The secrets on GitHub are only used when a version tag is pushed. If one is missing or wrong, that run
stops with an error before it publishes anything: correct the secret and use **Re-run failed jobs**.

## 6. Each release

1. Raise `versionCode` (by at least 1) and `versionName` in `app/build.gradle.kts`, and merge that.
2. Push the tag, for example `v0.2.0`, and approve the waiting run in the **Actions** tab.
3. In the run, open **Check who signed the APK** and compare the SHA-256 with your fingerprint.

For the **first** release signed with this key, also:

- Put the fingerprint in the README's **Build** section, in place of "will be listed here with the
  first one".
- Say in the release notes: *"This version is signed with a new key. Uninstall the old ChipOS once with
  `adb uninstall app.chipos.launcher`, then install this one. Your ChipOS settings are lost. Later
  versions install over it."* After reinstalling, users must run `scripts\install.bat` and, if they use
  it, `scripts\enable-home-button.bat` again.
