import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpRestTargetView - fine-grained rest target picker in Settings.
//
// Lets the user pick any rest target in 5-second increments (or 0:00 = OFF
// for a pure stopwatch ring) instead of fixed 1-minute jumps.
// ---------------------------------------------------------------------------
class PushUpRestTargetView extends WatchUi.View {

    const STEP_SEC     = 5;
    const BIG_STEP_SEC = 30;
    const MAX_SEC      = 600; // 10:00 ceiling

    private var _targetSec as Number = 0;

    function initialize() {
        View.initialize();
        _targetSec = PushUpStorage.getRestTargetSec();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;

        dc.setColor(PushUpTheme.COLOR_BG, PushUpTheme.COLOR_BG);
        dc.clear();

        // 1. Title
        dc.setColor(PushUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, "REST TARGET", Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Hero value ("OFF" or M:SS)
        dc.setColor(PushUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        if (_targetSec <= 0) {
            dc.drawText(cx, (h * 0.34).toNumber(), Graphics.FONT_LARGE, "OFF", Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.drawText(cx, (h * 0.27).toNumber(), PushUpTheme.getRestTimerFont(h), PushUpTheme.formatTime(_targetSec), Graphics.TEXT_JUSTIFY_CENTER);
        }

        // 3. Mode caption
        var caption = (_targetSec <= 0) ? "Stopwatch only" : "Buzz at target";
        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_SUB_HERO).toNumber(), Graphics.FONT_XTINY, caption, Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Bottom hint & 2 o'clock START arc
        dc.drawText(cx, (h * PushUpTheme.Y_HINT).toNumber(), Graphics.FONT_XTINY, "±5s · Hold Up: +30s", Graphics.TEXT_JUSTIFY_CENTER);
        PushUpTheme.drawStartArc(dc, PushUpTheme.COLOR_LIVE);
    }

    public function increment() as Void {
        _targetSec += STEP_SEC;
        if (_targetSec > MAX_SEC) {
            _targetSec = MAX_SEC;
        }
    }

    public function incrementBig() as Void {
        _targetSec += BIG_STEP_SEC;
        if (_targetSec > MAX_SEC) {
            _targetSec = MAX_SEC;
        }
    }

    public function decrement() as Void {
        _targetSec -= STEP_SEC;
        if (_targetSec < 0) {
            _targetSec = 0;
        }
    }

    public function getTargetSec() as Number {
        return _targetSec;
    }
}

// ---------------------------------------------------------------------------
// PushUpRestTargetDelegate - handles input on the rest target picker screen.
// ---------------------------------------------------------------------------
class PushUpRestTargetDelegate extends WatchUi.BehaviorDelegate {

    private var _view     as PushUpRestTargetView;
    private var _menuItem as WatchUi.MenuItem?;

    function initialize(view as PushUpRestTargetView, menuItem as WatchUi.MenuItem?) {
        BehaviorDelegate.initialize();
        _view     = view;
        _menuItem = menuItem;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        var key = keyEvent.getKey();
        if (key == WatchUi.KEY_UP) {
            _view.increment();
            WatchUi.requestUpdate();
            return true;
        } else if (key == WatchUi.KEY_DOWN) {
            _view.decrement();
            WatchUi.requestUpdate();
            return true;
        } else if (key == WatchUi.KEY_MENU) {
            return onMenu();
        } else if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            return onSelect();
        } else if (key == WatchUi.KEY_ESC) {
            return onBack();
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onPreviousPage() as Boolean {
        _view.increment();
        WatchUi.requestUpdate();
        return true;
    }

    function onNextPage() as Boolean {
        _view.decrement();
        WatchUi.requestUpdate();
        return true;
    }

    function onMenu() as Boolean {
        _view.incrementBig();
        WatchUi.requestUpdate();
        return true;
    }

    function onSelect() as Boolean {
        var sec = _view.getTargetSec();
        PushUpStorage.setRestTargetSec(sec);
        System.println("PushUpRestTarget: saved target=" + sec + "s");

        if (_menuItem != null) {
            var label = (sec > 0)
                ? PushUpTheme.formatTime(sec)
                : (WatchUi.loadResource(Rez.Strings.SettingRestTargetOff) as String);
            _menuItem.setSubLabel(label);
        }

        try {
            if (Attention has :vibrate) {
                var vibeData = [new Attention.VibeProfile(50, 120)] as Array<Attention.VibeProfile>;
                Attention.vibrate(vibeData);
            }
        } catch (e) {
            System.println("PushUpRestTarget: haptic error: " + e.getErrorMessage());
        }

        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
