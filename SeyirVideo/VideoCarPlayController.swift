import UIKit
import SwiftUI
import WebKit

/// CarPlay ekranında tam ekran çalışan WKWebView tabanlı tarayıcı + video oynatıcı.
/// Üstte geri/ileri/yenile/ana sayfa/klavye araç çubuğu, altta ise CarPlay'e özel ekran klavyesi bulunur.
final class VideoCarPlayController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {

    // MARK: Sabitler

    private let keyboardHandlerName = "seyirKeyboard"
    private let openHandlerName = "seyirOpen"
    private let toolbarHeight: CGFloat = 52

    private let bgColor = UIColor(red: 0.035, green: 0.050, blue: 0.090, alpha: 1)
    private let toolbarColor = UIColor(red: 0.063, green: 0.086, blue: 0.140, alpha: 0.97)
    private let accentColor = UIColor(red: 0.282, green: 0.902, blue: 0.671, alpha: 1)
    private let hostTextColor = UIColor(red: 0.62, green: 0.67, blue: 0.78, alpha: 1)

    // MARK: Görünümler

    private var webView: WKWebView!
    private let toolbar = UIView()
    private let controlsStack = UIStackView()
    private let backButton = UIButton(type: .system)
    private let forwardButton = UIButton(type: .system)
    private let reloadButton = UIButton(type: .system)
    private let homeButton = UIButton(type: .system)
    private let keyboardButton = UIButton(type: .system)
    private let hostLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .bar)
    private let toolbarSeparator = UIView()

    private let errorView = UIView()
    private let errorLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private let errorHomeButton = UIButton(type: .system)

    private var keyboardHost: UIHostingController<CarKeyboardView>?
    private var progressObservation: NSKeyValueObservation?
    private var isKeyboardVisible = false
    private var failedURL: URL?

    // MARK: Yaşam döngüsü

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = bgColor
        configureWebView()
        configureToolbar()
        configureErrorView()
        configureKeyboard()
        loadStartPage()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let bounds = view.bounds
        let topInset = max(view.safeAreaInsets.top, 0)
        let totalToolbarHeight = toolbarHeight + topInset

        toolbar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: totalToolbarHeight)

        let controlSize: CGFloat = 44
        let controlSpacing: CGFloat = 6
        let controlsWidth = controlSize * 5 + controlSpacing * 4
        controlsStack.frame = CGRect(
            x: 10,
            y: topInset + (toolbarHeight - controlSize) / 2,
            width: controlsWidth,
            height: controlSize
        )

        let labelX = controlsStack.frame.maxX + 14
        hostLabel.frame = CGRect(x: labelX, y: topInset, width: max(0, bounds.width - labelX - 18), height: toolbarHeight)
        progressView.frame = CGRect(x: 0, y: totalToolbarHeight - 3, width: bounds.width, height: 2)
        toolbarSeparator.frame = CGRect(x: 0, y: totalToolbarHeight - 1, width: bounds.width, height: 1)

        let keyboardHeight = isKeyboardVisible ? self.keyboardHeight(for: bounds) : 0
        let contentFrame = CGRect(
            x: 0,
            y: totalToolbarHeight,
            width: bounds.width,
            height: max(0, bounds.height - totalToolbarHeight - keyboardHeight)
        )
        webView.frame = contentFrame
        errorView.frame = contentFrame
        layoutErrorView()

        keyboardHost?.view.frame = CGRect(
            x: 0,
            y: bounds.height - keyboardHeight,
            width: bounds.width,
            height: keyboardHeight
        )
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        view.setNeedsLayout()
    }

    /// CarPlay sahnesi kapanırken döngüyü ve gözlemcileri serbest bırakır.
    func teardown() {
        progressObservation?.invalidate()
        progressObservation = nil
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: keyboardHandlerName)
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: openHandlerName)
    }

    // MARK: Kurulum

    private func configureWebView() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = false
        configuration.allowsAirPlayForMediaPlayback = false
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let controller = WKUserContentController()
        controller.add(self, name: keyboardHandlerName)
        controller.add(self, name: openHandlerName)
        controller.addUserScript(
            WKUserScript(
                source: Self.keyboardHookScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
        )
        configuration.userContentController = controller

        webView = WKWebView(frame: .zero, configuration: configuration)
        let osVersion = UIDevice.current.systemVersion.replacingOccurrences(of: ".", with: "_")
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS \(osVersion) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.scrollView.keyboardDismissMode = .none
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.isHidden = false
        view.addSubview(webView)

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            let progress = Float(webView.estimatedProgress)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.progressView.progress = progress
                self.progressView.isHidden = progress >= 1.0 || progress <= 0.0
            }
        }
    }

    private func configureToolbar() {
        toolbar.backgroundColor = toolbarColor
        view.addSubview(toolbar)

        controlsStack.axis = .horizontal
        controlsStack.alignment = .fill
        controlsStack.distribution = .fillEqually
        controlsStack.spacing = 6
        toolbar.addSubview(controlsStack)

        configure(backButton, systemName: "chevron.left", accessibilityLabel: "Geri", action: #selector(backPressed))
        configure(forwardButton, systemName: "chevron.right", accessibilityLabel: "İleri", action: #selector(forwardPressed))
        configure(reloadButton, systemName: "arrow.clockwise", accessibilityLabel: "Yenile", action: #selector(reloadPressed))
        configure(homeButton, systemName: "house.fill", accessibilityLabel: "Ana sayfa", action: #selector(homePressed))
        configure(keyboardButton, systemName: "keyboard", accessibilityLabel: "Klavye", action: #selector(keyboardPressed))

        for button in [backButton, forwardButton, reloadButton, homeButton, keyboardButton] {
            controlsStack.addArrangedSubview(button)
        }

        hostLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        hostLabel.textColor = hostTextColor
        hostLabel.textAlignment = .right
        hostLabel.lineBreakMode = .byTruncatingMiddle
        hostLabel.text = "Seyir Video"
        toolbar.addSubview(hostLabel)

        progressView.progressTintColor = accentColor
        progressView.trackTintColor = .clear
        progressView.isHidden = true
        toolbar.addSubview(progressView)

        toolbarSeparator.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        toolbar.addSubview(toolbarSeparator)

        refreshNavigationState()
    }

    private func configure(_ button: UIButton, systemName: String, accessibilityLabel: String, action: Selector) {
        let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        button.setImage(UIImage(systemName: systemName, withConfiguration: symbolConfiguration), for: .normal)
        button.tintColor = accentColor
        button.accessibilityLabel = accessibilityLabel
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func configureErrorView() {
        errorView.backgroundColor = bgColor
        errorView.isHidden = true
        view.addSubview(errorView)

        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        errorLabel.textColor = .white
        errorLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        errorView.addSubview(errorLabel)

        styleErrorButton(retryButton, title: "Tekrar Dene", filled: true, action: #selector(retryPressed))
        styleErrorButton(errorHomeButton, title: "Ana Sayfa", filled: false, action: #selector(homePressed))
        errorView.addSubview(retryButton)
        errorView.addSubview(errorHomeButton)
    }

    private func styleErrorButton(_ button: UIButton, title: String, filled: Bool, action: Selector) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        button.layer.cornerRadius = 13
        if filled {
            button.backgroundColor = accentColor
            button.setTitleColor(UIColor(red: 0.024, green: 0.071, blue: 0.110, alpha: 1), for: .normal)
        } else {
            button.backgroundColor = UIColor(red: 0.118, green: 0.157, blue: 0.247, alpha: 1)
            button.setTitleColor(.white, for: .normal)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func layoutErrorView() {
        let width = errorView.bounds.width
        let height = errorView.bounds.height
        guard width > 0, height > 0 else { return }

        let labelHeight: CGFloat = 104
        errorLabel.frame = CGRect(x: 26, y: height * 0.26, width: max(0, width - 52), height: labelHeight)

        let buttonWidth: CGFloat = 150
        let buttonHeight: CGFloat = 50
        let gap: CGFloat = 14
        let buttonsY = errorLabel.frame.maxY + 18
        let totalWidth = buttonWidth * 2 + gap
        retryButton.frame = CGRect(x: (width - totalWidth) / 2, y: buttonsY, width: buttonWidth, height: buttonHeight)
        errorHomeButton.frame = CGRect(x: retryButton.frame.maxX + gap, y: buttonsY, width: buttonWidth, height: buttonHeight)
    }

    private func configureKeyboard() {
        let keyboard = CarKeyboardView(
            onText: { [weak self] text in
                self?.insertText(text)
            },
            onBackspace: { [weak self] in
                self?.deleteBackward()
            },
            onSubmit: { [weak self] in
                self?.submitFocusedField()
            }
        )
        let host = UIHostingController(rootView: keyboard)
        host.view.backgroundColor = UIColor(red: 0.030, green: 0.042, blue: 0.078, alpha: 1)
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        host.view.isHidden = true
        keyboardHost = host
    }

    // MARK: Yükleme

    /// Belirtilen http/https adresini CarPlay ekranında açar.
    func load(url: URL) {
        loadViewIfNeeded()
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        failedURL = url
        setErrorVisible(false)
        let request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30)
        webView.load(request)
        CarVideoSession.shared.updateCurrentURL(url)
    }

    private func loadStartPage() {
        setErrorVisible(false)
        failedURL = nil
        if let startURL = Bundle.main.url(forResource: "start", withExtension: "html") {
            webView.loadFileURL(startURL, allowingReadAccessTo: startURL.deletingLastPathComponent())
        } else {
            webView.loadHTMLString(Self.fallbackHomeHTML, baseURL: nil)
        }
        CarVideoSession.shared.updateCurrentURL(nil)
        hostLabel.text = "Seyir Video"
    }

    private func showError(_ message: String) {
        errorLabel.text = message
        setErrorVisible(true)
        hostLabel.text = "Sayfa açılamadı"
        refreshNavigationState()
    }

    private func setErrorVisible(_ visible: Bool) {
        errorView.isHidden = !visible
    }

    // MARK: Araç çubuğu eylemleri

    @objc private func backPressed() {
        if webView.canGoBack {
            webView.goBack()
        }
    }

    @objc private func forwardPressed() {
        if webView.canGoForward {
            webView.goForward()
        }
    }

    @objc private func reloadPressed() {
        if !errorView.isHidden {
            retryPressed()
        } else if webView.url != nil {
            setErrorVisible(false)
            webView.reload()
        } else {
            loadStartPage()
        }
    }

    @objc private func homePressed() {
        loadStartPage()
    }

    @objc private func retryPressed() {
        if let url = failedURL {
            load(url: url)
        } else {
            loadStartPage()
        }
    }

    @objc private func keyboardPressed() {
        if isKeyboardVisible {
            setKeyboardVisible(false)
        } else {
            setKeyboardVisible(true)
        }
    }

    private func refreshNavigationState() {
        let canBack = webView.canGoBack
        let canForward = webView.canGoForward
        backButton.isEnabled = canBack
        backButton.alpha = canBack ? 1.0 : 0.32
        forwardButton.isEnabled = canForward
        forwardButton.alpha = canForward ? 1.0 : 0.32
    }

    private func updateHostLabel() {
        guard let url = webView.url else {
            hostLabel.text = "Seyir Video"
            return
        }
        if url.isFileURL {
            hostLabel.text = "Ana Sayfa"
            CarVideoSession.shared.updateCurrentURL(nil)
        } else {
            let host = url.host?.replacingOccurrences(of: "www.", with: "") ?? ""
            hostLabel.text = host.isEmpty ? url.absoluteString : host
            CarVideoSession.shared.updateCurrentURL(url)
        }
    }

    // MARK: Klavye

    private func keyboardHeight(for bounds: CGRect) -> CGFloat {
        let desired = min(max(bounds.height * 0.56, 230), 360)
        let maximum = max(180, bounds.height - toolbarHeight - view.safeAreaInsets.top - 108)
        return min(desired, maximum)
    }

    private func setKeyboardVisible(_ visible: Bool) {
        guard isKeyboardVisible != visible else { return }
        isKeyboardVisible = visible
        keyboardHost?.view.isHidden = !visible
        view.setNeedsLayout()
        view.layoutIfNeeded()
        if visible {
            webView.evaluateJavaScript(
                "document.activeElement && document.activeElement.scrollIntoViewIfNeeded && document.activeElement.scrollIntoViewIfNeeded();",
                completionHandler: nil
            )
        }
    }

    private func insertText(_ text: String) {
        guard webView != nil else { return }
        let selector = Selector(("_simulateTextEntered:"))
        if webView.responds(to: selector) {
            _ = webView.perform(selector, with: text)
            return
        }
        let literal = Self.jsStringLiteral(text)
        let script = """
        (function(t){
          var el = document.activeElement;
          if (!el) { return; }
          try { if (document.execCommand('insertText', false, t)) { return; } } catch (err) {}
          if ('value' in el) {
            var s = el.selectionStart; if (s == null) { s = el.value.length; }
            var e = el.selectionEnd; if (e == null) { e = s; }
            el.value = el.value.slice(0, s) + t + el.value.slice(e);
            try { el.selectionStart = el.selectionEnd = s + t.length; } catch (err2) {}
            el.dispatchEvent(new Event('input', { bubbles: true }));
          }
        })(\(literal));
        """
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private func deleteBackward() {
        guard webView != nil else { return }
        let script = """
        (function(){
          var el = document.activeElement;
          if (!el) { return; }
          try { if (document.execCommand('delete')) { return; } } catch (err) {}
          if ('value' in el) {
            var s = el.selectionStart; if (s == null) { s = el.value.length; }
            var e = el.selectionEnd; if (e == null) { e = s; }
            if (e > s) {
              el.value = el.value.slice(0, s) + el.value.slice(e);
            } else if (s > 0) {
              el.value = el.value.slice(0, s - 1) + el.value.slice(s);
              s = s - 1;
            }
            try { el.selectionStart = el.selectionEnd = s; } catch (err2) {}
            el.dispatchEvent(new Event('input', { bubbles: true }));
          }
        })();
        """
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private func submitFocusedField() {
        guard webView != nil else { return }
        let script = """
        (function(){
          var el = document.activeElement;
          if (!el) { return; }
          if (el.form) {
            if (typeof el.form.requestSubmit === 'function') { el.form.requestSubmit(); }
            else { el.form.submit(); }
            return;
          }
          var opts = { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, cancelable: true };
          el.dispatchEvent(new KeyboardEvent('keydown', opts));
          el.dispatchEvent(new KeyboardEvent('keyup', opts));
        })();
        """
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private static func jsStringLiteral(_ value: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [value], options: []),
           let json = String(data: data, encoding: .utf8),
           json.count >= 2 {
            return String(json.dropFirst().dropLast())
        }
        return "\"\""
    }

    // MARK: WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        switch message.name {
        case keyboardHandlerName:
            guard let action = message.body as? String else { return }
            if action == "show" {
                setKeyboardVisible(true)
            } else if action == "hide" {
                setKeyboardVisible(false)
            }
        case openHandlerName:
            guard let input = message.body as? String else { return }
            let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            setKeyboardVisible(false)
            load(url: VideoURLResolver.resolve(trimmed))
        default:
            break
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" || scheme == "file" || scheme == "about" {
            decisionHandler(.allow)
        } else {
            // Uygulama şemaları (youtube://, snssdk..., market://, tel:, mailto: ...) CarPlay penceresinde açılamaz.
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        setKeyboardVisible(false)
        progressView.isHidden = false
        refreshNavigationState()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        refreshNavigationState()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        progressView.isHidden = true
        refreshNavigationState()
        updateHostLabel()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if webView.url != nil {
            webView.reload()
        } else {
            loadStartPage()
        }
    }

    private func handleNavigationError(_ error: Error) {
        if isIgnorable(error) {
            return
        }
        progressView.isHidden = true
        refreshNavigationState()
        showError(Self.friendlyMessage(for: error))
    }

    private func isIgnorable(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return true
        }
        if nsError.domain == "WebKitErrorDomain" && (nsError.code == 102 || nsError.code == 204) {
            return true
        }
        return false
    }

    private static func friendlyMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost:
                return "İnternet bağlantısı yok görünüyor."
            case NSURLErrorTimedOut:
                return "Sayfa zaman aşımına uğradı.\nTekrar deneyin."
            case NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed:
                return "Sunucuya ulaşılamadı.\nAdresi kontrol edip tekrar deneyin."
            case NSURLErrorServerCertificateUntrusted, NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate:
                return "Güvenli bağlantı kurulamadı."
            default:
                break
            }
        }
        return "Sayfa açılamadı.\n\(nsError.localizedDescription)"
    }

    // MARK: WKUIDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // target="_blank" veya window.open bağlantılarını aynı pencerede aç.
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "http" || scheme == "https" {
                load(url: url)
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        // CarPlay penceresinde sistem uyarısı gösterilemeyebilir; JS akışını kilitlememek için hemen onayla.
        print("SeyirVideo JS alert: \(message)")
        completionHandler()
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        print("SeyirVideo JS confirm: \(message)")
        completionHandler(true)
    }

    // MARK: Betikler

    private static let keyboardHookScript = """
    (function() {
      if (window.__seyirKeyboardHooked) { return; }
      window.__seyirKeyboardHooked = true;

      function isTextInput(el) {
        if (!el) { return false; }
        var tag = (el.tagName || '').toUpperCase();
        if (tag === 'TEXTAREA') { return true; }
        if (tag === 'INPUT') {
          var type = (el.getAttribute('type') || 'text').toLowerCase();
          return ['text', 'search', 'url', 'email', 'password', 'tel', 'number'].indexOf(type) !== -1;
        }
        return !!el.isContentEditable;
      }

      function post(message) {
        try { window.webkit.messageHandlers.seyirKeyboard.postMessage(message); } catch (e) {}
      }

      document.addEventListener('focusin', function(event) {
        if (isTextInput(event.target)) { post('show'); }
      }, true);

      document.addEventListener('focusout', function(event) {
        if (!isTextInput(event.target)) { return; }
        setTimeout(function() {
          if (!isTextInput(document.activeElement)) { post('hide'); }
        }, 80);
      }, true);
    })();
    """

    private static let fallbackHomeHTML = """
    <!DOCTYPE html>
    <html lang="tr"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <style>
      body { margin:0; background:#090d17; color:#fff; font-family:-apple-system,Helvetica,Arial,sans-serif;
             display:flex; min-height:100vh; align-items:center; justify-content:center; text-align:center; padding:24px; }
      h1 { font-size:26px; margin:0 0 10px; }
      p { color:#9aa6c2; font-size:16px; line-height:1.5; margin:0; }
    </style></head>
    <body><div><h1>Seyir Video</h1><p>Ana sayfa dosyası bulunamadı. Telefondaki uygulamadan bir adres gönderebilirsiniz.</p></div></body></html>
    """
}
