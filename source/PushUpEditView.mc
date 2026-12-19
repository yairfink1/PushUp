import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpEditView - post-set confirmation and rep adjustment screen.
// ---------------------------------------------------------------------------
class PushUpEditView extends WatchUi.View {

    private var _repCount   as Number;
    private var _isMultiSet as Boolean = false;
    private var _setNumber  as Number  = 1;

    function initialize(detectedReps as Number, isMultiSet as Boolean, setNumber as Number) {
        View.initialize();
        _repCount   = detectedReps;
        _isMultiSet = isMultiSet;
        _setNumber  = setNumber;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;
        var numFont = PushUpTheme.getHeroFont(h);

        // Background
        dc.setColor(PushUpTheme.COLOR_BG, PushUpTheme.COLOR_BG);
        dc.clear();

        var isPr = (_repCount > PushUpStorage.getPrSet());
        if (isPr) {
            PushUpTheme.drawBezelRing(dc, 1.0f, PushUpTheme.COLOR_MUTED, PushUpTheme.COLOR_PR);
        }

        // 1. Title
        var titleText = _isMultiSet ? ("SET " + _setNumber + " DONE") : "SET DONE";
        dc.setColor(PushUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, titleText, Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Large editable rep count (true gold only when beating PR)
        var repColor = isPr ? PushUpTheme.COLOR_PR : PushUpTheme.COLOR_PRIMARY;
        dc.setColor(repColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_HERO).toNumber(), numFont, _repCount.toString(), Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Unit caption
        dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PushUpTheme.Y_SUB_HERO).toNumber(), Graphics.FONT_XTINY, (_repCount == 1) ? "rep" : "reps", Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Optional PR trophy badge & 2 o'clock START arc.
        // Hide hint in PR state so ring, trophy, and NEW PR have breathing room;
        // cut a black gap in the PR ring so it never collides with the START arc.
        if (isPr) {
            var prY = (h * 0.72).toNumber();
            PushUpTheme.drawTrophy(dc, cx - 48, prY, 16, PushUpTheme.COLOR_PR);
            dc.setColor(PushUpTheme.COLOR_PR, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx + 12, prY, Graphics.FONT_XTINY, "NEW PR", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            PushUpTheme.drawStartArcOverRing(dc, PushUpTheme.COLOR_LIVE);
        } else {
            dc.setColor(PushUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * PushUpTheme.Y_HINT).toNumber(), Graphics.FONT_XTINY, "±1 · Back: discard", Graphics.TEXT_JUSTIFY_CENTER);
            PushUpTheme.drawStartArc(dc, PushUpTheme.COLOR_LIVE);
        }
    }

    public function increment() as Void {
        _repCount++;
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
