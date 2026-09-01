# iOS v1.0.3 / build 9 実機・TestFlight準備メモ

このメモは、Apple Developer Programへ加入する前にできる準備と、加入後または無料Apple IDでXcode実機実行へ進む時の手順をまとめる。

## リリース状態の区別

- Apple公式の公開データで、App Store配信中のバージョンが `1.0.2`（2026-08-29公開）であることを2026-09-01に確認した。公開データから内部build番号は取得できない。
- Appleは公開済みアプリの更新に増分App Store versionを要求するため、このWindows source treeは次回候補 `Marketing Version 1.0.3 / Build 9` とする。前回のGit handoff候補 `Build 8` よりbuild番号も増やし、build 9はまだGodot export、Xcode Archive、Validate、TestFlight uploadを行っていない。
- build 9には、北抜き後の補充ツモへ嶺上開花が誤付与される不具合と、次局開始時に王牌が消える不具合の修正を含む。
- Macへ渡す権威は、handoff時に指定したexact Git commitのclean checkoutとする。そのcommitのHEADだけで候補sourceを再現できる。`outputs/` 配下のmanifest等は非commitのローカルreceiptであり、handoff必須物ではない。必要な場合だけclean checkoutから再生成する。

## 現在の方針

- ゲーム本体の基準解像度は `1920x1080` のまま維持する。
- iPhone実機ではLandscape Left / Landscape Rightのみを許可し、Portrait表示を無効化する。
- GodotのStretch設定で16:9ゲーム画面全体をLandscape画面内へ収める。
- 画面左右のノッチ / Dynamic Islandとは距離ができるため、現状のUIは直接被りにくい。
- 縦画面いっぱいを使う専用UIは、将来の別作業として扱う。

## Project Settings

`project.godot` の主なiOS向け準備:

- `display/window/size/viewport_width=1920`
- `display/window/size/viewport_height=1080`
- `display/window/stretch/mode="canvas_items"`
- `display/window/stretch/aspect="keep"`
- `display/window/handheld/orientation=4`

`orientation=4` はGodotの `SCREEN_SENSOR_LANDSCAPE`。iOS export後は `UISupportedInterfaceOrientations` が `UIInterfaceOrientationLandscapeLeft` / `UIInterfaceOrientationLandscapeRight` のみになり、Portraitは含めない。

`aspect="keep"` にしているため、iPhoneの横長比率が16:9より広い場合でもゲーム画面全体を保ったまま表示する。表示スケールと入力座標の対応をGodot側に任せ、タッチ位置のズレを避ける。

## タッチ入力

- 通常の `Button.pressed` はGodotのControl入力に任せる。
- 手牌、メンツ選択など、自前で `gui_input` を見ている箇所は `InputEventMouseButton` と `InputEventScreenTouch` の両方を受ける。
- `input_devices/pointing/emulate_mouse_from_touch=true` として、iOS実機タッチでGodot標準 `Button.pressed` が発火するようにする。
- `input_devices/pointing/emulate_touch_from_mouse=false` として、PC確認時のマウス操作が実機タッチ処理を二重に呼ばないようにする。
- 自前 `gui_input` 判定では、iOS/Androidなど `OS.has_feature("mobile")` の場合に `InputEventMouseButton` を無視し、`InputEventScreenTouch` のみで処理する。これによりタッチ由来の擬似マウスイベントとの二重発火を避ける。
- タイトル背景など入力不要の `Control` は `mouse_filter=IGNORE` にし、前面ボタンの入力を奪わないようにする。

## iOS Audio

- `audio/general/ios/session_category=3` として、iOSのAVAudioSession CategoryをPlaybackにする。
- `audio/general/ios/mix_with_others=false` とし、他アプリ音声との混在はしない。
- Godot 4.6.3のenumは `Ambient,Multi Route,Play and Record,Playback,Record,Solo Ambient` の順。Playbackは値 `3`。
- Godot公式ProjectSettingsでは、iOSでSilent mode中も音を出したい場合はPlayback categoryを使うと説明されている。

## 牌のタップ判定

プレイヤー手牌は仮想解像度上で `128x176`。iPhone縦画面で16:9全体を収めた場合でも、おおむね横幅70px前後のタップ領域になる想定。

今後実機で見るポイント:

- 手牌の1枚選択が誤タップしないか。
- リーチ宣言牌の2回タップ操作が小さすぎないか。
- アクションボタンが指で押しやすいか。

## リーチカットイン

カットインも `1920x1080` 基準で作っている。Stretchの `keep` により、iPhone縦画面では演出全体が縮小表示されるため、画面外にはみ出しにくい。

実機確認ポイント:

- キャラ画像が帯の中で見切れすぎていないか。
- リーチ棒の着地点が卓上リーチ棒置き場に見えるか。
- 3秒演出がスマホ画面で長すぎないか。

## iOS Export Preset

`export_presets.cfg` にはiOS presetを用意済み。

- Platform: iOS
- Export Project Only: 有効
- Export Path: `../iOSBuild/mapapa.ipa`
- Bundle Identifier: `com.nb0129.mapapa3`
- Target Device Family: iPhone & iPad（iPhone実機確認用にiPhoneを含める）
- Team ID: `W2B76N22QJ`
- Code Sign Identity: `Apple Development`（Xcode自動署名でアーカイブし、配布時に再署名）
- Provisioning Profile: 未設定（Xcode自動管理）
- Marketing Version: `1.0.3`
- Build Number: `9`
- Minimum iOS: `14.0`

