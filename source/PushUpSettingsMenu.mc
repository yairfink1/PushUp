import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpSettingsMenu - native Menu2 settings view.
// ---------------------------------------------------------------------------
class PushUpSettingsMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (item instanceof WatchUi.ToggleMenuItem) {
            if (id != null && id.equals("save_to_connect")) {
                var enabled = (item as WatchUi.ToggleMenuItem).isEnabled();
                PushUpStorage.setSaveToConnect(enabled);
                System.println("PushUpSettings: saveToConnect set to " + enabled);
            }
        } else if (id != null && id.equals("rest_target")) {
            var restTargetView = new PushUpRestTargetView();
            var restTargetDelegate = new PushUpRestTargetDelegate(restTargetView, item);
            WatchUi.pushView(restTargetView, restTargetDelegate, WatchUi.SLIDE_UP);
        } else if (id != null && id.equals("manual_add")) {
            var manualView = new PushUpManualAddView();
            var manualDelegate = new PushUpManualAddDelegate(manualView);
            WatchUi.pushView(manualView, manualDelegate, WatchUi.SLIDE_UP);
        } else if (id != null && id.equals("support_dev")) {
            var supportView = new PushUpSupportView();
            var supportDelegate = new PushUpSupportDelegate();
            WatchUi.pushView(supportView, supportDelegate, WatchUi.SLIDE_UP);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

module PushUpSettingsHelper {
    function pushSettingsMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => WatchUi.loadResource(Rez.Strings.SettingsTitle) as String });

        menu.addItem(new WatchUi.ToggleMenuItem(
            WatchUi.loadResource(Rez.Strings.SettingSaveToConnectTitle) as String,
            {
                :enabled  => WatchUi.loadResource(Rez.Strings.SettingSaveToConnectOn) as String,
                :disabled => WatchUi.loadResource(Rez.Strings.SettingSaveToConnectOff) as String
            },
            "save_to_connect",
            PushUpStorage.getSaveToConnect(),
            {}
        ));

        var restTargetSec = PushUpStorage.getRestTargetSec();
        var restSub = (restTargetSec > 0)
            ? PushUpTheme.formatTime(restTargetSec)
            : (WatchUi.loadResource(Rez.Strings.SettingRestTargetOff) as String);
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingRestTargetTitle) as String,
            restSub,
            "rest_target",
            {}
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingManualAddTitle) as String,
            WatchUi.loadResource(Rez.Strings.SettingManualAddSub) as String,
            "manual_add",
            {}
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingSupportTitle) as String,
            WatchUi.loadResource(Rez.Strings.SettingSupportSub) as String,
            "support_dev",
            {}
        ));

        WatchUi.pushView(menu, new PushUpSettingsMenuDelegate(), WatchUi.SLIDE_UP);
    }
}
