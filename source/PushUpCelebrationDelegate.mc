import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PushUpCelebrationDelegate - handles early dismissal of celebration view.
// ---------------------------------------------------------------------------
class PushUpCelebrationDelegate extends WatchUi.BehaviorDelegate {

    private var _view as PushUpCelebrationView;

    function initialize(view as PushUpCelebrationView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        _view.onAutoDismiss();
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        _view.onAutoDismiss();
        return true;
    }

    function onSelect() as Boolean {
        _view.onAutoDismiss();
        return true;
    }

    function onBack() as Boolean {
        _view.onAutoDismiss();
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.onAutoDismiss();
        return true;
    }

    function onNextPage() as Boolean {
        _view.onAutoDismiss();
        return true;
    }
}