iOSの `exclude_filter` はAndroid release presetとexact一致させ、tests 54ファイルとruntime未参照のlegacy候補12ファイルを配布物へ含めない。runtime source内のliteral `res://` 参照と動的連番参照のclosureはWindows preflightで確認する。

Provisioning Profileは未設定のため、Xcode側で無料Apple IDまたは加入後のTeamを選ぶ。

`Export Project` で書き出す場合、`export_path` のファイル名部分はXcodeプロジェクト名のベースとして使われる。`.xcodeproj` を含めると、Godotがアプリ本体フォルダを `mapapa.xcodeproj`、実際のXcodeプロジェクトを `mapapa.xcodeproj.xcodeproj` として生成してしまい、間違って前者を開くと `project.pbxproj` が無い壊れたプロジェクトに見える。

正常な書き出し結果:

- `../iOSBuild/mapapa/` ... アプリ本体用ファイル
- `../iOSBuild/mapapa.xcodeproj/project.pbxproj` ... Xcodeで開くプロジェクト
- `../iOSBuild/mapapa.pck`
- `../iOSBuild/mapapa.xcframework`

Godot 4.6.3は、未使用のカメラ・マイク・写真ライブラリのPurpose Stringを空文字で
`mapapa/mapapa-Info.plist`へ生成する。Xcodeでアーカイブする前に、未使用の次の3キーを
削除して空文字警告を解消する。

```sh
/usr/libexec/PlistBuddy -c 'Delete :NSCameraUsageDescription' \
  -c 'Delete :NSMicrophoneUsageDescription' \
  -c 'Delete :NSPhotoLibraryUsageDescription' \
  ../iOSBuild/mapapa/mapapa-Info.plist
```

Xcode側の `TARGETED_DEVICE_FAMILY` は `1,2` になり、iPhone実機とiPadの両方を対象にする。

## Windows source preflight

Macへ渡す前に、source treeを変更しない次の検査を実行する。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\verify_ios_source_preflight.ps1"
```

この検査はhandoff対象をcommitした後、そのexact commitのclean checkoutで実行する。検査対象は、Git HEADの存在、working tree clean、Git tracked source set、version/build/bundle/team設定の存在、arm64、iPhone+iPad、minimum iOS、1024×1024不透明アイコン、release除外、runtime参照closure、native iOS plugin/framework不存在である。`outputs/` のローカルmanifestは要求せず、Team値、資格情報、絶対ローカルpathは出力しない。

Camera / Microphone / Photo LibraryのPurpose Stringが空なのはGodot 4.6.3の生成仕様として `MAC_ACTION_REQUIRED` にし、Windows preflight自体は失敗させない。Xcode Archive前に生成Info.plistから未使用3キーを削除し、削除後に空Purpose Stringが0件であることを確認する。

現在の確認結果:

- Godot 4.6.3 stableから `iOS` presetは認識される。
- このMacには `~/Library/Application Support/Godot/export_templates/4.6.3.stable/ios.zip` が導入済み。
- `ios.zip` 内に `godot_apple_embedded.xcodeproj/project.pbxproj` が含まれていることを確認済み。

## Macでのv1.0.3 / build 9最小工程

1. handoffで指定されたexact Git commitをMacへcheckoutし、clean状態とWindows preflight PASSを確認してから、Godot 4.6.3でiOS presetを `Export Project` する。
2. `../iOSBuild/mapapa.xcodeproj` をXcodeで開き、`Automatically manage signing` を有効にして正規Teamを選ぶ。
3. 生成Info.plistから未使用のCamera / Microphone / Photo Library Purpose String exact3を削除し、空値が残っていないことを確認する。
4. `PrivacyInfo.xcprivacy` のRequired Reason API、entitlementsが不要機能0、`TARGETED_DEVICE_FAMILY=1,2`、arm64、Minimum iOS 14.0を確認する。
5. Generic iOS Device向けにArchiveし、OrganizerでValidate Appを通す。
6. App Store Connectへuploadし、`1.0.3 (9)` がTestFlight processingを完了したことを確認する。
7. iPhone / iPadでSafe Area、横画面、音量、タッチ、発熱を確認する。公開・審査提出は別のオーナー承認まで行わない。

このsourceにはnative iOS plugin / frameworkを追加していない。署名証明書、秘密鍵、Provisioning Profile、Apple ID資格情報はsource treeやローカルreceiptへ保存しない。

## 無料Apple IDで実機実行する流れ

1. macOSにGodot 4.6系とXcodeを入れる。
2. GodotのiOS export templateをインストールする。
3. Godotで `Project > Export` を開き、iOS presetを選ぶ。
4. `Export Project` でXcodeプロジェクトを書き出す。
5. Xcodeで書き出した `.xcodeproj` を開く。
6. `Signing & Capabilities` で自分のApple IDのPersonal Teamを選ぶ。
7. Bundle Identifierが重複する場合は、末尾に自分用の文字列を足す。
8. iPhoneをUSB接続し、XcodeからRunする。
9. iPhone側で開発元を信頼する必要がある場合は、iOS設定から信頼する。

無料Apple IDでは、実機インストールの有効期限や利用できる機能に制限がある。App Store配布やTestFlightはApple Developer Program加入後に行う。

## 加入後に確認すること

- 正式な Team ID を `export_presets.cfg` またはGodot Export画面で設定する。
- App ID / Bundle ID をApple Developerサイトで登録する。
- 自動署名を使う場合はXcode側で `Automatically manage signing` を有効にする。
- App Store用アイコン、表示名、バージョン番号、プライバシー項目を埋める。
- 実機でSafe Area、音量、タップ判定、負荷、発熱を確認する。
