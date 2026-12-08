# DMS バックエンド & CLI

Dux Modular Shell のシステム連携、IPC、インストールツールを提供するGo製バックエンドです。

**プロジェクト概要とインストール手順は [ルート README](../README.md) を参照してください。**

## コンポーネント

**dms CLI**
シェル管理とシステム制御を行うコマンドラインインターフェース兼デーモン。

**duxinstall**
Arch、Fedora、Debian、Ubuntu、openSUSE、Gentoo、Void に対応したディストリビューション自動認識インストーラ。対話式TUIとCLIフラグによるヘッドレス（無人）モードの両方をサポートします。

## システム連携

### Wayland プロトコル（クライアント）

すべてのWaylandプロトコルはコンポジタへ接続するクライアントとして利用します。

| プロトコル | 用途 |
| --- | --- |
| `wlr-gamma-control-unstable-v1` | ナイトモードの色温度制御 |
| `wlr-screencopy-unstable-v1` | カラーピッカー / スクリーンショット用の画面キャプチャ |
| `wlr-layer-shell-unstable-v1` | カラーピッカーUI / スクリーンショット用オーバーレイサーフェス |
| `wlr-output-management-unstable-v1` | ディスプレイ設定 |
| `wlr-output-power-management-unstable-v1` | DPMS オン/オフ CLI |
| `wp-viewporter` | 分数スケーリング対応（カラーピッカー / スクリーンショットUI） |
| `keyboard-shortcuts-inhibit-unstable-v1` | カラーピッカー / スクリーンショット中のコンポジタショートカット抑止 |
| `ext-data-control-v1` | クリップボード履歴と永続化 |
| `ext-workspace-v1` | ワークスペース連携 |
| `dwl-ipc-unstable-v2` | dwl / MangoWC のタグ・出力向けIPC |

### D-Bus インターフェース

**クライアント（外部サービスの利用）:**

| インターフェース | 用途 |
| --- | --- |
| `org.bluez` | ペアリングエージェント付きBluetooth管理 |
| `org.freedesktop.NetworkManager` | ネットワーク管理 |
| `net.connman.iwd` | iwd Wi-Fiバックエンド |
| `org.freedesktop.network1` | systemd-networkd 連携 |
| `org.freedesktop.login1` | セッション制御、スリープ抑止、輝度制御 |
| `org.freedesktop.Accounts` | ユーザーアカウント情報 |
| `org.freedesktop.portal.Desktop` | デスクトップ外観設定（カラースキーム） |
| CUPS（IPP + D-Bus） | ジョブ通知付きプリンタ管理 |

**サーバー（独自実装インターフェース）:**

| インターフェース | 用途 |
| --- | --- |
| `org.freedesktop.ScreenSaver` | 動画再生時のスクリーンセーバー抑止 |

シェルとの通信にはUnixソケット上の独自JSON IPC APIを使用します。

### ハードウェア制御

| サブシステム | 方式 | 用途 |
| --- | --- | --- |
| DDC/CI | I2C直接制御 | 外部モニタの輝度調整 |
| Backlight | logind または sysfs | 内蔵ディスプレイの輝度調整 |
| evdev | `/dev/input/event*` | キーボード状態（Caps Lock LED） |
| udev | netlink 監視 | バックライトデバイスの変更検知（OSD用） |

### プラグインシステム

- プラグインレジストリ連携
- プラグインのライフサイクル管理
- 設定の永続化

## CLI コマンド

