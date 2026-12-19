import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpRestView - rest timer between sets in Multi-Set Workout mode.
// ---------------------------------------------------------------------------
class PushUpRestView extends WatchUi.View {

    private var _restSeconds  as Number = 0;
    private var _lastSetReps  as Number = 0;
    private var _totalReps    as Number = 0;
    private var _currentSet   as Number = 1;
    private var _targetSec    as Number = 0;

    function initialize(lastSetReps as Number, totalReps as Number, nextSetNumber as Number) {
        View.initialize();
        _lastSetReps = lastSetReps;
        _totalReps   = totalReps;
        _currentSet  = nextSetNumber;
        _targetSec   = PushUpStorage.getRestTargetSec();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    public function setRestSeconds(seconds as Number) as Void {
        _restSeconds = seconds;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;

        // Clear background
        dc.setColor(PushUpTheme.COLOR_BG, PushUpTheme.COLOR_BG);
        dc.clear();

        // 1. Circular rest progress ring + 2 o'clock START arc.
        // In default stopwatch mode (_targetSec == 0), sweep once every 60s.
        var progress   = 0.0f;
        var ringColor  = PushUpTheme.COLOR_REST;
        var headerText = "REST";

        if (_targetSec > 0) {
            var isReady = (_restSeconds >= _targetSec);
            progress = _restSeconds.toFloat() / _targetSec.toFloat();
            if (isReady) {
                ringColor  = PushUpTheme.COLOR_LIVE;
                headerText = "READY";
            }
        } else {
            var secInMin = _restSeconds % 60;
            progress = (_restSeconds > 0 && secInMin == 0) ? 1.0f : (secInMin.toFloat() / 60.0f);
        }

        PushUpTheme.drawBezelRing(dc, progress, PushUpTheme.COLOR_MUTED, ringColor);
        PushUpTheme.drawStartArcOverRing(dc, PushUpTheme.COLOR_LIVE);

        // 2. Header: "REST" (or "READY" when optional target is reached)
        dc.setColor(ringColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, headerText, Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Rest Timer (M:SS)
        var timerStr = PushUpTheme.formatTime(_restSeconds);
        dc.setColor(PushUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.27).toNumber(), PushUpTheme.getRestTimerFont(h), timerStr, Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Calm summary line
        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.58).toNumber(), Graphics.FONT_XTINY, "Last " + _lastSetReps + " · Total " + _totalReps, Graphics.TEXT_JUSTIFY_CENTER);

        // 5. Next set cue & finish hint
        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.69).toNumber(), Graphics.FONT_XTINY, "Next: Set " + _currentSet, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_HINT).toNumber(), Graphics.FONT_XTINY, "Back: finish", Graphics.TEXT_JUSTIFY_CENTER);
    }
}
