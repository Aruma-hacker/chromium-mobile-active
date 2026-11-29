# chromium-mobile-active

Android用Chromiumに拡張機能対応を組み込む実験です。Google公式Chromeではありません。

## 現在の状態

**まだブラウザ本体のビルド・端末インストール・拡張機能の実行は確認できていません。完成版APKの配布ではありません。**

- 基準ソース: Chromium `158.0.8127.44`。
- 対象: Android / arm64。
- 通常のスマホ向け設定を維持し、`enable_desktop_android_extensions`だけを実験的に有効化します。この組み合わせがビルドできることや正常動作することは未確認です。
- `mobile-extension-webui.patch`で、拡張機能管理画面が使う共有WebUI部品とその同梱条件をスマホ向けに調整します。通常のAndroid画面をデスクトップ版へ切り替える変更ではありません。
- 拡張機能の管理画面、インストール、アクションボタン、各APIは個別の実装・確認が必要になる可能性があります。

## 完成条件と未確認事項

基準となるChromeとアドレスバー、タブ一覧、メニュー、設定画面などの見た目を照合し、Always Active拡張機能を実際に読み込んで操作できることを確認する必要があります。これらはすべて未確認です。全画面の完全一致を保証するものではありません。

Always Activeの導入と、非表示タブの凍結防止・画面ロック中の継続実行は別の確認項目です。ページに表示中と認識させてもAndroidのプロセス停止やネットワーク制限を解除できるわけではありません。

## ビルド試行の記録

1. 初回は、不要なデスクトップ向けブラウザテストがWebUI版NTPを要求して設定生成に失敗しました。
2. APKだけの依存関係へ絞ると前の箇所は通過しましたが、拡張機能管理画面の共有部品にあるデスクトップAndroid限定条件で停止しました。
3. 共有WebUI部品4ファイルへの変更を追加すると、次にPolymer側のモバイル制限で停止しました。
4. Polymerを含む5ファイルの変更で再試行しています。パッチが元の同版ソースに適用できることは確認済みですが、ビルド・動作は未確認です。

4回目からは、GNまたはコンパイルで失敗した場合、同じリポジトリのmainへコミットされたパッチ・args.gnの修正を最大30分待ち、同じ無料環境で再試行します。使用したコミット・ファイルの識別子をbuild-provenance.txtへ記録します。ジョブ全体の上限は350分です。

## 無料枠の制約

GitHubの標準公開リポジトリ用 `ubuntu-24.04` runnerだけを使用します。有料のlarger runnerや外部有料サーバーは使用しません。Actionsの容量・時間制限で作成できない可能性があります。

`free-runner-check.yml`は、使い捨てのGitHub-hosted runner内で未使用の開発ツールを取り除き、空き100GiB以上・メモリ8GiB以上かを確認します。`reclaim-runner-space.sh`はGitHub-hosted runner以外では実行を拒否します。PCやスマホでは実行しないでください。

`build-experiment.sh`は、公式ソースと依存関係を取得し、試験ビルドを行います。ChromeやKiwiの上書き、端末への自動インストールは行いません。

## 参照

- [Chromium Android build instructions](https://chromium.googlesource.com/chromium/src/+/main/docs/android_build_instructions.md)
- [Pinned source](https://chromium.googlesource.com/chromium/src/+/refs/tags/158.0.8127.44/)
- [Extension build flags](https://chromium.googlesource.com/chromium/src/+/refs/tags/158.0.8127.44/extensions/buildflags/buildflags.gni)
