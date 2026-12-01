import CoreLocation
import CoreWLAN
import Foundation

let s = CLLocationManager().authorizationStatus
let name: String
switch s {
case .notDetermined: name = "notDetermined"
case .restricted: name = "restricted"
case .denied: name = "denied"
case .authorizedAlways: name = "authorizedAlways"
case .authorized: name = "authorized"
@unknown default: name = "unknown(\(s.rawValue))"
}
let iface = CWWiFiClient.shared().interface()
print("auth=\(name) raw=\(s.rawValue)")
print("iface=\(iface?.interfaceName ?? "nil")")
print("ssid=\(iface?.ssid() ?? "nil")")
print("power=\(iface?.powerOn() as Any)")
print("bssid=\(iface?.bssid() ?? "nil")")
