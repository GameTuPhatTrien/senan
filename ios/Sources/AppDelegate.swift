import UIKit
import WebKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
  var window: UIWindow?

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let win = UIWindow(frame: UIScreen.main.bounds)
    win.backgroundColor = UIColor(red: 0.07, green: 0.03, blue: 0.02, alpha: 1.0)
    win.rootViewController = SenAnViewController()
    win.makeKeyAndVisible()
    self.window = win
    return true
  }
}

final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
  private let wwwRoot: URL

  init(wwwRoot: URL) {
    self.wwwRoot = wwwRoot
    super.init()
  }

  func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
    guard let url = urlSchemeTask.request.url else {
      urlSchemeTask.didFailWithError(NSError(domain: "SenAn", code: 400))
      return
    }
    var rel = url.path
    if rel.hasPrefix("/") { rel.removeFirst() }
    if rel.isEmpty { rel = "index.html" }

    let target = wwwRoot.appendingPathComponent(rel).standardizedFileURL
    let rootPath = wwwRoot.standardizedFileURL.path
    guard target.path.hasPrefix(rootPath), FileManager.default.fileExists(atPath: target.path),
          let data = try? Data(contentsOf: target) else {
      let resp = HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/plain"])!
      urlSchemeTask.didReceive(resp)
      urlSchemeTask.didReceive(Data("Not Found".utf8))
      urlSchemeTask.didFinish()
      return
    }

    let mime = Self.mimeType(for: target.pathExtension.lowercased())
    let headers: [String: String] = [
      "Content-Type": mime,
      "Content-Length": String(data.count),
      "Access-Control-Allow-Origin": "*",
      "Cache-Control": "public, max-age=86400"
    ]
    let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!
    urlSchemeTask.didReceive(resp)
    urlSchemeTask.didReceive(data)
    urlSchemeTask.didFinish()
  }

  func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}

  private static func mimeType(for ext: String) -> String {
    switch ext {
    case "html", "htm": return "text/html; charset=utf-8"
    case "js": return "application/javascript; charset=utf-8"
    case "css": return "text/css; charset=utf-8"
    case "json": return "application/json; charset=utf-8"
    case "webmanifest": return "application/manifest+json; charset=utf-8"
    case "webp": return "image/webp"
    case "png": return "image/png"
    case "jpg", "jpeg": return "image/jpeg"
    case "svg": return "image/svg+xml"
    case "mp3": return "audio/mpeg"
    case "wav": return "audio/wav"
    case "woff2": return "font/woff2"
    default: return "application/octet-stream"
    }
  }
}

final class SenAnViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
  private var webView: WKWebView!

  override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = UIColor(red: 0.07, green: 0.03, blue: 0.02, alpha: 1.0)

    let config = WKWebViewConfiguration()
    config.allowsInlineMediaPlayback = true
    config.mediaTypesRequiringUserActionForPlayback = []
    config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

    if let www = Bundle.main.resourceURL?.appendingPathComponent("www") {
      config.setURLSchemeHandler(BundleSchemeHandler(wwwRoot: www), forURLScheme: "senan")
    }

    webView = WKWebView(frame: view.bounds, configuration: config)
    webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    webView.isOpaque = false
    webView.backgroundColor = view.backgroundColor
    webView.scrollView.bounces = false
    webView.scrollView.contentInsetAdjustmentBehavior = .never
    webView.navigationDelegate = self
    webView.uiDelegate = self
    view.addSubview(webView)

    if let url = URL(string: "senan://app/index.html") {
      webView.load(URLRequest(url: url))
    }
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
       scheme == "http" || scheme == "https" {
      UIApplication.shared.open(url, options: [:], completionHandler: nil)
      decisionHandler(.cancel)
      return
    }
    decisionHandler(.allow)
  }
}
