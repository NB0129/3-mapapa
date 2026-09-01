# 3-mapapa

Godot 4.6系で制作中の三人麻雀プロジェクト。

## MacBookで開く手順

1. Gitをインストールする。
2. Godot 4.6.3 stableをインストールする。
3. 任意の作業フォルダでcloneする。

```bash
git clone https://github.com/NB0129/3-mapapa.git
cd 3-mapapa
```

4. Godotを起動し、`project.godot` をインポートして開く。
5. 初回起動時に `.godot/` と各種 `.import` キャッシュがMac側で再生成されるのを待つ。
6. `Main.tscn` または通常起動で動作確認する。

## iPhone実機確認の準備

iOS実機確認の詳細は [README_IOS.md](README_IOS.md) を参照。

現時点ではApple Developer Program加入、証明書作成、Provisioning Profile作成は行わない。

## Androidリリース安全確認

現在のAndroid source freezeは `com.sanmapapa` / versionCode `19` / versionName `1.0.2` / minSdk `24` / targetSdk `36`。Godot presetには署名情報を保存せず、unsigned AABの検証後、repo外の `MAPAPA_ANDROID_UPLOAD_SIGNING_KEY_LOCATOR_V1` を使う独立工程で署名する。JKS・資格情報・password・aliasをこのrepoへ保存しない。

署名済みAABまたはAPKを作成した後、locatorに記録された公開証明書SHA-256を明示して完成物を検査する。以下のfingerprintは2026/08/19にGoogle Play登録upload certificateとの一致を確認した公開値であり、秘密情報ではない。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\verify_android_release.ps1" -ArtifactPath ".\builds\3-mapapa-v1.0.2-code19-signed.aab" -ExpectedPackage "com.sanmapapa" -ExpectedVersionCode 19 -ExpectedVersionName "1.0.2" -ExpectedSignerSha256 "241B4DD06CD988FC211A0A540B17D5D5D4FAA5C654554A108552D507CD5A78EB"
```

この検査は、パッケージID・versionCode・versionName・SDK値、指定したupload certificate、同一コンポーネント上のMAIN/LAUNCHER、バックアップ無効、非debugビルドを確認する。ホームアプリ登録・端末起動受信・アプリ側の宣言権限が存在しないことも検査する。Google Playへアップロードする前に必ず実行する。
