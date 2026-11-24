package ui;

class WebView extends H2dProcess {
	public function new(url:String) {
		super();
		new ui.Notification(Lang.untranslated("Not supported on this device"));
		new ui.Notification(Lang.untranslated(url));
		onNextUpdate = destroy;
	}
}
