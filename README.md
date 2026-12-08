# Dux Modular Shell

<div align="center">
  <a href="https://duxlabs.dev">
    <img src="assets/duxlogo.svg" alt="Dux Modular Shell" width="200">
  </a>

### Wayland向けモダン・デスクトップシェル

[Quickshell](https://quickshell.org/) と [Go](https://go.dev/) で構築され、[dux-qt-base](https://github.com/duxlabs-dev/dux-qt-base) 上で動作します

[![Documentation](https://img.shields.io/badge/docs-duxlabs.dev-9ccbfb?style=for-the-badge&labelColor=101418)](https://duxlabs.dev/docs)
[![GitHub stars](https://img.shields.io/github/stars/duxlabs-dev/dux-shell?style=for-the-badge&labelColor=101418&color=ffd700)](https://github.com/duxlabs-dev/dux-shell/stargazers)
[![GitHub License](https://img.shields.io/github/license/duxlabs-dev/dux-shell?style=for-the-badge&labelColor=101418&color=b9c8da)](https://github.com/duxlabs-dev/dux-shell/blob/master/LICENSE)
[![GitHub release](https://img.shields.io/github/v/release/duxlabs-dev/dux-shell?style=for-the-badge&labelColor=101418&color=9ccbfb)](https://github.com/duxlabs-dev/dux-shell/releases)
[![Arch version](https://img.shields.io/archlinux/v/extra/x86_64/dux-shell?style=for-the-badge&labelColor=101418&color=9ccbfb)](https://archlinux.org/packages/extra/x86_64/dux-shell/)
[![AUR version (git)](<https://img.shields.io/aur/version/dux-shell-git?style=for-the-badge&labelColor=101418&color=9ccbfb&label=AUR%20(git)>)](https://aur.archlinux.org/packages/dux-shell-git)
[![Ko-Fi donate](https://img.shields.io/badge/donate-kofi?style=for-the-badge&logo=ko-fi&logoColor=ffffff&label=ko-fi&labelColor=101418&color=f16061&link=https%3A%2F%2Fko-fi.com%2Fduxlabs)](https://ko-fi.com/duxlabs)
[![Discord](https://img.shields.io/discord/1387519366651842574?style=for-the-badge&labelColor=101418&color=9ccbfb&label=Discord)](https://discord.gg/ppWTpKmPgT)

</div>

Dux Modular Shell（DMS）は、[niri](https://github.com/YaLTeR/niri)、[Hyprland](https://hyprland.org/)、[MangoWC](https://github.com/DreamMaoMao/mangowc)、[Sway](https://swaywm.org)、[labwc](https://labwc.github.io/)、[Scroll](https://github.com/dawsers/scroll)、[Miracle WM](https://github.com/miracle-wm-org/miracle-wm) などのWaylandコンポジタ向けフル機能デスクトップシェルです。通常デスクトップ構築のために組み合わせる waybar、swaylock、swayidle、mako、fuzzel、polkit などを1つに統合して置き換えます。

## リポジトリ構成

シェルUIとコアバックエンドサービスの両方を含むモノレポ構成です。

```
dux-shell/
├── quickshell/         # QMLベースのシェルUI
│   ├── Modules/        # UIコンポーネント（パネル、ウィジェット、オーバーレイ）
│   ├── Services/       # システム連携（オーディオ、ネットワーク、Bluetooth）
│   ├── Widgets/        # 再利用可能なUIコントロール
│   └── Common/         # 共通リソース・テーマ
├── core/               # Go製バックエンドとCLI
│   ├── cmd/            # dms CLI および duxinstall バイナリ
│   ├── internal/       # システム連携、IPC、ディストリビューション対応
│   └── pkg/            # 共通パッケージ
├── distro/             # ディストリビューション向けパッケージング
│   ├── fedora/         # Fedora RPM spec
│   ├── debian/         # Debianパッケージング
│   └── nix/            # NixOS / home-manager モジュール
└── flake.nix           # 宣言的インストール用 Nix flake
```

## 動作イメージ

<div align="center">

https://github.com/user-attachments/assets/d310418b-cc44-4ace-ac0d-2fc0c851291d

</div>

<details><summary><strong>その他のスクリーンショット</strong></summary>

<div align="center">

<img src="https://github.com/user-attachments/assets/203a9678-c3b7-4720-bb97-853a511ac5c8" width="600" alt="デスクトップ" />

<img src="https://github.com/user-attachments/assets/a937cf35-a43b-4558-8c39-5694ff5fcac4" width="600" alt="ダッシュボード" />

<img src="https://github.com/user-attachments/assets/2da00ea1-8921-4473-a2a9-44a44535a822" width="450" alt="ランチャー" />

<img src="https://github.com/user-attachments/assets/732c30de-5f4a-4a2b-a995-c8ab656cecd5" width="600" alt="コントロールセンター" />

</div>

</details>

## インストール

```bash
curl -fsSL https://install.duxlabs.dev | sh
```

Arch、Fedora、Debian、Ubuntu、openSUSE、Gentoo で、コマンド1つでDMSとすべての依存関係をインストールできます。

**FreeBSD:** リポジトリ内にネイティブサポートが含まれています。対応機能やセットアップ手順は [distro/freebsd/README.md](distro/freebsd/README.md) を参照してください。

**[手動インストールガイド](https://duxlabs.dev/docs/dms/installation)**

## 主な機能

**ダイナミックテーマ**
[matugen](https://github.com/InioX/matugen) と dank16 を使用し、壁紙に基づいた配色で GTK、Qt、ターミナル、エディタ（VSCode / VSCodium）などを自動的にテーマ適用します。

**システム監視**
`dms` デーモン内蔵のリアルタイム CPU・RAM・GPU メトリクスおよび温度監視（[dgop](https://github.com/duxlabs-dev/dux-gop) ベース）。検索・管理機能付きプロセス一覧も備えています。

**高機能ランチャー**
アプリケーション、ファイル（[dsearch](https://github.com/duxlabs-dev/dux-search)）、絵文字、起動中ウィンドウ、電卓、コマンドをSpotlight風に検索できます。プラグインで拡張可能です。

**コントロールセンター**
ネットワーク、Bluetooth、オーディオデバイス、ディスプレイ設定、ナイトモードを一元管理できる統合インターフェース。

**スマート通知**
グループ化、リッチテキスト、キーボード操作に対応した通知センター。

**メディア連携**
MPRISプレイヤー操作、カレンダー同期、天気ウィジェット、画像プレビュー付きクリップボード履歴。

**セッション管理**
ロック画面、アイドル検出、AC/バッテリー別の自動ロック・サスペンド設定、および [dux-greeter](https://github.com/duxlabs-dev/dux-greeter) 向け設定フロントエンド。

**プラグインシステム**
[プラグインレジストリ](https://plugins.duxlabs.dev) で機能を拡張できます。DMSは管理下のプラグインと正確なGitコミットを `~/.config/dms/plugins.lock.json` に同期して保持するため、別マシンでも同じプラグイン構成を再現できます。

## 対応コンポジタ

[niri](https://github.com/YaLTeR/niri)、[Hyprland](https://hyprland.org/)、[Sway](https://swaywm.org/)、[MangoWC](https://github.com/DreamMaoMao/mangowc)、[labwc](https://labwc.github.io/)、[Scroll](https://github.com/dawsers/scroll)、[Miracle WM](https://github.com/miracle-wm-org/miracle-wm) で最適に動作し、ワークスペース切替・オーバービュー連携・モニタ管理をフルサポートします。その他のWaylandコンポジタでも一部機能制限付きで動作します。

[コンポジタ設定ガイド](https://duxlabs.dev/docs/dms/compositors)

## コマンドラインインターフェース

コマンドラインやキーバインドからシェルを操作できます。

```bash
dms run              # シェルを起動
dms ipc call spotlight toggle
dms ipc call audio setvolume 50
dms ipc call wallpaper set /path/to/image.jpg
dms brightness list  # 利用可能なディスプレイ一覧を表示
dms plugins search   # プラグインレジストリを検索
dms plugins lock     # ポータブルなプラグインロックファイルを更新
dms plugins restore ~/plugins.lock.json
```

[CLIおよびIPCの完全ドキュメント](https://duxlabs.dev/docs/dms/keybinds-ipc)

## ドキュメント

- **公式サイト:** [duxlabs.dev](https://duxlabs.dev)
- **ドキュメント:** [duxlabs.dev/docs](https://duxlabs.dev/docs/)
- **テーマ設定:** [アプリケーションテーマ](https://duxlabs.dev/docs/dms/application-themes) | [カスタムテーマ](https://duxlabs.dev/docs/dms/custom-themes)
- **プラグイン:** [開発ガイド](https://duxlabs.dev/docs/dms/plugins-overview)
- **支援:** [Ko-fi](https://ko-fi.com/duxlabs)

## Dux プロジェクト群

DMSはDuxスイートの一部であり、その他のコンポーネントは個別リポジトリで管理されています。

- [dux-greeter](https://github.com/duxlabs-dev/dux-greeter) - DMSのデザインに統一された greetd ログイン画面。DMS設定のGreeterタブから設定できます。
- [dux-calendar](https://github.com/duxlabs-dev/dux-calendar) - Duxデスクトップ向けのローカル / Google / Microsoft / CalDAV カレンダー。
- [dux-files](https://github.com/duxlabs-dev/dux-files) - Duxデスクトップ向けファイルマネージャ。FileManager1 およびポータルのファイル選択D-Busサービスも提供します。
- [dgop](https://github.com/duxlabs-dev/dux-gop) - システム監視TUIおよびGoライブラリ。`dms` デーモン内のプロセス一覧とダッシュボードウィジェットを支えています。
- [dsearch](https://github.com/duxlabs-dev/dux-search) - ランチャーのファイル検索結果を支える高速ファイル検索エンジン。
- [dux-qml-common](https://github.com/duxlabs-dev/dux-qml-common) - DMS、dux-greeter、dux-calendar、dux-files で共有されるQMLウィジェット・コンポーネント群。
- [dux-go](https://github.com/duxlabs-dev/dux-go) - シングルバイナリアプリ群の基盤となる共通Goモジュール。

## 開発

各コンポーネントのドキュメントを参照してください。

- **[quickshell/](quickshell/)** - QMLシェル開発、ウィジェット、モジュール
- **[core/](core/)** - Goバックエンド、CLIツール、システム連携
- **[distro/](distro/)** - ディストリビューションパッケージング（Fedora、Debian、NixOS）

エディタ設定、i18nワークフロー、Goスタイルガイドについては [CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。

### ソースからのビルド

**Core + Duxinstall:**

```bash
cd core
make              # dms CLI をビルド
make duxinstall   # インストーラをビルド
```

**Shell:**

```bash
dms qs -p quickshell/
```

**NixOS:**

```nix
{
  inputs.dms.url = "github:duxlabs-dev/dux-shell";

  # home-manager または NixOS 設定で使用
  imports = [ inputs.dms.homeModules.dank-material-shell ];
}
```

## コントリビュート

バグ修正、ウィジェット、機能追加、翻訳、ドキュメント、プラグインなど、あらゆるコントリビューションを歓迎します。

- コードのコントリビュートについては [開発](#開発) および [CONTRIBUTING.md](CONTRIBUTING.md) を参照してください
- 翻訳はPOEditorで管理されています: [DMS on POEditor](https://poeditor.com/join/project/kyeCPTpmJM)
- ドキュメントのコントリビュートについては [dux-docs](https://github.com/duxlabs-dev/dux-docs) を参照してください
- デザインの相談やコントリビュートの質問は [Discord](https://discord.gg/ppWTpKmPgT) へ参加してください

## クレジット

- [quickshell](https://quickshell.org/) - シェルフレームワーク
- [niri](https://github.com/YaLTeR/niri) - スクロール型ウィンドウマネージャ
- [Ly-sec](http://github.com/ly-sec) - [Noctalia](https://github.com/noctalia-dev/noctalia-shell) の壁紙エフェクト
- [soramanew](https://github.com/soramanew) - [Caelestia](https://github.com/caelestia-dots/shell) からの着想
- [end-4](https://github.com/end-4) - [dots-hyprland](https://github.com/end-4/dots-hyprland) からの着想
- [Reverier-Xu](https://github.com/Reverier-Xu) - Fcitx5テーマにおける [Ori-fcitx5](https://github.com/Reverier-Xu/Ori-fcitx5) からの着想

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=duxlabs-dev/dux-shell&type=Date&legend=top-left)](https://www.star-history.com/#duxlabs-dev/dux-shell&Date)

## ライセンス

MIT License - 詳細は [LICENSE](LICENSE) を参照してください。
