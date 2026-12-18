import UIKit
import WebKit
import SafariServices
import Network

final class MainViewController: UIViewController {
    // MARK: - State
    private var selectedDestination: WebsiteDestination = .christmas
    private var lastOpenedDestination: WebsiteDestination?
    private var hasOpenedWebsite = false
    private var restoreScrollY: [WebsiteDestination: CGFloat] = [:]
    private var savedURL: [WebsiteDestination: String] = [:]
    private var isOnline = true
    private var didFinishFirstLoad = false

    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.kietlovengoc.network-monitor")

    // MARK: - UI
    private let rootStack = UIStackView()
    private let headerStack = UIStackView()
    private let eyebrowLabel = UILabel()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let contentHost = UIView()
    private let homeScrollView = UIScrollView()
    private let homeContentStack = UIStackView()
    private let heroCard = UIView()
    private let heroImageView = UIImageView()
    private let heroShade = UIView()
    private let heroTitleLabel = UILabel()
    private let heroSubtitleLabel = UILabel()
    private let cardsStack = UIStackView()
    private let webContainer = UIView()
    private let webHeader = UIStackView()
    private let closeButton = UIButton(type: .system)
    private let webTitleStack = UIStackView()
    private let webTitleLabel = UILabel()
    private let webSubtitleLabel = UILabel()
    private let historyBackButton = UIButton(type: .system)
    private let historyForwardButton = UIButton(type: .system)
    private let reloadButton = UIButton(type: .system)
    private let progressView = UIProgressView(progressViewStyle: .bar)
    private let bottomBar = UIStackView()
    private let networkBanner = UILabel()
    private let errorOverlay = UIView()
    private let errorTitleLabel = UILabel()
    private let errorMessageLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)

    private var webView: WKWebView!
    private var progressObservation: NSKeyValueObservation?
    private let refreshControl = UIRefreshControl()
    private var destinationButtons: [WebsiteDestination: UIButton] = [:]

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = AppTheme.background
        navigationController?.setNavigationBarHidden(true, animated: false)

        loadSavedState()
        buildWebView()
        buildInterface()
        startNetworkMonitoring()
        registerLifecycleNotifications()
        updateNetworkUI()
        updateDestinationButtons()
        showHome()
    }

    deinit {
        progressObservation?.invalidate()
        monitor.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    // MARK: - Setup
    private func loadSavedState() {
        if let raw = UserDefaults.standard.string(forKey: "lastOpenedDestination"),
           let destination = WebsiteDestination(rawValue: raw) {
            lastOpenedDestination = destination
        }

        for destination in WebsiteDestination.allCases {
            let urlKey = "savedURL_\(destination.rawValue)"
            if let value = UserDefaults.standard.string(forKey: urlKey), isAllowed(value, for: destination) {
                savedURL[destination] = value
            }
            let scrollKey = "savedScroll_\(destination.rawValue)"
            let scroll = UserDefaults.standard.double(forKey: scrollKey)
            restoreScrollY[destination] = CGFloat(max(0, scroll))
        }
    }

    private func buildWebView() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.backgroundColor = AppTheme.background
        webView.isOpaque = false
        webView.scrollView.backgroundColor = AppTheme.background
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.alwaysBounceVertical = true
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.refreshControl = refreshControl
        refreshControl.tintColor = AppTheme.pink
        refreshControl.addTarget(self, action: #selector(refreshPage), for: .valueChanged)

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.progressView.progress = Float(webView.estimatedProgress)
                self.progressView.isHidden = webView.estimatedProgress >= 1
                if webView.estimatedProgress >= 1 {
                    self.progressView.setProgress(0, animated: false)
                }
            }
        }
    }

    private func buildInterface() {
        rootStack.axis = .vertical
        rootStack.spacing = 0
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            rootStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            rootStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        buildHeader()
        buildContent()
        buildBottomBar()

        rootStack.addArrangedSubview(headerStack)
        rootStack.addArrangedSubview(networkBanner)
        rootStack.addArrangedSubview(contentHost)
        rootStack.addArrangedSubview(bottomBar)

        networkBanner.isHidden = true
        networkBanner.backgroundColor = UIColor(red: 0.34, green: 0.17, blue: 0.23, alpha: 1)
        networkBanner.textColor = AppTheme.text
        networkBanner.font = .systemFont(ofSize: 12, weight: .semibold)
        networkBanner.textAlignment = .center
        networkBanner.numberOfLines = 1
        networkBanner.heightAnchor.constraint(equalToConstant: 28).isActive = true

        contentHost.translatesAutoresizingMaskIntoConstraints = false
        contentHost.clipsToBounds = true
        rootStack.setCustomSpacing(0, after: headerStack)
        rootStack.setCustomSpacing(0, after: networkBanner)
    }

    private func buildHeader() {
        headerStack.axis = .vertical
        headerStack.spacing = 5
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        headerStack.layoutMargins = UIEdgeInsets(top: 12, left: 22, bottom: 15, right: 22)
        headerStack.isLayoutMarginsRelativeArrangement = true

        eyebrowLabel.text = "A LITTLE PLACE FOR US"
        eyebrowLabel.font = .systemFont(ofSize: 9, weight: .bold)
        eyebrowLabel.textColor = AppTheme.pink
        eyebrowLabel.text = "A LITTLE PLACE FOR US  ·  EST. WITH LOVE"
        eyebrowLabel.characterSpacing(1.4)

        titleLabel.text = "Kiệt  ♥  Ngọc"
        titleLabel.font = .systemFont(ofSize: 29, weight: .bold)
        titleLabel.textColor = AppTheme.text

        subtitleLabel.text = "Hai thế giới nhỏ, dành riêng cho Ngọc."
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .regular)
        subtitleLabel.textColor = AppTheme.muted

        headerStack.addArrangedSubview(eyebrowLabel)
        headerStack.addArrangedSubview(titleLabel)
        headerStack.addArrangedSubview(subtitleLabel)
    }

    private func buildContent() {
        contentHost.addSubview(homeScrollView)
        contentHost.addSubview(webContainer)
        homeScrollView.translatesAutoresizingMaskIntoConstraints = false
        webContainer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            homeScrollView.leadingAnchor.constraint(equalTo: contentHost.leadingAnchor),
            homeScrollView.trailingAnchor.constraint(equalTo: contentHost.trailingAnchor),
            homeScrollView.topAnchor.constraint(equalTo: contentHost.topAnchor),
            homeScrollView.bottomAnchor.constraint(equalTo: contentHost.bottomAnchor),
            webContainer.leadingAnchor.constraint(equalTo: contentHost.leadingAnchor),
            webContainer.trailingAnchor.constraint(equalTo: contentHost.trailingAnchor),
            webContainer.topAnchor.constraint(equalTo: contentHost.topAnchor),
            webContainer.bottomAnchor.constraint(equalTo: contentHost.bottomAnchor)
        ])

        homeScrollView.showsVerticalScrollIndicator = false
        homeScrollView.contentInsetAdjustmentBehavior = .never
        homeScrollView.contentInset = UIEdgeInsets(top: 2, left: 0, bottom: 18, right: 0)
        homeScrollView.addSubview(homeContentStack)
        homeContentStack.axis = .vertical
        homeContentStack.spacing = 18
        homeContentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            homeContentStack.leadingAnchor.constraint(equalTo: homeScrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            homeContentStack.trailingAnchor.constraint(equalTo: homeScrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            homeContentStack.topAnchor.constraint(equalTo: homeScrollView.contentLayoutGuide.topAnchor, constant: 4),
            homeContentStack.bottomAnchor.constraint(equalTo: homeScrollView.contentLayoutGuide.bottomAnchor, constant: -4),
            homeContentStack.widthAnchor.constraint(equalTo: homeScrollView.frameLayoutGuide.widthAnchor, constant: -40)
        ])

        buildHeroCard()
        buildDestinationCards()
        homeContentStack.addArrangedSubview(heroCard)
        homeContentStack.addArrangedSubview(cardsStack)

        NSLayoutConstraint.activate([
            heroCard.heightAnchor.constraint(equalToConstant: 205)
        ])

        buildWebContainer()
        webContainer.isHidden = true
    }

    private func buildHeroCard() {
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.backgroundColor = AppTheme.surface
        heroCard.layer.cornerRadius = 24
        heroCard.layer.borderWidth = 1
        heroCard.layer.borderColor = AppTheme.border.cgColor
        heroCard.clipsToBounds = true

        heroImageView.translatesAutoresizingMaskIntoConstraints = false
        heroImageView.image = UIImage(named: "CouplePhoto")
        heroImageView.contentMode = .scaleAspectFill
        heroImageView.clipsToBounds = true
        heroCard.addSubview(heroImageView)

        heroShade.translatesAutoresizingMaskIntoConstraints = false
        heroShade.backgroundColor = UIColor.black.withAlphaComponent(0.28)
        heroCard.addSubview(heroShade)

        heroTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        heroTitleLabel.text = "Một góc nhỏ dành riêng cho Ngọc"
        heroTitleLabel.textColor = .white
        heroTitleLabel.font = .systemFont(ofSize: 21, weight: .bold)
        heroTitleLabel.numberOfLines = 2

        heroSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        heroSubtitleLabel.text = "Made with love, from Kiệt.  ♥"
        heroSubtitleLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        heroSubtitleLabel.font = .systemFont(ofSize: 12, weight: .medium)

        heroCard.addSubview(heroTitleLabel)
        heroCard.addSubview(heroSubtitleLabel)

        NSLayoutConstraint.activate([
            heroImageView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            heroImageView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            heroImageView.topAnchor.constraint(equalTo: heroCard.topAnchor),
            heroImageView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),
            heroShade.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            heroShade.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            heroShade.topAnchor.constraint(equalTo: heroCard.topAnchor),
            heroShade.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),
            heroTitleLabel.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 19),
            heroTitleLabel.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -19),
            heroTitleLabel.bottomAnchor.constraint(equalTo: heroSubtitleLabel.topAnchor, constant: -5),
            heroSubtitleLabel.leadingAnchor.constraint(equalTo: heroTitleLabel.leadingAnchor),
            heroSubtitleLabel.trailingAnchor.constraint(equalTo: heroTitleLabel.trailingAnchor),
            heroSubtitleLabel.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -18)
        ])
    }

    private func buildDestinationCards() {
        cardsStack.axis = .vertical
        cardsStack.spacing = 11
        cardsStack.translatesAutoresizingMaskIntoConstraints = false

        for destination in WebsiteDestination.allCases {
            let card = makeDestinationCard(destination)
            cardsStack.addArrangedSubview(card)
            card.heightAnchor.constraint(equalToConstant: 88).isActive = true
        }
    }

    private func makeDestinationCard(_ destination: WebsiteDestination) -> UIButton {
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.backgroundColor = AppTheme.surface
        button.layer.cornerRadius = 20
        button.layer.borderWidth = 1
        button.layer.borderColor = AppTheme.border.cgColor
        button.clipsToBounds = true
        button.accessibilityLabel = "Mở mục \(destination.title)"
        button.tag = destination == .christmas ? 1 : 2
        button.addTarget(self, action: #selector(destinationCardTapped(_:)), for: .touchUpInside)

        let number = UILabel()
        number.translatesAutoresizingMaskIntoConstraints = false
        number.text = destination.number
        number.textColor = AppTheme.pink
        number.font = .monospacedSystemFont(ofSize: 10, weight: .bold)
        number.textAlignment = .center
        number.backgroundColor = AppTheme.surfaceRaised
        number.layer.cornerRadius = 14
        number.clipsToBounds = true
        number.layer.borderWidth = 1
        number.layer.borderColor = AppTheme.border.cgColor

        let title = UILabel()
        title.translatesAutoresizingMaskIntoConstraints = false
        title.text = destination.title
        title.font = .systemFont(ofSize: 14, weight: .bold)
        title.textColor = AppTheme.text

        let subtitle = UILabel()
        subtitle.translatesAutoresizingMaskIntoConstraints = false
        subtitle.text = destination.subtitle
        subtitle.font = .systemFont(ofSize: 11, weight: .regular)
        subtitle.textColor = AppTheme.muted

        let textStack = UIStackView(arrangedSubviews: [title, subtitle])
        textStack.axis = .vertical
        textStack.spacing = 5
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let symbol = UIImageView(image: UIImage(systemName: "arrow.up.right"))
        symbol.translatesAutoresizingMaskIntoConstraints = false
        symbol.tintColor = AppTheme.pink
        symbol.contentMode = .scaleAspectFit

        button.addSubview(number)
        button.addSubview(textStack)
        button.addSubview(symbol)
        NSLayoutConstraint.activate([
            number.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 15),
            number.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            number.widthAnchor.constraint(equalToConstant: 38),
            number.heightAnchor.constraint(equalToConstant: 38),
            textStack.leadingAnchor.constraint(equalTo: number.trailingAnchor, constant: 13),
            textStack.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: symbol.leadingAnchor, constant: -10),
            symbol.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -18),
            symbol.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            symbol.widthAnchor.constraint(equalToConstant: 17),
            symbol.heightAnchor.constraint(equalToConstant: 17)
        ])
        return button
    }

    private func buildWebContainer() {
        webContainer.backgroundColor = AppTheme.background
        webContainer.addSubview(webHeader)
        webContainer.addSubview(progressView)
        webContainer.addSubview(webView)
        webHeader.translatesAutoresizingMaskIntoConstraints = false
        progressView.translatesAutoresizingMaskIntoConstraints = false

        webHeader.axis = .horizontal
        webHeader.alignment = .center
        webHeader.spacing = 8
        webHeader.layoutMargins = UIEdgeInsets(top: 4, left: 18, bottom: 8, right: 18)
        webHeader.isLayoutMarginsRelativeArrangement = true

        configureIconButton(closeButton, symbol: "chevron.left", accessibility: "Về trang chính")
        closeButton.addTarget(self, action: #selector(closeWebsite), for: .touchUpInside)

        webTitleStack.axis = .vertical
        webTitleStack.spacing = 2
        webTitleStack.alignment = .leading
        webTitleLabel.font = .systemFont(ofSize: 12, weight: .bold)
        webTitleLabel.textColor = AppTheme.text
        webSubtitleLabel.font = .systemFont(ofSize: 9, weight: .regular)
        webSubtitleLabel.textColor = AppTheme.muted
        webTitleStack.addArrangedSubview(webTitleLabel)
        webTitleStack.addArrangedSubview(webSubtitleLabel)

        configureIconButton(historyBackButton, symbol: "arrow.left", accessibility: "Trang trước")
        configureIconButton(historyForwardButton, symbol: "arrow.right", accessibility: "Trang tiếp")
        configureIconButton(reloadButton, symbol: "arrow.clockwise", accessibility: "Tải lại")
        historyBackButton.addTarget(self, action: #selector(goBack), for: .touchUpInside)
        historyForwardButton.addTarget(self, action: #selector(goForward), for: .touchUpInside)
        reloadButton.addTarget(self, action: #selector(refreshPage), for: .touchUpInside)

        webHeader.addArrangedSubview(closeButton)
        webHeader.addArrangedSubview(webTitleStack)
        webHeader.addArrangedSubview(UIView())
        webHeader.addArrangedSubview(historyBackButton)
        webHeader.addArrangedSubview(historyForwardButton)
        webHeader.addArrangedSubview(reloadButton)

        NSLayoutConstraint.activate([
            webHeader.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            webHeader.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            webHeader.topAnchor.constraint(equalTo: webContainer.topAnchor),
            webHeader.heightAnchor.constraint(equalToConstant: 49),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 34),
            historyBackButton.widthAnchor.constraint(equalToConstant: 30),
            historyBackButton.heightAnchor.constraint(equalToConstant: 34),
            historyForwardButton.widthAnchor.constraint(equalToConstant: 30),
            historyForwardButton.heightAnchor.constraint(equalToConstant: 34),
            reloadButton.widthAnchor.constraint(equalToConstant: 30),
            reloadButton.heightAnchor.constraint(equalToConstant: 34),
            progressView.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            progressView.topAnchor.constraint(equalTo: webHeader.bottomAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2)
        ])

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            webView.topAnchor.constraint(equalTo: progressView.bottomAnchor),
            webView.bottomAnchor.constraint(equalTo: webContainer.bottomAnchor)
        ])

        progressView.progressTintColor = AppTheme.pink
        progressView.trackTintColor = AppTheme.surface
        progressView.isHidden = true

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = AppTheme.pink
        spinner.hidesWhenStopped = true
        webContainer.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: webContainer.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: webContainer.centerYAnchor)
        ])

        buildErrorOverlay()
    }

    private func buildErrorOverlay() {
        errorOverlay.translatesAutoresizingMaskIntoConstraints = false
        errorOverlay.backgroundColor = AppTheme.background.withAlphaComponent(0.96)
        errorOverlay.isHidden = true
        webContainer.addSubview(errorOverlay)

        let symbol = UIImageView(image: UIImage(systemName: "wifi.exclamationmark"))
        symbol.translatesAutoresizingMaskIntoConstraints = false
        symbol.tintColor = AppTheme.pink
        symbol.contentMode = .scaleAspectFit

        errorTitleLabel.text = "Chưa thể mở trang"
        errorTitleLabel.textColor = AppTheme.text
        errorTitleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        errorTitleLabel.textAlignment = .center

        errorMessageLabel.text = "Kiểm tra kết nối mạng rồi thử lại nhé."
        errorMessageLabel.textColor = AppTheme.muted
        errorMessageLabel.font = .systemFont(ofSize: 13)
        errorMessageLabel.textAlignment = .center
        errorMessageLabel.numberOfLines = 0

        retryButton.setTitle("Thử tải lại", for: .normal)
        retryButton.setTitleColor(AppTheme.background, for: .normal)
        retryButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        retryButton.backgroundColor = AppTheme.pink
        retryButton.layer.cornerRadius = 17
        retryButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 22, bottom: 10, right: 22)
        retryButton.addTarget(self, action: #selector(refreshPage), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [symbol, errorTitleLabel, errorMessageLabel, retryButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        errorOverlay.addSubview(stack)
        NSLayoutConstraint.activate([
            errorOverlay.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            errorOverlay.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            errorOverlay.topAnchor.constraint(equalTo: webContainer.topAnchor),
            errorOverlay.bottomAnchor.constraint(equalTo: webContainer.bottomAnchor),
            symbol.widthAnchor.constraint(equalToConstant: 38),
            symbol.heightAnchor.constraint(equalToConstant: 38),
            stack.centerXAnchor.constraint(equalTo: errorOverlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: errorOverlay.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: errorOverlay.leadingAnchor, constant: 30),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: errorOverlay.trailingAnchor, constant: -30)
        ])
    }

    private func buildBottomBar() {
        bottomBar.axis = .horizontal
        bottomBar.alignment = .fill
        bottomBar.distribution = .fillEqually
        bottomBar.spacing = 10
        bottomBar.layoutMargins = UIEdgeInsets(top: 11, left: 18, bottom: 9, right: 18)
        bottomBar.isLayoutMarginsRelativeArrangement = true
        bottomBar.backgroundColor = AppTheme.background

        for destination in WebsiteDestination.allCases {
            let button = UIButton(type: .system)
            button.translatesAutoresizingMaskIntoConstraints = false
            button.layer.cornerRadius = 17
            button.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
            button.setTitle("\(destination.number)  ·  \(destination.title)", for: .normal)
            button.setTitleColor(AppTheme.muted, for: .normal)
            button.backgroundColor = AppTheme.surface
            button.layer.borderWidth = 1
            button.layer.borderColor = AppTheme.border.cgColor
            button.tag = destination == .christmas ? 1 : 2
            button.addTarget(self, action: #selector(bottomDestinationTapped(_:)), for: .touchUpInside)
            button.heightAnchor.constraint(equalToConstant: 43).isActive = true
            destinationButtons[destination] = button
            bottomBar.addArrangedSubview(button)
        }
    }

    private func configureIconButton(_ button: UIButton, symbol: String, accessibility: String) {
        let config = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        button.setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
        button.tintColor = AppTheme.text
        button.backgroundColor = AppTheme.surface
        button.layer.cornerRadius = 11
        button.accessibilityLabel = accessibility
    }

    // MARK: - Navigation
    private func showHome() {
        homeScrollView.isHidden = false
        webContainer.isHidden = true
        subtitleLabel.text = "Hai thế giới nhỏ, dành riêng cho Ngọc."
        updateDestinationButtons()
    }

    private func open(_ destination: WebsiteDestination) {
        saveCurrentWebState()
        selectedDestination = destination
        lastOpenedDestination = destination
        UserDefaults.standard.set(destination.rawValue, forKey: "lastOpenedDestination")
        hasOpenedWebsite = true
        homeScrollView.isHidden = true
        webContainer.isHidden = false
        webTitleLabel.text = destination.title
        webSubtitleLabel.text = destination.subtitle
        subtitleLabel.text = "Đang ở: \(destination.title)"
        errorOverlay.isHidden = true
        updateDestinationButtons()

        let targetString = savedURL[destination] ?? destination.url.absoluteString
        guard let targetURL = URL(string: targetString), isAllowed(targetURL.absoluteString, for: destination) else {
            load(destination.url)
            return
        }

        if webView.url?.absoluteString == targetURL.absoluteString, didFinishFirstLoad {
            updateHistoryButtons()
            return
        }
        load(targetURL)
    }

    private func load(_ url: URL) {
        errorOverlay.isHidden = true
        didFinishFirstLoad = false
        spinner.startAnimating()
        let request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30)
        webView.load(request)
    }

    private func saveCurrentWebState() {
        guard hasOpenedWebsite else { return }
        if let currentURL = webView.url, isAllowed(currentURL.absoluteString, for: selectedDestination) {
            savedURL[selectedDestination] = currentURL.absoluteString
            UserDefaults.standard.set(currentURL.absoluteString, forKey: "savedURL_\(selectedDestination.rawValue)")
        }
        let scrollY = max(0, webView.scrollView.contentOffset.y)
        restoreScrollY[selectedDestination] = scrollY
        UserDefaults.standard.set(Double(scrollY), forKey: "savedScroll_\(selectedDestination.rawValue)")
    }

    private func isAllowed(_ value: String, for destination: WebsiteDestination) -> Bool {
        guard let url = URL(string: value), url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else {
            return false
        }
        switch destination {
        case .christmas: return host == "kietlovengoc.github.io"
        case .love: return host == "kietyeungoc.lovable.app"
        }
    }

    private func destination(for host: String?) -> WebsiteDestination? {
        guard let host = host?.lowercased() else { return nil }
        switch host {
        case "kietlovengoc.github.io": return .christmas
        case "kietyeungoc.lovable.app": return .love
        default: return nil
        }
    }

    private func updateDestinationButtons() {
        for destination in WebsiteDestination.allCases {
            guard let button = destinationButtons[destination] else { continue }
            let active = (hasOpenedWebsite && selectedDestination == destination && !webContainer.isHidden)
            button.backgroundColor = active ? AppTheme.surfaceRaised : AppTheme.surface
            button.layer.borderColor = (active ? AppTheme.pink : AppTheme.border).cgColor
            button.setTitleColor(active ? AppTheme.pink : AppTheme.muted, for: .normal)
        }
    }

    private func updateHistoryButtons() {
        historyBackButton.isEnabled = webView.canGoBack
        historyForwardButton.isEnabled = webView.canGoForward
        historyBackButton.alpha = webView.canGoBack ? 1 : 0.35
        historyForwardButton.alpha = webView.canGoForward ? 1 : 0.35
    }

    private func showLoadError(_ error: Error) {
        spinner.stopAnimating()
        progressView.isHidden = true
        let nsError = error as NSError
        if !isOnline || nsError.code == NSURLErrorNotConnectedToInternet || nsError.code == NSURLErrorNetworkConnectionLost {
            errorTitleLabel.text = "Mất kết nối mạng"
            errorMessageLabel.text = "Kết nối Internet rồi nhấn thử lại nhé."
        } else if nsError.code == NSURLErrorTimedOut {
            errorTitleLabel.text = "Trang tải hơi lâu"
            errorMessageLabel.text = "Máy chủ chưa phản hồi. Thử lại sau một chút nhé."
        } else {
            errorTitleLabel.text = "Chưa thể mở trang"
            errorMessageLabel.text = "Có lỗi khi tải website. Nhấn thử lại để tiếp tục."
        }
        errorOverlay.isHidden = false
    }

    // MARK: - Network and lifecycle
    private func startNetworkMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isOnline = path.status == .satisfied
                self?.updateNetworkUI()
            }
        }
        monitor.start(queue: monitorQueue)
    }

    private func updateNetworkUI() {
        networkBanner.isHidden = isOnline
        networkBanner.text = "Bạn đang ngoại tuyến — kết nối Internet để tải website."
        if !isOnline && !webContainer.isHidden && !didFinishFirstLoad {
            errorTitleLabel.text = "Đang ngoại tuyến"
            errorMessageLabel.text = "Kiểm tra Wi-Fi hoặc dữ liệu di động rồi thử lại."
            errorOverlay.isHidden = false
        }
    }

    private func registerLifecycleNotifications() {
        NotificationCenter.default.addObserver(self, selector: #selector(appWillResignActive), name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(memoryWarningReceived), name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
    }

    @objc private func appWillResignActive() { saveCurrentWebState() }
    @objc private func appDidBecomeActive() { updateHistoryButtons() }

    @objc private func memoryWarningReceived() {
        // A single WKWebView is reused to keep the app's WebKit footprint bounded.
        // Keep the current page alive; WKWebView manages its own web content process.
        URLCache.shared.removeAllCachedResponses()
    }

    // MARK: - Actions
    @objc private func destinationCardTapped(_ sender: UIButton) {
        open(sender.tag == 1 ? .christmas : .love)
    }

    @objc private func bottomDestinationTapped(_ sender: UIButton) {
        open(sender.tag == 1 ? .christmas : .love)
    }

    @objc private func closeWebsite() {
        saveCurrentWebState()
        if webView.isLoading { webView.stopLoading() }
        spinner.stopAnimating()
        showHome()
    }

    @objc private func goBack() {
        if webView.canGoBack { webView.goBack() }
        updateHistoryButtons()
    }

    @objc private func goForward() {
        if webView.canGoForward { webView.goForward() }
        updateHistoryButtons()
    }

    @objc private func refreshPage() {
        errorOverlay.isHidden = true
        if let url = webView.url {
            webView.reload()
            if url == selectedDestination.url { savedURL[selectedDestination] = url.absoluteString }
        } else {
            load(selectedDestination.url)
        }
        refreshControl.endRefreshing()
    }

    private func presentExternalURL(_ url: URL) {
        guard url.scheme?.lowercased() == "https" else { return }
        let safari = SFSafariViewController(url: url)
        safari.preferredControlTintColor = AppTheme.pink
        safari.modalPresentationStyle = .pageSheet
        present(safari, animated: true)
    }

    private func handleSystemURL(_ url: URL) {
        let scheme = url.scheme?.lowercased()
        guard ["tel", "mailto", "sms"].contains(scheme ?? "") else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}

// MARK: - WKNavigationDelegate
extension MainViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        progressView.isHidden = false
        progressView.setProgress(0.08, animated: false)
        errorOverlay.isHidden = true
        spinner.startAnimating()
        updateHistoryButtons()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        errorOverlay.isHidden = true
        if let destination = destination(for: webView.url?.host) {
            selectedDestination = destination
            lastOpenedDestination = destination
            UserDefaults.standard.set(destination.rawValue, forKey: "lastOpenedDestination")
            webTitleLabel.text = destination.title
            webSubtitleLabel.text = destination.subtitle
            updateDestinationButtons()
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        didFinishFirstLoad = true
        spinner.stopAnimating()
        errorOverlay.isHidden = true
        progressView.setProgress(1, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            self?.progressView.isHidden = true
            self?.progressView.setProgress(0, animated: false)
        }
        if let url = webView.url, isAllowed(url.absoluteString, for: selectedDestination) {
            savedURL[selectedDestination] = url.absoluteString
            UserDefaults.standard.set(url.absoluteString, forKey: "savedURL_\(selectedDestination.rawValue)")
        }
        let y = restoreScrollY[selectedDestination] ?? 0
        if y > 0 {
            let script = "window.requestAnimationFrame(function(){ window.scrollTo(0, \(Int(y))); });"
            webView.evaluateJavaScript(script, completionHandler: nil)
        }
        updateHistoryButtons()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        showLoadError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        showLoadError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        errorTitleLabel.text = "Trang cần tải lại"
        errorMessageLabel.text = "Nội dung web đã bị iOS dừng để giải phóng bộ nhớ."
        errorOverlay.isHidden = false
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if ["tel", "mailto", "sms"].contains(scheme) {
            decisionHandler(.cancel)
            handleSystemURL(url)
            return
        }
        if scheme == "https", destination(for: url.host) != nil {
            decisionHandler(.allow)
            return
        }
        if scheme == "https" {
            decisionHandler(.cancel)
            if navigationAction.targetFrame == nil {
                presentExternalURL(url)
            } else {
                presentExternalURL(url)
            }
            return
        }
        if scheme == "about" && url.absoluteString == "about:blank" {
            decisionHandler(.allow)
            return
        }
        decisionHandler(.cancel)
    }
}

// MARK: - WKUIDelegate
extension MainViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: "Kiệt ♥ Ngọc", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "Kiệt ♥ Ngọc", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: "Kiệt ♥ Ngọc", message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if destination(for: url.host) != nil {
            webView.load(URLRequest(url: url))
        } else {
            presentExternalURL(url)
        }
        return nil
    }
}

private extension UILabel {
    func characterSpacing(_ value: CGFloat) {
        guard let text = text else { return }
        let attributed = NSMutableAttributedString(string: text)
        attributed.addAttribute(.kern, value: value, range: NSRange(location: 0, length: (text as NSString).length))
        attributedText = attributed
    }
}
