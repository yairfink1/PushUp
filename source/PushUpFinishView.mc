import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpFinishView - confirmation screen before saving the multi-set workout.
// ---------------------------------------------------------------------------
class PushUpFinishView extends WatchUi.View {

    private var _totalReps     as Number;
    private var _completedSets as Number;
    private var _durationSec   as Number;

    function initialize(totalReps as Number, completedSets as Number, durationSec as Number) {
        View.initialize();
        _totalReps     = totalReps;
        _completedSets = completedSets;
        _durationSec   = durationSec;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;
        var numFont = PushUpTheme.getHeroFont(h);

        // Clear background
        dc.setColor(PushUpTheme.COLOR_BG, PushUpTheme.COLOR_BG);
        dc.clear();

        // 1. Title
        dc.setColor(PushUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, "FINISH?", Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Large Total Reps (white because this is a completed total, not live counting)
        dc.setColor(PushUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_HERO).toNumber(), numFont, _totalReps.toString(), Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Mini-summary (sets · duration)
        var setsLabel = (_completedSets == 1) ? " set · " : " sets · ";
        var summary = _completedSets.toString() + setsLabel + PushUpTheme.formatTime(_durationSec);
        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.58).toNumber(), Graphics.FONT_XTINY, summary, Graphics.TEXT_JUSTIFY_CENTER);

        // 4. 2 o'clock START arc (save cue) + single legible hint inside the bezel
        PushUpTheme.drawStartArc(dc, PushUpTheme.COLOR_LIVE);
        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.74).toNumber(), Graphics.FONT_XTINY, "Down: rest · Back: discard", Graphics.TEXT_JUSTIFY_CENTER);
    }
}
