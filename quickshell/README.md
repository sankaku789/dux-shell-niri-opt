# DMS Quickshell インターフェース

Dux Modular Shell のパネル、ウィジェット、オーバーレイを提供するQMLベースのデスクトップシェルインターフェースです。

**プロジェクト概要とインストール手順は [ルート README](../README.md) を参照してください。**

## アーキテクチャ

**モジュラーQML構造**
- `Modules/` - UIコンポーネント（パネル、ウィジェット、オーバーレイ）
- `Services/` - システム連携シングルトン（オーディオ、ネットワーク、Bluetooth）
- `Widgets/` - 再利用可能なUIコントロール
- `Common/` - 共通リソースとテーマ

**技術スタック**
- [Quickshell](https://quickshell.org/) - QMLベースのシェルフレームワーク
- Qt / QtQuick - UIレンダリングおよびコントロール
- Material Design 3 - デザインシステムとテーマ設計

## 開発

**シェルの起動:**
```bash
dms qs -p quickshell/
```

**コードフォーマット・静的解析:**
```bash
qmlfmt -t 4 -i 4 -b 250 -w path/to/file.qml
make lint-qml  # リポジトリルートから実行。`dms qs tooling` で quickshell/.qmlls.ini を生成（シェル起動不要）
               # UPSTREAM=1 を指定すると dux-qt-base ではなく上流 quickshell の型で検証。
               # Qt 6 の qmllint を使用。必要なら QMLLINT=/path/to/qmllint でパスを指定可能。
               # `qmllint6`、Fedoraの `qmllint-qt6`、`/usr/lib/qt6/bin/qmllint`、`qmllint` の順に自動検出。
```

## コンポーネント

**パネル・バー**
- `Modules/TopBar/` - ワークスペース切替機能付きマルチモニタステータスバー
- `Modules/DBar/` - プラグイン対応のカスタマイズ可能なウィジェットバー
- `Modules/Dock/` - ウィンドウ管理機能付きアプリケーションドック

**システムコントロール**
- `Modules/ControlCenter/` - Wi-Fi、Bluetooth、オーディオ、ディスプレイ設定
- `Modules/Notifications/` - ポップアップ対応の通知センター

**オーバーレイ**
- `Modules/Spotlight/` - アプリケーション・ファイルランチャー
- `Modules/Overview/` - ワークスペースオーバービュー
- `Modules/Lock/` - 画面ロックシステム

**ユーティリティ**
- `Modules/ProcessList/` - システム監視とプロセス管理
- `Modules/Calendar/` - イベント同期対応カレンダーウィジェット
- `Modules/Weather/` - 天気表示

## サービス

システム連携を提供するシングルトン群です。

**メディア・オーディオ**
- `AudioService` - PipeWire / PulseAudio の音量・デバイス制御
- `MprisController` - メディアプレイヤー連携

**ネットワーク**
- `NetworkService` - NetworkManager によるWi-Fi制御
- `BluetoothService` - BlueZ によるBluetooth管理

**ディスプレイ**
- `DisplayService` - 輝度調整およびナイトモード
- `WallpaperService` - 壁紙管理とエフェクト

**システム**
- `BatteryService` - バッテリー状態と電源プロファイル
- `IdleService` - アイドル検出とスリープ抑止ロック
- `ClipboardService` - 画像対応クリップボード履歴
- `DgopService` - システムメトリクス（CPU、RAM、GPU）

**コンポジタ・拡張連携**
- `NiriService` - niri ワークスペース連携
- `HyprlandService` - Hyprland ワークスペース連携
- `PluginService` - プラグイン検出とライフサイクル管理

## ウィジェット

共有ライブラリ（`qs.DCommon.Widgets`）から提供される再利用可能な Material Design 3 コンポーネント群です。

- `DIcon` - Materialフォント対応アイコンコンポーネント
- `DSlider` - アニメーション付き拡張スライダー
- `DToggle` - トグルスイッチコンポーネント
- `DTabBar` - タブバー実装
- `DGridView` - 可変カラム対応グリッドレイアウト
- `DListView` - スクロール可能なリストビュー
- `DTextField` - バリデーション付きテキスト入力
- `DDropdown` - ドロップダウン選択
- `DPopout` - オーバーレイコンポーネントの基底クラス
- `StateLayer` - Materialインタラクション状態レイヤー

## テーマ機能

**ダイナミックカラースキーム**

[matugen](https://github.com/InioX/matugen) を用いた壁紙ベースのテーマ生成に対応しています。

```qml
import qs.Common

Rectangle {
    color: Theme.container
    border.color: Theme.outline
}
```

`Theme` シングルトンは Material Design 3 のカラーシステム、スペーシング、フォント、エレベーションを提供します。

**アプリケーションテーマ**

`scripts/templates/` のテンプレートにより、以下のアプリ向けテーマを生成します。
- GTK 3 / 4
- Qt5 / Qt6
- Alacritty、Kitty、Ghostty、Foot、WezTerm ターミナル
- Neovim
- VSCode / VSCodium
- Firefox

## マルチモニタ対応

Quickshell の `Variants` を使い、モニタごとにパネルインスタンスを生成します。

```qml
Variants {
    model: Quickshell.screens
    PanelWindow {
        screen: modelData
        // スクリーンごとの設定
    }
}
```

ワークスペーススイッチャーは使用中のコンポジタ（niri / Hyprland 等）に自動適応します。

## プラグインシステム

外部プラグインは `~/.config/dms/plugins/` に配置されます。

**ウィジェットプラグイン** - DankBar 内に表示されるUIコンポーネント
**デーモンプラグイン** - UIを持たないバックグラウンドプロセス

プラグインマニフェスト（`plugin.json`）の例:
```json
{
    "id": "pluginId",
    "name": "Plugin Name",
    "version": "1.0.0",
    "type": "widget",
    "component": "./Widget.qml",
    "settings": "./Settings.qml",
    "permissions": ["settings_read", "settings_write"]
}
```

プラグインは `pluginService` を通じて永続データにアクセスできます。
```qml
pluginService.savePluginData("pluginId", "key", value)
pluginService.loadPluginData("pluginId", "key", defaultValue)
```

## IPC 連携

バックエンドIPCソケットとの通信例:

```qml
import Quickshell.Io

Process {
    command: ["dms", "ipc", "call", "spotlight", "toggle"]
    running: true
}
```

主要なIPCコマンドは各サービス経由でリアクティブなプロパティバインディングとして公開されています。

## コーディング規約

**コンポーネント構成:**
```qml
import QtQuick
import Quickshell
import qs.Common
import qs.Services

Item {
    id: root

    property type name: value

    signal customSignal(type param)

    Component { /* children */ }
}
```

**サービス（シングルトン）:**
```qml
import QtQuick
import Quickshell
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root

    property bool featureAvailable: false
    property type currentValue: defaultValue

    function performAction(param) { /* implementation */ }
}
```

**ガイドライン:**
- 一貫したスタイリングのため `Theme.propertyName` を使用する
- リアクティブな更新のためサービスプロパティに直接バインドする
- アイコンにはすべて `DIcon` を使用する
- 機能検出とグレースフルデグラデーションを実装する
- インデントはスペース4つ、不要なコメントは書かない

## 翻訳

POEditor を使用した国際化に対応しています。

```bash
export POEDITOR_API_TOKEN="token"
export POEDITOR_PROJECT_ID="id"
python3 scripts/i18nsync.py sync
```

pre-commit フックで翻訳の同期状態がチェックされます。

## ライセンス

MIT License - 詳細は [LICENSE](../LICENSE) を参照してください。
