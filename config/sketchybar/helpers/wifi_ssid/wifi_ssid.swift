import CoreLocation
import CoreWLAN
import Foundation

final class Probe: NSObject, CLLocationManagerDelegate {
  let manager = CLLocationManager()
  let request: Bool
  var finished = false

  init(request: Bool) {
    self.request = request
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
  }

  func start() {
    DispatchQueue.main.asyncAfter(deadline: .now() + (request ? 30 : 4)) { [weak self] in
      self?.finish()
    }
    if request && manager.authorizationStatus == .notDetermined {
      manager.requestWhenInUseAuthorization()
      return
    }
    probe()
  }

  func probe() {
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorized:
      if manager.accuracyAuthorization == .reducedAccuracy {
        manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "SSID") { [weak self] _ in
          self?.manager.requestLocation()
        }
      } else {
        manager.requestLocation()
      }
    default:
      finish()
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if manager.authorizationStatus == .notDetermined { return }
    probe()
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    finish()
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    finish()
  }

  func finish() {
    if finished { return }
    finished = true
    let ssid = CWWiFiClient.shared().interface()?.ssid() ?? ""
    if !ssid.isEmpty { print(ssid) }
    exit(0)
  }
}

private var holder: Probe?

holder = Probe(request: CommandLine.arguments.contains("--request"))
holder?.start()
RunLoop.main.run()
