import NadaCore
import WebKit

protocol BrowserModule: AnyObject {
    var commands: [ModuleCommand] { get }
    var settings: [Setting] { get }
    func configure(_ configuration: WKWebViewConfiguration)
    func commands(on site: String) -> [ModuleCommand]
    func run(_ commandID: String)
    func run(_ commandID: String, on site: String, pages: [WKWebView])
    func prepare(_ preferences: WKWebpagePreferences, for url: URL?)
    func changeSetting(_ settingID: String)
    func whenReady(_ action: @escaping () -> Void)
    func preferencesChanged()
}

extension BrowserModule {
    func whenReady(_ action: @escaping () -> Void) {
        action()
    }

    func preferencesChanged() {}

    func commands(on site: String) -> [ModuleCommand] {
        []
    }

    func run(_ commandID: String, on site: String, pages: [WKWebView]) {}

    func prepare(_ preferences: WKWebpagePreferences, for url: URL?) {}
}