- `dms run [-d]` - シェルを起動（`-d` でデーモン起動）
- `dms restart` / `dms kill` - 実行中プロセスの管理
- `dms ipc <command>` - IPCコマンドの送信（ランチャー切替、通知など）
- `dms plugins [install|browse|search|lock|restore]` - プラグイン管理とポータブルなリビジョン固定ロックファイル操作
- `dms brightness [list|set]` - ディスプレイ / モニタ輝度の制御
- `dms color pick` - ネイティブカラーピッカー（下記参照）
- `dms update` - DMSおよび依存関係の更新（ディストリビューションパッケージ版では無効）
- `dms greeter` - 非推奨。独立バイナリの [dms-greeter](https://github.com/duxlabs-dev/dux-greeter) へ転送されます

### カラーピッカー

外部依存なしのネイティブWaylandカラーピッカー（拡大鏡付き）。HiDPIおよび分数スケーリングに対応しています。

```bash
dms color pick              # 色を取得しHEX形式で出力
dms color pick --rgb        # RGB形式で出力 (255 128 64)
dms color pick --hsv        # HSV形式で出力 (24 75% 100%)
dms color pick --json       # 全フォーマットをJSON出力
dms color pick -a           # クリップボードへ自動コピー
```

画面プレビューには選択した形式が表示されます。JSON出力には HEX、RGB、HSL、HSV、CMYK が含まれます。

## ビルド

Go 1.25 以上が必要です。

**開発ビルド:**

```bash
make              # dms CLI をビルド
make duxinstall   # インストーラをビルド
make test         # テストを実行
```

**配布ビルド:**

```bash
make dist         # アップデート機能なしでビルド
```

`bin/dms-linux-amd64` および `bin/dms-linux-arm64` が生成されます。

**インストール:**

```bash
sudo make install  # /usr/local/bin/dms へインストール
```

## 開発

**pre-commit フックの設定:**

```bash
git config core.hooksPath .githooks
```

`core/` 配下のファイルがステージされている場合、コミット前に `gofmt`、`golangci-lint`、テスト、ビルドが自動実行されます。

**Waylandプロトコルバインディングの再生成:**

プロトコルXMLファイルは `internal/proto/xml/` にあります。バインディングは [dankgo](https://github.com/duxlabs-dev/dux-go) の `go-wayland-scanner` で生成します。

```bash
go run github.com/duxlabs-dev/dux-go/cmd/go-wayland-scanner@latest \
  -i internal/proto/xml/wlr-gamma-control-unstable-v1.xml \
  -pkg wlr_gamma_control -o internal/proto/wlr_gamma_control/gamma_control.go
```

**モジュール構成:**

- `cmd/` - バイナリエントリポイント（`dms`、`duxinstall`）
- `internal/distros/` - ディストリビューション別インストールロジック
- `internal/proto/` - Waylandプロトコルバインディング
- `pkg/` - 共通パッケージ

## duxinstall によるインストール

**対話モード（TUI）:**

```bash
curl -fsSL https://install.duxlabs.dev | sh
```

**ヘッドレス（無人）モード:**

ヘッドレスモードでは、権限昇格ツール（`sudo`、`doas`、`run0`）の認証キャッシュまたはパスワードなし設定が必要です。`sudo` の場合は先に `sudo -v` を実行してください。

```bash
sudo -v && curl -fsSL https://install.duxlabs.dev | sh -s -- -c niri -t ghostty -y
sudo -v && curl -fsSL https://install.duxlabs.dev | sh -s -- -c hyprland -t kitty --dux-greeter -y
sudo -v && curl -fsSL https://install.duxlabs.dev | sh -s -- -c niri -t ghostty --git-deps niri --all-features -y
```

| フラグ | 短縮形 | 説明 |
| --- | --- | --- |
| `--compositor <niri\|hyprland\|mango>` | `-c` | インストールするコンポジタ / WM（ヘッドレス時必須） |
| `--term <ghostty\|kitty\|alacritty>` | `-t` | ターミナルエミュレータ（ヘッドレス時必須） |
| `--privesc <sudo\|doas\|run0>` | | 権限昇格ツール（デフォルト: 自動検出） |
| `--git` | | git版が存在するすべての依存関係をgit版でインストール |
| `--git-deps <name,...>` | | 指定した依存関係のみgit版でインストール（例: `niri,hyprland`） |
| `--all-features` | | すべてのオプション依存関係を有効化（`dux-greeter`、`dux-search`、`dux-calendar`、`dux-files`） |
| `--dux-greeter` | | `dux-greeter` をインストール |
| `--dux-search` | | `dux-search` をインストールしユーザーインデックスサービスを有効化 |
| `--dux-calendar` | | `dux-calendar` をインストール |
| `--dux-files` | | `dux-files`（dfiles ファイルマネージャ）をインストール |
| `--include-deps <name,...>` | | オプション依存関係を有効化（例: `dux-greeter`） |
| `--exclude-deps <name,...>` | | 指定した依存関係をスキップ |
| `--replace-configs <name,...>` | | 指定した設定ファイルを上書き（`--replace-configs-all` と併用不可） |
| `--replace-configs-all` | | すべての設定ファイルを上書き（`--replace-configs` と併用不可） |
| `--yes` | `-y` | ヘッドレスモード必須。対話プロンプトなしでインストールを承認 |

ヘッドレスモードでは `--yes` が必須です。指定しない場合エラーで終了します。
設定ファイルは `--replace-configs` または `--replace-configs-all` を指定しない限り上書きされません。
オプションパッケージ（`dux-greeter`、`dux-search`、`dux-calendar`、`dux-files`）はデフォルト無効です。専用フラグ、`--include-deps`、または `--all-features` で有効化してください。
旧フラグ（`--dms-greeter`、`--danksearch`、`--dankcalendar`）および旧依存名も引き続き動作しますが非推奨です。

フラグを何も指定せずに実行すると、`duxinstall` は対話式TUIを起動します。

### ヘッドレスモードのバリデーション規則

`--compositor` または `--term` を指定するとヘッドレスモードになります。

- `--compositor` と `--term` は両方必須です。片方のみの場合はエラーになります。
- ヘッドレス専用フラグ（`--privesc`、`--git`、`--git-deps`、`--all-features`、`--include-deps`、`--exclude-deps`、`--replace-configs`、`--replace-configs-all`、`--yes`、`--dux-search`、`--dux-calendar`、`--dux-files`、`--dux-greeter` および非推奨エイリアス）はTUIモードでは拒否されます。
- 位置引数は受け付けません。

### ログファイルの保存先

`duxinstall` はデフォルトで `/tmp` にログを書き出します。
環境変数 `DUXINSTALL_LOG_DIR` を設定するとログ出力先を変更できます。

## 対応ディストリビューション

Arch、Fedora、Debian、Ubuntu、openSUSE、Gentoo、Void（および派生ディストリビューション）

**Arch Linux**
システムパッケージには `pacman` を使用し、AURパッケージはAURヘルパーなしで `makepkg` によりビルドします。

**Fedora**
COPRリポジトリ（`duxlabs/dux-repo`、および `duxlabs/dms` またはgitビルド用の `duxlabs/dms-git`）を使用します。

**Ubuntu**
PPAサポートが必要です。ほとんどのパッケージをソースからビルドするため初回インストールに時間がかかります。

**Debian**
Debian 13+（Trixie）、testing、sid に対応。`dux-qt-base` や関連ツールはOBS経由で提供されます。

**openSUSE**
ほとんどのパッケージが標準リポジトリにあり、ビルドは最小限で済みます。

**Gentoo**
Portage と GURU オーバーレイを使用し、USEフラグを自動設定します。システム構成によって結果が異なる場合があります。

**Void Linux**
XBPS と DMS / Dux Labs のセルフホストリポジトリを使用します。

インストール中のディストリビューション固有の詳細はインストーラの出力を確認してください。
