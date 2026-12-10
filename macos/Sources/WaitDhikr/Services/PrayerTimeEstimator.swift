import Foundation

struct SalahHorizonHint: Equatable {
    let prayerName: String
    let minutesUntil: Int

    var shortText: String {
        "\(prayerName) in \(minutesUntil)m · Pause & prepare"
    }
}

/// 100% offline, zero-permission astronomical Salah time estimator (MWL angles: Fajr 18°, Isha 17°).
/// Infers approximate coordinates from the system timezone so it works with zero GPS prompts or API keys.
enum PrayerTimeEstimator {
    private static func approximateCoordinates() -> (lat: Double, lon: Double) {
        let tz = TimeZone.current
        let id = tz.identifier.lowercased()
        if id.contains("vienna") || id.contains("berlin") || id.contains("zurich") || id.contains("prague") {
            return (48.2, 16.37)
        } else if id.contains("london") {
            return (51.5, -0.12)
        } else if id.contains("istanbul") {
            return (41.0, 28.97)
        } else if id.contains("dubai") || id.contains("riyadh") {
            return (25.2, 55.27)
        } else if id.contains("cairo") {
            return (30.04, 31.23)
        } else if id.contains("new_york") || id.contains("toronto") {
            return (40.71, -74.0)
        } else if id.contains("chicago") {
            return (41.88, -87.63)
        } else if id.contains("los_angeles") {
            return (34.05, -118.24)
        } else if id.contains("kuala_lumpur") || id.contains("singapore") {
            return (3.14, 101.69)
        } else if id.contains("jakarta") {
            return (-6.2, 106.85)
        } else if id.contains("karachi") {
            return (24.86, 67.01)
        }
        // Fallback: approximate longitude from GMT offset, temperate northern latitude
        let offsetHours = Double(tz.secondsFromGMT()) / 3600.0
        return (40.0, offsetHours * 15.0)
    }

    /// Returns a quiet pre-Salah hint ONLY when the next prayer is 1–10 minutes away.
    static func quietHorizonHint(for date: Date = Date()) -> SalahHorizonHint? {
        let (lat, lon) = approximateCoordinates()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard let year = comps.year, let month = comps.month, let day = comps.day,
              let hour = comps.hour, let minute = comps.minute else {
            return nil
        }

        let nowMinutes = Double(hour * 60 + minute)
        let tzOffsetHours = Double(TimeZone.current.secondsFromGMT(for: date)) / 3600.0

        // Julian day & solar declination (NOAA approximation)
        let dayOfYear = Double(cal.ordinality(of: .day, in: .year, for: date) ?? 1)
        let gamma = 2.0 * Double.pi / 365.0 * (dayOfYear - 1.0)
        let eqTimeMin = 229.18 * (
            0.000075
            + 0.001868 * cos(gamma)
            - 0.032077 * sin(gamma)
            - 0.014615 * cos(2 * gamma)
            - 0.040849 * sin(2 * gamma)
        )
        let decl = 0.006918
            - 0.399912 * cos(gamma)
            + 0.070257 * sin(gamma)
            - 0.006758 * cos(2 * gamma)
            + 0.000907 * sin(2 * gamma)
            - 0.002697 * cos(3 * gamma)
            + 0.00148 * sin(3 * gamma)

        let latRad = lat * Double.pi / 180.0
        let solarNoonMin = 720.0 - 4.0 * lon - eqTimeMin + tzOffsetHours * 60.0

        func hourAngleMinutes(zenithDeg: Double) -> Double? {
            let z = zenithDeg * Double.pi / 180.0
            let cosH = (cos(z) - sin(latRad) * sin(decl)) / (cos(latRad) * cos(decl))
            guard cosH >= -1.0 && cosH <= 1.0 else { return nil }
            let haDeg = acos(cosH) * 180.0 / Double.pi
            return haDeg * 4.0
        }

        // Standard Asr (Shafi'i / majority: shadow length = 1 + tan(|lat - decl|))
        let asrZenithDeg = atan(1.0 + tan(abs(latRad - decl))) * 180.0 / Double.pi

        var schedule: [(String, Double)] = []
        if let fajrHA = hourAngleMinutes(zenithDeg: 108.0) {
            schedule.append(("Fajr", solarNoonMin - fajrHA))
        }
        schedule.append(("Dhuhr", solarNoonMin + 2.0))
        if let asrHA = hourAngleMinutes(zenithDeg: asrZenithDeg) {
            schedule.append(("Asr", solarNoonMin + asrHA))
        }
        if let maghribHA = hourAngleMinutes(zenithDeg: 90.833) {
            schedule.append(("Maghrib", solarNoonMin + maghribHA))
        }
        if let ishaHA = hourAngleMinutes(zenithDeg: 107.0) {
            schedule.append(("Isha", solarNoonMin + ishaHA))
        }

        // Suppress unused-variable warning while keeping signature clean
        _ = (year, month, day)

        for (name, targetMin) in schedule {
            let diff = Int(round(targetMin - nowMinutes))
            if diff >= 1 && diff <= 10 {
                return SalahHorizonHint(prayerName: name, minutesUntil: diff)
            }
        }
        return nil
    }
}
