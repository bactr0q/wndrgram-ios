import Foundation
import TelegramCore

/// WndrGram: user ids and the dates they were given out around; between two of them the date is interpolated.
private let ayuRegistrationAnchors: [(id: Double, timestamp: Double)] = [
    (1_000_000.0, 1_380_326_400.0),
    (2_768_409.0, 1_383_264_000.0),
    (7_679_610.0, 1_388_448_000.0),
    (11_538_514.0, 1_391_212_000.0),
    (23_646_077.0, 1_393_459_000.0),
    (44_634_663.0, 1_399_334_000.0),
    (63_263_518.0, 1_414_454_000.0),
    (101_260_938.0, 1_425_600_000.0),
    (125_828_524.0, 1_444_003_000.0),
    (148_670_295.0, 1_452_211_000.0),
    (181_783_990.0, 1_460_246_000.0),
    (222_021_233.0, 1_465_344_000.0),
    (278_941_742.0, 1_473_465_000.0),
    (328_594_461.0, 1_482_969_000.0),
    (369_669_043.0, 1_490_918_000.0),
    (400_169_472.0, 1_501_459_000.0),
    (805_158_066.0, 1_563_208_000.0),
    (1_974_255_900.0, 1_634_000_000.0),
    (5_396_587_273.0, 1_648_014_800.0),
    (6_020_888_206.0, 1_675_534_800.0),
    (6_554_264_430.0, 1_695_654_800.0),
    (7_400_000_000.0, 1_720_000_000.0),
    (8_000_000_000.0, 1_738_000_000.0)
]

private func ayuEstimatedRegistrationDate(userId: Int64) -> String? {
    let id = Double(userId)
    guard let first = ayuRegistrationAnchors.first, let last = ayuRegistrationAnchors.last, id > 0.0 else {
        return nil
    }
    let formatter = DateFormatter()
    formatter.dateFormat = "MM.yyyy"
    if id <= first.id {
        return "до " + formatter.string(from: Date(timeIntervalSince1970: first.timestamp))
    }
    if id >= last.id {
        return "после " + formatter.string(from: Date(timeIntervalSince1970: last.timestamp))
    }
    for i in 1 ..< ayuRegistrationAnchors.count {
        let lower = ayuRegistrationAnchors[i - 1]
        let upper = ayuRegistrationAnchors[i]
        if id <= upper.id {
            let fraction = (id - lower.id) / (upper.id - lower.id)
            let timestamp = lower.timestamp + (upper.timestamp - lower.timestamp) * fraction
            return "≈ " + formatter.string(from: Date(timeIntervalSince1970: timestamp))
        }
    }
    return nil
}

/// The registration date the server states, else an estimate by id.
func ayuRegistrationDateText(user: TelegramUser, cachedData: EngineCachedPeerData?) -> String? {
    if let registrationDate = (cachedData as? CachedUserData)?.peerStatusSettings?.registrationDate, !registrationDate.isEmpty {
        return registrationDate
    }
    if user.botInfo != nil {
        return nil
    }
    return ayuEstimatedRegistrationDate(userId: user.id.id._internalGetInt64Value())
}

/// The data centre a profile photo is kept in.
func ayuProfileDatacenterText(peer: EnginePeer) -> String? {
    guard let resource = peer.smallProfileImage?.resource as? CloudPeerPhotoSizeMediaResource else {
        return nil
    }
    switch resource.datacenterId {
    case 1, 3:
        return "DC \(resource.datacenterId) (США)"
    case 2, 4:
        return "DC \(resource.datacenterId) (Нидерланды)"
    case 5:
        return "DC 5 (Сингапур)"
    default:
        return "DC \(resource.datacenterId)"
    }
}
