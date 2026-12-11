import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpManualAddView - manual rep entry screen for logging reps done without
// the watch. Adds to daily/weekly totals without affecting single-set PR or
// creating a Garmin Connect activity.
// ---------------------------------------------------------------------------
class PushUpManualAddView extends WatchUi.View {

    private var _repCount as Number = 10;

    function initialize() {
        View.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;
        var numFont = (h >= 360) ? Graphics.FONT_NUMBER_THAI_HOT : Graphics.FONT_NUMBER_HOT;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.12).toNumber(), Graphics.FONT_SMALL, "ADD REPS", Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.24).toNumber(), numFont, _repCount.toString(), Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.56).toNumber(), Graphics.FONT_XTINY, "UP / DOWN: +/- 1", Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.64).toNumber(), Graphics.FONT_XTINY, "Hold UP: +5", Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.72).toNumber(), Graphics.FONT_XTINY, "START: Add Reps", Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.80).toNumber(), Graphics.FONT_XTINY, "BACK: Cancel", Graphics.TEXT_JUSTIFY_CENTER);
    }

    public function increment() as Void {
        _repCount++;
    }

    public function incrementBy(delta as Number) as Void {
        _repCount += delta;
    }

    public function decrement() as Void {
        if (_repCount > 0) {
            _repCount--;
        }
    }

    public function getRepCount() as Number {
        return _repCount;
    }
}

// ---------------------------------------------------------------------------
// PushUpManualAddDelegate - handles input on the manual rep entry screen.
// ---------------------------------------------------------------------------
class PushUpManualAddDelegate extends WatchUi.BehaviorDelegate {

    private var _view as PushUpManualAddView;

    function initialize(view as PushUpManualAddView) {
        BehaviorDelegate.initialize();
        _view = view;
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
        _view.incrementBy(5);
        WatchUi.requestUpdate();
        return true;
    }

    function onSelect() as Boolean {
        var reps = _view.getRepCount();
        if (reps <= 0) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return true;
        }

        // isSingleSet = false: updates today/week/7-day totals and day/week PRs
        // without touching single-set PR or creating a Garmin Connect activity.
        var prResult = PushUpStorage.addRepsWithPrCheck(reps, false);
        System.println("PushUpManualAdd: added " + reps + " manual reps.");

        try {
            if (Attention has :vibrate) {
                var vibeData = [new Attention.VibeProfile(50, 120)] as Array<Attention.VibeProfile>;
                Attention.vibrate(vibeData);
            }
        } catch (e) {
            System.println("PushUpManualAdd: haptic error: " + e.getErrorMessage());
        }

        WatchUi.popView(WatchUi.SLIDE_DOWN);

        if (prResult[:isPr] as Boolean) {
            var celebView = new PushUpCelebrationView(
                prResult[:title] as String,
                prResult[:value] as Number,
                prResult[:sub] as String
            );
            var celebDelegate = new PushUpCelebrationDelegate(celebView);
            WatchUi.pushView(celebView, celebDelegate, WatchUi.SLIDE_UP);
        }

        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
