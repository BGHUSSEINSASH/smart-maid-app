import Flutter
import UIKit

// ترحيل UIScene (A3): Apple يشترط دورة حياة UIScene للتطبيقات المبنية
// بـ Xcode 27 / iOS 27 SDK. التسجيل انتقل إلى didInitializeImplicitFlutterEngine
// وفق دليل Flutter الرسمي (docs.flutter.dev → UIScene adoption).
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
