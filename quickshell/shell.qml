//@ pragma Env QT_WAYLAND_DISABLE_WINDOWDECORATION=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma Env QT_MEDIA_BACKEND=ffmpeg
//@ pragma Env QT_FFMPEG_ENCODING_HW_DEVICE_TYPES=vaapi
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Material
//@ pragma UseQApplication
//@ pragma AppId dev.duxlabs.shell
//@ pragma RenderControl
//@ pragma DiskCache

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.Common
import qs.DCommon.Common as DC
import qs.Modules
import qs.Modules.Lock
import qs.Services

ShellRoot {
    id: entrypoint

    readonly property bool disableHotReload: Quickshell.env("DMS_DISABLE_HOT_RELOAD") === "1" || Quickshell.env("DMS_DISABLE_HOT_RELOAD") === "true"

    readonly property bool shellReady: !!Quickshell.env("NOTIFY_SOCKET") && shellCoreLoader.status === Loader.Ready && dmsShellLoader.status === Loader.Ready && DMSService.isConnected && DMSService.apiVersion >= 38

    property bool blurredWallpaperReady: false
    readonly property bool deferShellUi: !!Quickshell.env("NIRI_SOCKET") && Quickshell.renderControl
    property bool shellUiReleased: false

    Timer {
        id: blurredWallpaperTimer
        interval: 4000
        repeat: false
        onTriggered: entrypoint.blurredWallpaperReady = true
    }

    onShellReadyChanged: {
        if (shellReady) {
            DMSService.sendRequest("shell.ready", {
                "pid": Quickshell.processId
            });
            if (!blurredWallpaperReady) {
                blurredWallpaperTimer.interval = 50;
                blurredWallpaperTimer.restart();
            }
        }
    }

    Binding {
        target: Quickshell
        property: "watchFiles"
        value: !entrypoint.disableHotReload && !IdleService.isShellLocked
    }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        DC.Style.settings = SettingsData;
        DC.I18n.backend = I18n;
        DC.Paths.backend = Paths;
        DC.Log.backend = Log;
        DC.Host.session = SessionService;
        DC.Host.cache = CacheData;
        DC.Host.files = FilesService;
        DC.Host.hyprlandFocusGrab = Qt.binding(() => CompositorService.useHyprlandFocusGrab);
        DC.Host.ownWindowDecorations = Qt.binding(() => SettingsData.floatingWindowTitleBars);
        void IconThemeService.ready;
        // Start SNI registration even when no tray widget is visible.
        void SystemTray.items;
        blurredWallpaperTimer.start();
    }

    Loader {
        id: wallpaperLoader
        asynchronous: false

        sourceComponent: Scope {
            WallpaperBackground {
                onFirstFrameCommitted: {
                    if (entrypoint.deferShellUi && !entrypoint.shellUiReleased)
                        Qt.callLater(entrypoint.releaseShellUi);
                }
            }
            LockPlacementPreparer {}

            Loader {
                active: SettingsData.blurredWallpaperLayer && CompositorService.isNiri && (entrypoint.blurredWallpaperReady || NiriService.inOverview)
                asynchronous: false
                source: "Modules/BlurredWallpaperBackground.qml"
            }
        }
    }

    Loader {
        id: shellCoreLoader
        asynchronous: false
        source: "ShellCore.qml"
    }

    Lock {
        id: sessionLock
    }

    LazyLoader {
        id: polkitAuthModalLoader
        active: false
        source: "Modals/PolkitAuthModal.qml"
        readonly property var loadedModal: item
        onItemChanged: {
            if (!item)
                return;
            PopoutService.polkitAuthModal = item;
        }
    }

    Connections {
        target: PolkitService.agent
        enabled: PolkitService.polkitAvailable

        function onAuthenticationRequestStarted() {
            if (PopoutService.systemUpdatePopout?.shouldBeVisible)
                return;
            polkitAuthModalLoader.active = true;
            if (polkitAuthModalLoader.loadedModal)
                polkitAuthModalLoader.loadedModal.show();
        }
    }

    function releaseShellUi() {
        shellUiReleased = true;
    }

    Timer {
        // A missing or hidden wallpaper must not hold up IPC or the rest of the UI.
        interval: Timing.startupUiFallbackDelay
        running: entrypoint.deferShellUi && !entrypoint.shellUiReleased
        onTriggered: entrypoint.releaseShellUi()
    }

    Loader {
        id: dmsShellLoader
        active: !entrypoint.deferShellUi || entrypoint.shellUiReleased
        asynchronous: false
        source: "DMSShell.qml"
    }

    Connections {
        target: dmsShellLoader.item
        function onLockRequested() {
            sessionLock.activate();
        }
    }

    Binding {
        target: dmsShellLoader.item
        property: "core"
        value: shellCoreLoader.item
        when: dmsShellLoader.status === Loader.Ready
    }
}
