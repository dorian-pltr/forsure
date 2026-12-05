import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let host = window?.rootViewController as? FlutterViewController {
      let tabs = registrar(forPlugin: "SureSystemTabs")
      tabs?.register(SureTabFactory(host.binaryMessenger), withId: "am.sure.mobile/tabs")
      let hasTabs = tabs != nil
      let channel = FlutterMethodChannel(name: "am.sure.mobile/selection", binaryMessenger: host.binaryMessenger)
      channel.setMethodCallHandler { [weak host] call, result in
        if call.method == "hasSystemTabs" { result(hasTabs); return }
        guard call.method == "choose" else { result(FlutterMethodNotImplemented); return }
        guard let host = host, host.viewIfLoaded?.window != nil, host.presentedViewController == nil,
              let args = call.arguments as? [String: Any], let labels = args["labels"] as? [String] else {
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        let picker = SelectionController(style: .insetGrouped)
        picker.title = args["title"] as? String
        picker.labels = labels
        picker.selected = args["selected"] as? Int ?? -1
        picker.completion = result
        picker.navigationItem.leftBarButtonItem = UIBarButtonItem(
          title: args["cancel"] as? String, style: .plain, target: picker,
          action: #selector(SelectionController.cancelSelection))
        let nav = UINavigationController(rootViewController: picker)
        nav.modalPresentationStyle = .pageSheet
        nav.overrideUserInterfaceStyle = args["dark"] as? Bool == true ? .dark : .light
        if #available(iOS 15.0, *) {
          nav.sheetPresentationController?.detents = labels.count > 8 ? [.large()] : [.medium(), .large()]
          nav.sheetPresentationController?.prefersGrabberVisible = true
        }
        nav.presentationController?.delegate = picker
        host.present(nav, animated: true)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

private final class SelectionController: UITableViewController, UIAdaptivePresentationControllerDelegate {
  var labels: [String] = []
  var selected = -1
  var completion: FlutterResult?

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { labels.count }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "option") ?? UITableViewCell(style: .default, reuseIdentifier: "option")
    cell.textLabel?.text = labels[indexPath.row]
    cell.textLabel?.font = .preferredFont(forTextStyle: .body)
    cell.textLabel?.adjustsFontForContentSizeCategory = true
    cell.textLabel?.numberOfLines = 0
    cell.accessoryType = indexPath.row == selected ? .checkmark : .none
    cell.accessibilityTraits = indexPath.row == selected ? [.button, .selected] : .button
    return cell
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    if labels.indices.contains(selected) {
      tableView.scrollToRow(at: IndexPath(row: selected, section: 0), at: .none, animated: false)
    }
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) { finish(indexPath.row) }
  @objc func cancelSelection() { finish(nil) }
  private func finish(_ row: Int?) {
    let callback = completion
    completion = nil
    dismiss(animated: true) { callback?(row) }
  }
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    completion?(nil)
    completion = nil
  }
}

private final class SureTabFactory: NSObject, FlutterPlatformViewFactory {
  let messenger: FlutterBinaryMessenger
  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    SureTabView(frame, viewId, messenger, args)
  }
}

private final class SureTabView: NSObject, FlutterPlatformView, UITabBarDelegate {
  private let container: UIView
  private let tabs = UITabBar()
  private let channel: FlutterMethodChannel
  private var labels = [String]()
  private var symbols = [String]()

  init(_ frame: CGRect, _ id: Int64, _ messenger: FlutterBinaryMessenger, _ args: Any?) {
    container = UIView(frame: frame)
    channel = FlutterMethodChannel(name: "am.sure.mobile/tabs/\(id)", binaryMessenger: messenger)
    super.init()
    tabs.delegate = self
    tabs.itemPositioning = .fill
    // Flutter hosts this standalone tab bar without a UITabBarController.
    // Give it one system glass surface; UIKit manages contrast and accessibility.
    let surface: UIView
    if #available(iOS 26.0, *) {
      let glass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
      glass.cornerConfiguration = .capsule()
      glass.translatesAutoresizingMaskIntoConstraints = false
      container.addSubview(glass)
      NSLayoutConstraint.activate([
        glass.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
        glass.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
        glass.topAnchor.constraint(equalTo: container.topAnchor, constant: 2),
        glass.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -2)
      ])
      let appearance = UITabBarAppearance()
      appearance.configureWithTransparentBackground()
      tabs.standardAppearance = appearance
      tabs.scrollEdgeAppearance = appearance
      surface = glass.contentView
    } else {
      surface = container
    }
    surface.addSubview(tabs)
    tabs.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      tabs.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
      tabs.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
      tabs.topAnchor.constraint(equalTo: surface.topAnchor),
      tabs.bottomAnchor.constraint(equalTo: surface.bottomAnchor)
    ])
    update(args)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "update" else { result(FlutterMethodNotImplemented); return }
      self?.update(call.arguments)
      result(nil)
    }
  }
  deinit { channel.setMethodCallHandler(nil) }
  func view() -> UIView { container }
  private func update(_ configuration: Any?) {
    guard let args = configuration as? [String: Any], let names = args["labels"] as? [String],
          let icons = args["symbols"] as? [String], names.count == icons.count else { return }
    container.overrideUserInterfaceStyle = args["dark"] as? Bool == true ? .dark : .light
    if labels != names || symbols != icons {
      labels = names
      symbols = icons
      tabs.items = names.enumerated().map { index, name in
        UITabBarItem(title: name, image: UIImage(systemName: icons[index]), tag: index)
      }
    }
    if let index = args["selected"] as? Int, names.indices.contains(index) {
      tabs.selectedItem = tabs.items?[index]
    }
  }
  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    channel.invokeMethod("select", arguments: item.tag)
  }
}
