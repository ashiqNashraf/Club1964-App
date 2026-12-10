import Flutter
import HealthKit

// Per-type WRITE authorization status → Dart. The `health` plugin cannot read
// write auth on iOS (HealthKit hides it from the plugin by design), but
// HKHealthStore.authorizationStatus(for:) DOES answer for the share side —
// only READ denial is withheld, so an app can tell "granted"/"denied"/
// "not yet asked" apart for writes, which is exactly what a settings screen
// needs. Without this, a revoked grant only surfaced as a silently skipped
// export.
//
// `authorizationStatus` is synchronous and never prompts, so this is safe to
// call on app resume and on every settings-screen open.

enum HealthAuthBridge {
  private static let channelName = "openstrap/health_auth"
  private static let store = HKHealthStore()

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "writeStatus":
        guard HKHealthStore.isHealthDataAvailable() else {
          result([])  // iPad and the simulator. Not an error, just no store.
          return
        }
        let args = call.arguments as? [String: Any] ?? [:]
        let keys = args["types"] as? [String] ?? []
        var out: [[String: Any]] = []
        for key in keys {
          guard let type = objectType(for: key) else { continue }
          out.append([
            "type": key,
            "status": statusString(store.authorizationStatus(for: type)),
          ])
        }
        result(out)
      // Club 1964: VO2max is not in the pinned `health` plugin, so it is read
      // here. READ only, asked from the same tap as the plugin's types.
      case "requestVo2maxRead":
        guard HKHealthStore.isHealthDataAvailable(),
              let t = HKObjectType.quantityType(forIdentifier: .vo2Max) else {
          result(false)
          return
        }
        store.requestAuthorization(toShare: nil, read: [t]) { ok, _ in
          DispatchQueue.main.async { result(ok) }
        }
      // Club 1964: why a request came back refused. The `health` plugin
      // returns a bare false; HealthKit's own error says whether this copy of
      // the app was installed without the HealthKit entitlement.
      case "probe":
        guard HKHealthStore.isHealthDataAvailable(),
              let t = HKObjectType.quantityType(forIdentifier: .bodyMass) else {
          result(["available": false])
          return
        }
        store.requestAuthorization(toShare: nil, read: [t]) { ok, error in
          let ns = error as NSError?
          DispatchQueue.main.async {
            result([
              "available": true,
              "ok": ok,
              "code": ns?.code ?? 0,
              "message": ns?.localizedDescription ?? "",
            ])
          }
        }
      case "vo2maxSamples":
        guard HKHealthStore.isHealthDataAvailable(),
              let t = HKSampleType.quantityType(forIdentifier: .vo2Max) else {
          result([])
          return
        }
        let args = call.arguments as? [String: Any] ?? [:]
        let since = (args["since"] as? NSNumber)?.doubleValue ?? 0
        let pred = HKQuery.predicateForSamples(
          withStart: Date(timeIntervalSince1970: since), end: Date(), options: [])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let unit = HKUnit(from: "ml/kg*min")
        let q = HKSampleQuery(sampleType: t, predicate: pred, limit: 500,
                              sortDescriptors: [sort]) { _, samples, _ in
          var out: [[String: Any]] = []
          for case let s as HKQuantitySample in samples ?? [] {
            out.append([
              "uuid": s.uuid.uuidString,
              "ts": Int(s.endDate.timeIntervalSince1970),
              "value": s.quantity.doubleValue(for: unit),
              "source": s.sourceRevision.source.name,
            ])
          }
          DispatchQueue.main.async { result(out) }
        }
        store.execute(q)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// The HealthKit object type behind one Dart-side key, or nil for a key this
  /// build does not ask for. Sleep collapses to the single `sleepAnalysis`
  /// category type that all stage types share.
  private static func objectType(for key: String) -> HKObjectType? {
    switch key {
    case "sleep":
      return HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
    case "resting_hr":
      return HKObjectType.quantityType(forIdentifier: .restingHeartRate)
    case "hrv":
      return HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)
    case "resp_rate":
      return HKObjectType.quantityType(forIdentifier: .respiratoryRate)
    case "heart_rate":
      return HKObjectType.quantityType(forIdentifier: .heartRate)
    case "active_energy":
      return HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
    case "basal_energy":
      return HKObjectType.quantityType(forIdentifier: .basalEnergyBurned)
    case "steps":
      return HKObjectType.quantityType(forIdentifier: .stepCount)
    case "workout":
      return HKObjectType.workoutType()
    case "weight":
      return HKObjectType.quantityType(forIdentifier: .bodyMass)
    default:
      return nil
    }
  }

  private static func statusString(_ status: HKAuthorizationStatus) -> String {
    switch status {
    case .sharingAuthorized:
      return "authorized"
    case .sharingDenied:
      return "denied"
    case .notDetermined:
      return "notDetermined"
    @unknown default:
      return "unknown"
    }
  }
}
