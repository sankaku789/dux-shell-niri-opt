pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Notifications.Popup
import qs.Modules.Settings.DisplayConfig
import qs.Services
import qs.Widgets

Item {
    id: root

    property var notificationPopupScreens: []

    Timer {
        interval: 200
        running: true
        repeat: false
        onTriggered: {
            DisplayConfigState.hasOutputBackend;
            if (SettingsData.controlCenterWidgets.some(widget => widget.id === "diskUsage" && widget.enabled !== false))
                DgopService.initializeDiskMounts();
            if (SettingsData.controlCenterWidgets.some(widget => widget.id === "user" && widget.enabled !== false && widget.uptime !== false))
                DgopService.dgopAvailable;
            PolkitService.polkitAvailable;
            TrashService.count;
            WallpaperCyclingService.cyclingActive;
            ThemeAutoService.active;
            WellbeingService.tracking;
            BreakReminderService.enabled;
        }
    }

    Variants {
        model: ShellLayout.realScreens

        DPopoutSurface {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: ShellLayout.realScreens

        DTooltipSurface {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: ShellLayout.realScreens

        DContextMenuSurface {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: root.notificationPopupScreens

        delegate: NotificationPopupManager {}
    }
}
