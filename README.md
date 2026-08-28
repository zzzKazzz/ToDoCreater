# TODOCreater

夜に「明日やること」を置き場へ書く。翌朝 8:00（JST）にサーバー側の AI が TODO を作り、プッシュする。終わったらタップで取り消し線。

## 構成

- `apps/ios` — SwiftUI（今日 / 明日）
- `functions` — 8:00 生成ジョブと手動呼び出し
- Firestore: `users/{uid}/days/{yyyy-MM-dd}`

## 前提

- Xcode 16+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- Firebase CLI (`npm install -g firebase-tools`)
- Apple Developer Program（Sign in with Apple とプッシュ）
- Firebase プロジェクト（Functions のスケジュールと Gemini 呼び出しのため Blaze）
- [Gemini API キー](https://aistudio.google.com/apikey)

## Firebase

```bash
firebase login
firebase use --add   # .firebaserc の default を自分のプロジェクト ID にする
```

コンソールで有効化するもの:

1. Authentication → Sign in with Apple
2. Firestore
3. Cloud Messaging（APNs 認証キーをアップロード）
4. Functions

iOS アプリを追加し、Bundle ID は `com.todocreater.app`。ダウンロードした `GoogleService-Info.plist` で `apps/ios/TodoCreater/GoogleService-Info.plist` を上書きする。

ルールと Functions をデプロイ:

```bash
firebase functions:secrets:set GEMINI_API_KEY
firebase deploy --only firestore,functions
```

ローカル確認用に `functions/.secret.local.example` を `.secret.local` へコピーしてキーを入れる。

## iOS

```bash
cd apps/ios
xcodegen generate
open TodoCreater.xcodeproj
```

Xcode で:

1. Signing Team を入れる
2. Sign in with Apple が entitlements に含まれていることを確認
3. 実機で通知を確認する（シミュレータの FCM は弱い）

Functions の日付変換と TODO JSON パースは、Firebase なしで確認できる。

```bash
make functions-selfcheck
```

## 一日ループの確認

1. アプリで Sign in with Apple
2. **今日** の `+` で置き場に 1 件入れる（生成前なら今日の置き場に入る）
3. **今すぐ作成** をタップ（本番の 8:00 ジョブと同じ処理）
4. TODO が出たらタップして取り消し線
5. **明日** に置いたものは、翌朝 8:00 のスケジュールで今日の TODO になる

Functions のログ:

```bash
firebase functions:log --only generateTodosScheduled,generateTodosNow
```
